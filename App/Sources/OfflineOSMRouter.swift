import Foundation

/// Local OpenStreetMap graph router. A small road-network corridor is downloaded once,
/// stored on-device, then route searches run locally without a routing service.
actor OfflineOSMRouter {
    static let shared = OfflineOSMRouter()

    fileprivate struct Node: Codable, Hashable { var id: Int64; var lat: Double; var lon: Double }
    fileprivate struct WayDraft { var id: Int64; var refs: [Int64] = []; var tags: [String: String] = [:] }
    private struct Edge: Codable {
        var from: Int64; var to: Int64; var meters: Double; var name: String?
        var highway: String; var maxSpeed: Double?; var toll: Bool; var roundabout: Bool
        var oneWay: Bool; var reverseOnly: Bool; var reversed: Bool
        var bicycleBothWays: Bool
    }
    private struct Graph: Codable {
        var nodes: [Node]; var edges: [Edge]
        var south: Double; var west: Double; var north: Double; var east: Double
    }
    private var graph: Graph?
    private var adjacency: [Int64: [Edge]] = [:]
    private var nodeByID: [Int64: Node] = [:]
    private var spatialGrid: [String: [Int64]] = [:]
    private var graphMaxSpeedMps: [Int: Double] = [:]
    private var tileGraphs: [String: Graph] = [:]
    private var tileLastUsed: [String: Date] = [:]
    private var loadingTiles = Set<String>()
    private var activeTileLoads = 0
    private var tileLoadWaiters: [CheckedContinuation<Void, Never>] = []
    private let maxMemoryTiles = 36
    private let maxDiskCacheBytes: Int64 = 120 * 1_024 * 1_024
    private let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.timeoutIntervalForResource = 20
        c.httpAdditionalHeaders = ["User-Agent": "Navapp-iOS/0.9 offline-router"]
        return URLSession(configuration: c)
    }()

    init() {}

    #if DEBUG
    /// Builds a tiny in-memory OSM graph for unit tests; production tile loading is untouched.
    init(testOSMXML: Data, bounds: (Double, Double, Double, Double), mode: TravelMode) {
        if let parsed = Self.parse(testOSMXML, bounds: bounds, mode: mode) {
            graph = parsed
            nodeByID = Dictionary(uniqueKeysWithValues: parsed.nodes.map { ($0.id, $0) })
            adjacency = Dictionary(grouping: parsed.edges, by: \.from)
            for node in parsed.nodes {
                spatialGrid[Self.gridKey(node.lat, node.lon), default: []].append(node.id)
            }
            graphMaxSpeedMps = Dictionary(uniqueKeysWithValues: TravelMode.allCases.map { ($0.rawValue, 100.0) })
        }
    }

    /// Calls the same graph search as production, bypassing only network tile acquisition.
    func testRoute(from start: LatLng, to end: LatLng, mode: TravelMode) -> Route? {
        makeRoute(from: start, to: end, mode: mode, avoidHighways: false, avoidTolls: false)
    }
    #endif

    func route(from start: LatLng, to end: LatLng, mode: TravelMode, via: [LatLng] = [],
               avoidHighways: Bool = false, avoidTolls: Bool = false) async -> Route? {
        let points = [start] + via + [end]
        guard points.count >= 2,
              zip(points, points.dropFirst()).allSatisfy({ pair in pair.0.distance(to: pair.1) < 38_000 }) else { return nil }
        guard await loadTiles(covering: points, mode: mode), !nodeByID.isEmpty else { return nil }

        var line: [LatLng] = []
        var maneuvers: [Maneuver] = []
        var totalDistance = 0.0
        var totalSeconds = 0.0
        for index in 0..<(points.count - 1) {
            guard let leg = makeRoute(from: points[index], to: points[index + 1], mode: mode,
                                      avoidHighways: avoidHighways, avoidTolls: avoidTolls) else { return nil }
            let offset = totalDistance
            if line.isEmpty { line.append(contentsOf: leg.polyline) }
            else { line.append(contentsOf: leg.polyline.dropFirst()) }
            let legSteps = leg.maneuvers.filter {
                !(index > 0 && $0.type == .depart) &&
                !(index < points.count - 2 && $0.type == .arrive)
            }
            maneuvers.append(contentsOf: legSteps.map { step in
                var copy = step
                copy.alongMeters += offset
                return copy
            })
            totalDistance += leg.distanceMeters
            totalSeconds += leg.typicalSeconds
        }
        guard line.count >= 2, !maneuvers.isEmpty else { return nil }
        maneuvers.sort { $0.alongMeters < $1.alongMeters }
        for i in 0..<(maneuvers.count - 1) {
            maneuvers[i].distanceMeters = max(0, maneuvers[i + 1].alongMeters - maneuvers[i].alongMeters)
        }
        if let last = maneuvers.indices.last { maneuvers[last].distanceMeters = 0 }
        return Route(mode: mode, polyline: line, distanceMeters: totalDistance, typicalSeconds: totalSeconds,
                     trafficSeconds: nil, summary: maneuvers.compactMap(\.road).first,
                     maneuvers: maneuvers, source: "offline-osm")
    }

    /// Loads a rectangular corridor as fixed 0.1° tiles. Cached tiles are reused independently.
    private func loadTiles(covering points: [LatLng], mode: TravelMode) async -> Bool {
        guard let minLat = points.map(\.lat).min(), let maxLat = points.map(\.lat).max(),
              let minLon = points.map(\.lng).min(), let maxLon = points.map(\.lng).max() else { return false }
        let south = minLat - 0.015, north = maxLat + 0.015
        let west = minLon - 0.02, east = maxLon + 0.02
        let latStart = Int(floor(south * 10)), latEnd = Int(floor(north * 10))
        let lonStart = Int(floor(west * 10)), lonEnd = Int(floor(east * 10))
        let count = (latEnd - latStart + 1) * (lonEnd - lonStart + 1)
        guard count > 0, count <= maxMemoryTiles else { return false }

        var requests: [(key: String, latIndex: Int, lonIndex: Int)] = []
        for latIndex in latStart...latEnd {
            for lonIndex in lonStart...lonEnd {
                requests.append(("osm-tile-\(mode.rawValue)_\(latIndex)_\(lonIndex)", latIndex, lonIndex))
            }
        }
        let changed = await loadTilesConcurrently(requests, mode: mode)
        if changed { rebuildMergedGraph() }
        return points.allSatisfy { nearest($0) != nil }
    }

    func prefetchAlong(route: [LatLng], mode: TravelMode) async {
        guard route.count >= 2 else { return }
        var samples = [route[0]]
        var meters = 0.0
        for index in 1..<route.count {
            meters += route[index - 1].distance(to: route[index])
            if meters >= 4_500 {
                samples.append(route[index])
                meters = 0
            }
        }
        if samples.last?.distance(to: route[route.count - 1]) ?? .greatestFiniteMagnitude > 1 {
            samples.append(route[route.count - 1])
        }
        let requests = tileRequests(around: samples, mode: mode, radius: 1)
        if await loadTilesConcurrently(requests, mode: mode) { rebuildMergedGraph() }
    }

    func prefetchSavedPlaces(home: Place?, work: Place?, mode: TravelMode) async {
        let points = [home?.location, work?.location].compactMap { $0 }
        guard !points.isEmpty else { return }
        let requests = tileRequests(around: points, mode: mode, radius: 1)
        if await loadTilesConcurrently(requests, mode: mode) { rebuildMergedGraph() }
    }

    private func tileRequests(around points: [LatLng], mode: TravelMode, radius: Int)
        -> [(key: String, latIndex: Int, lonIndex: Int)] {
        var coordinates = Set<String>()
        for point in points {
            let lat = Int(floor(point.lat * 10)), lon = Int(floor(point.lng * 10))
            for dy in -radius...radius {
                for dx in -radius...radius {
                    coordinates.insert("\(lat + dy):\(lon + dx)")
                }
            }
        }
        return coordinates.sorted().compactMap { value in
            let parts = value.split(separator: ":")
            guard parts.count == 2, let lat = Int(parts[0]), let lon = Int(parts[1]) else { return nil }
            return ("osm-tile-\(mode.rawValue)_\(lat)_\(lon)", lat, lon)
        }
    }

    private func loadTilesConcurrently(
        _ requests: [(key: String, latIndex: Int, lonIndex: Int)], mode: TravelMode
    ) async -> Bool {
        guard !requests.isEmpty else { return false }
        return await withTaskGroup(of: Bool.self) { group in
            var iterator = requests.makeIterator()
            for _ in 0..<min(3, requests.count) {
                if let tile = iterator.next() {
                    group.addTask { await self.loadTile(key: tile.key, latIndex: tile.latIndex, lonIndex: tile.lonIndex, mode: mode) }
                }
            }
            var changed = false
            while let loaded = await group.next() {
                changed = changed || loaded
                if let tile = iterator.next() {
                    group.addTask { await self.loadTile(key: tile.key, latIndex: tile.latIndex, lonIndex: tile.lonIndex, mode: mode) }
                }
            }
            return changed
        }
    }

    private func acquireTileLoadSlot() async {
        if activeTileLoads < 3 {
            activeTileLoads += 1
            return
        }
        await withCheckedContinuation { continuation in tileLoadWaiters.append(continuation) }
    }

    private func releaseTileLoadSlot() {
        if tileLoadWaiters.isEmpty {
            activeTileLoads = max(0, activeTileLoads - 1)
        } else {
            tileLoadWaiters.removeFirst().resume()
        }
    }

    private func loadTile(key: String, latIndex: Int, lonIndex: Int, mode: TravelMode) async -> Bool {
        if tileGraphs[key] != nil {
            tileLastUsed[key] = Date()
            return false
        }
        if let cached = readCache(key), cached.nodes.count > 20 {
            tileGraphs[key] = cached
            tileLastUsed[key] = Date()
            trimMemoryTiles()
            return true
        }
        guard !loadingTiles.contains(key) else { return false }
        loadingTiles.insert(key)
        defer { loadingTiles.remove(key) }
        await acquireTileLoadSlot()
        defer { releaseTileLoadSlot() }
        guard await Connectivity.shared.online else { return false }

        let south = Double(latIndex) / 10 - 0.004
        let west = Double(lonIndex) / 10 - 0.004
        let north = Double(latIndex + 1) / 10 + 0.004
        let east = Double(lonIndex + 1) / 10 + 0.004
        let box = String(format: "%.5f,%.5f,%.5f,%.5f", south, west, north, east)
        let query = "[out:xml][timeout:18];(way[\"highway\"](\(box)););(._;>;);out body;"
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://overpass-api.de/api/interpreter?data=\(encoded)") else { return false }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let parsed = Self.parse(data, bounds: (south, west, north, east), mode: mode),
              parsed.nodes.count > 20, parsed.edges.count > 20 else { return false }
        tileGraphs[key] = parsed
        tileLastUsed[key] = Date()
        writeCache(parsed, key: key)
        trimMemoryTiles()
        return true
    }

    private func trimMemoryTiles() {
        while tileGraphs.count > maxMemoryTiles,
              let oldest = tileLastUsed.min(by: { $0.value < $1.value })?.key {
            tileGraphs.removeValue(forKey: oldest)
            tileLastUsed.removeValue(forKey: oldest)
        }
    }

    /// Merges tile fragments by OSM node/edge identity so routes can cross tile boundaries.
    private func rebuildMergedGraph() {
        var nodes: [Int64: Node] = [:]
        var edges: [String: Edge] = [:]
        var south = Double.greatestFiniteMagnitude, west = Double.greatestFiniteMagnitude
        var north = -Double.greatestFiniteMagnitude, east = -Double.greatestFiniteMagnitude
        for value in tileGraphs.values {
            south = min(south, value.south); west = min(west, value.west)
            north = max(north, value.north); east = max(east, value.east)
            for node in value.nodes { nodes[node.id] = node }
            for edge in value.edges { edges["\(edge.from):\(edge.to)"] = edge }
        }
        nodeByID = nodes
        spatialGrid.removeAll(keepingCapacity: true)
        for node in nodes.values {
            spatialGrid[Self.gridKey(node.lat, node.lon), default: []].append(node.id)
        }
        adjacency.removeAll(keepingCapacity: true)
        for edge in edges.values { adjacency[edge.from, default: []].append(edge) }
        graphMaxSpeedMps = Dictionary(uniqueKeysWithValues: TravelMode.allCases.map { mode in
            let fastest = edges.values.map { ($0.maxSpeed ?? defaultSpeed($0.highway, mode: mode)) / 3.6 }.max() ?? 1
            return (mode.rawValue, max(0.5, fastest))
        })
        graph = nodes.isEmpty ? nil : Graph(nodes: Array(nodes.values), edges: Array(edges.values),
                                            south: south, west: west, north: north, east: east)
    }

    private func cacheURL(_ key: String) -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            .map { $0.appendingPathComponent("OfflineMaps", isDirectory: true).appendingPathComponent(key + ".plist") }
    }
    private func readCache(_ key: String) -> Graph? {
        guard let url = cacheURL(key), let data = try? Data(contentsOf: url) else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return try? PropertyListDecoder().decode(Graph.self, from: data)
    }
    private func writeCache(_ value: Graph, key: String) {
        guard let url = cacheURL(key) else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try PropertyListEncoder().encode(value).write(to: url, options: .atomic)
            pruneDiskCache()
        } catch { }
    }
    private func pruneDiskCache() {
        guard let folder = cacheURL("placeholder")?.deletingLastPathComponent(),
              let files = try? FileManager.default.contentsOfDirectory(at: folder,
                  includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]) else { return }
        var entries: [(url: URL, size: Int64, date: Date)] = files.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) else { return nil }
            return (url, Int64(values.fileSize ?? 0), values.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(Int64(0)) { $0 + $1.size }
        for item in entries.sorted(by: { $0.date < $1.date }) where total > maxDiskCacheBytes {
            try? FileManager.default.removeItem(at: item.url)
            total -= item.size
        }
    }

    private static func parse(_ data: Data, bounds: (Double, Double, Double, Double), mode: TravelMode) -> Graph? {
        let reader = OSMXMLReader(data: data)
        guard reader.read() else { return nil }
        let nodes = reader.nodes.values.filter {
            $0.lat >= bounds.0 - 0.01 && $0.lat <= bounds.2 + 0.01 &&
            $0.lon >= bounds.1 - 0.01 && $0.lon <= bounds.3 + 0.01
        }
        let nodeMap = Dictionary(nodes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var edges: [Edge] = []
        for way in reader.ways {
            let tags = way.tags
            guard allowedWay(tags, mode: mode), way.refs.count >= 2 else { continue }
            let highway = tags["highway"] ?? "road"
            let name = tags["name"] ?? tags["ref"]
            let speed = maxSpeed(tags["maxspeed"], highway: highway)
            let rawOneWay = (tags["oneway"] ?? "").lowercased()
            let oneWay = ["yes", "1", "true", "-1"].contains(rawOneWay)
            let reverseOnly = rawOneWay == "-1"
            let bicycleBothWays = tags["oneway:bicycle"] == "no" || tags["cycleway"] == "opposite" ||
                tags["cycleway:left"] == "opposite" || tags["cycleway:right"] == "opposite"
            for i in 0..<(way.refs.count - 1) {
                let x = way.refs[i], y = way.refs[i + 1]
                guard let n1 = nodeMap[x], let n2 = nodeMap[y] else { continue }
                let length = distance(n1, n2)
                guard length > 0.8, length < 2_500 else { continue }
                let toll = ["yes", "1", "true"].contains((tags["toll"] ?? "").lowercased())
                let roundabout = ["roundabout", "circular"].contains(tags["junction"] ?? "")
                edges.append(Edge(from: x, to: y, meters: length, name: name, highway: highway, maxSpeed: speed, toll: toll, roundabout: roundabout,
                                  oneWay: oneWay, reverseOnly: reverseOnly, reversed: false, bicycleBothWays: bicycleBothWays))
                edges.append(Edge(from: y, to: x, meters: length, name: name, highway: highway, maxSpeed: speed, toll: toll, roundabout: roundabout,
                                  oneWay: oneWay, reverseOnly: reverseOnly, reversed: true, bicycleBothWays: bicycleBothWays))
            }
        }
        return Graph(nodes: nodes, edges: edges, south: bounds.0, west: bounds.1, north: bounds.2, east: bounds.3)
    }

    private static func allowedWay(_ tags: [String: String], mode: TravelMode) -> Bool {
        let h = tags["highway"] ?? ""
        if mode == .drive {
            if ["footway", "path", "steps", "cycleway", "pedestrian", "track"].contains(h) { return false }
            if ["driveway", "parking_aisle"].contains(tags["service"] ?? "") { return false }
            if ["no", "private"].contains((tags["motor_vehicle"] ?? "").lowercased()) { return false }
        }
        if ["construction", "proposed", "abandoned", "razed", "raceway"].contains(h) { return false }
        if tags["access"] == "no" || tags["access"] == "private" { return false }
        return ["motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link",
                "secondary", "secondary_link", "tertiary", "tertiary_link", "unclassified",
                "residential", "living_street", "service", "road", "track", "cycleway",
                "path", "footway", "pedestrian", "steps", "bridleway"].contains(h)
    }
    private static func maxSpeed(_ raw: String?, highway: String) -> Double? {
        guard let raw else { return nil }
        if raw.lowercased() == "none", highway == "motorway" { return 130 }
        guard let n = raw.split(separator: " ").first.flatMap({ Double($0) }), n > 0, n < 200 else { return nil }
        return raw.contains("mph") ? n * 1.60934 : n
    }
    private static func distance(_ a: Node, _ b: Node) -> Double {
        let lat = (a.lat + b.lat) * .pi / 360
        return hypot((b.lon - a.lon) * 111_320 * cos(lat), (b.lat - a.lat) * 110_540)
    }
    private static func gridKey(_ lat: Double, _ lon: Double) -> String {
        "\(Int(floor(lat * 200))):\(Int(floor(lon * 200)))"
    }

    private func nearest(_ p: LatLng) -> Node? {
        let latCell = Int(floor(p.lat * 200)), lonCell = Int(floor(p.lng * 200))
        var candidates: [Node] = []
        for dy in -1...1 {
            for dx in -1...1 {
                let key = "\(latCell + dy):\(lonCell + dx)"
                for id in spatialGrid[key] ?? [] {
                    if let node = nodeByID[id] { candidates.append(node) }
                }
            }
        }
        let origin = Node(id: 0, lat: p.lat, lon: p.lng)
        guard let best = candidates.min(by: { Self.distance(origin, $0) < Self.distance(origin, $1) }),
              Self.distance(origin, best) < 180 else { return nil }
        return best
    }

    private struct Item { var id: Int64; var cost: Double }
    private struct Heap {
        var values: [Item] = []
        mutating func push(_ x: Item) {
            values.append(x); var i = values.count - 1
            while i > 0 { let p = (i - 1) / 2; if values[p].cost <= values[i].cost { break }; values.swapAt(p, i); i = p }
        }
        mutating func pop() -> Item? {
            guard !values.isEmpty else { return nil }
            if values.count == 1 { return values.removeLast() }
            let first = values[0]; values[0] = values.removeLast(); var i = 0
            while true {
                let l = i * 2 + 1, r = l + 1
                guard l < values.count else { break }
                let c = r < values.count && values[r].cost < values[l].cost ? r : l
                if values[i].cost <= values[c].cost { break }; values.swapAt(i, c); i = c
            }
            return first
        }
    }

    private func makeRoute(from start: LatLng, to end: LatLng, mode: TravelMode,
                           avoidHighways: Bool, avoidTolls: Bool) -> Route? {
        guard let source = nearest(start), let target = nearest(end) else { return nil }
        var open = Heap(); open.push(Item(id: source.id, cost: 0))
        var costs: [Int64: Double] = [source.id: 0]
        var previous: [Int64: (Int64, Edge)] = [:]
        var visited = Set<Int64>()
        while let current = open.pop() {
            if current.id == target.id { break }
            if !visited.insert(current.id).inserted { continue }
            for edge in adjacency[current.id] ?? [] {
                guard let node = nodeByID[edge.to], permitted(edge, mode: mode, avoidHighways: avoidHighways, avoidTolls: avoidTolls) else { continue }
                let speed = edge.maxSpeed ?? defaultSpeed(edge.highway, mode: mode)
                var seconds = edge.meters / max(1, speed / 3.6)
                if mode == .bike && ["primary", "secondary", "trunk"].contains(edge.highway) { seconds *= 1.45 }
                if mode == .walk && edge.highway == "steps" { seconds *= 1.25 }
                let next = current.cost + seconds
                if next < (costs[edge.to] ?? .greatestFiniteMagnitude) {
                    costs[edge.to] = next; previous[edge.to] = (current.id, edge)
                    let heuristic = Self.distance(node, target) / max(0.5, graphMaxSpeedMps[mode.rawValue] ?? 1)
                    open.push(Item(id: edge.to, cost: next + heuristic))
                }
            }
        }
        guard let duration = costs[target.id] else { return nil }
        var chain = [target], used: [Edge] = [], cursor = target.id
        while cursor != source.id {
            guard let step = previous[cursor], let node = nodeByID[step.0] else { return nil }
            used.append(step.1); chain.append(node); cursor = step.0
            if chain.count > 100_000 { return nil }
        }
        chain.reverse(); used.reverse()
        guard chain.count >= 2 else { return nil }
        let rawLine = [start] + chain.map { LatLng($0.lat, $0.lon) } + [end]
        var line: [LatLng] = []
        for point in rawLine where line.last.map({ $0.distance(to: point) > 1 }) ?? true { line.append(point) }
        guard line.count >= 2 else { return nil }
        let cumulative = Geo.cumulative(line), total = cumulative.last ?? 0
        var steps = [Maneuver(type: .depart, instruction: L.t("Rozpocznij trasę", "Route starten", "Start route"),
                                location: line[0], alongMeters: 0, distanceMeters: 0)]
        if chain.count > 2 {
            var edgeIndex = 0
            while edgeIndex < used.count {
                if used[edgeIndex].roundabout {
                    let firstRoundaboutEdge = edgeIndex
                    while edgeIndex + 1 < used.count && used[edgeIndex + 1].roundabout { edgeIndex += 1 }
                    let lastRoundaboutEdge = edgeIndex
                    var exitNumber = 0
                    if lastRoundaboutEdge + 1 < used.count {
                        for nodeIndex in (firstRoundaboutEdge + 1)...(lastRoundaboutEdge + 1) {
                            let node = chain[nodeIndex]
                            let previousID = chain[nodeIndex - 1].id
                            let exits = (adjacency[node.id] ?? []).filter {
                                $0.to != previousID && !$0.roundabout &&
                                permitted($0, mode: mode, avoidHighways: avoidHighways, avoidTolls: avoidTolls)
                            }
                            exitNumber += exits.count
                        }
                    }
                    let entry = chain[firstRoundaboutEdge]
                    let location = LatLng(entry.lat, entry.lon)
                    let along = Geo.project(location, on: line, cumulative: cumulative).along
                    let road = used.dropFirst(firstRoundaboutEdge).prefix(lastRoundaboutEdge - firstRoundaboutEdge + 1)
                        .compactMap(\.name).first
                    let instruction = L.t("Zjazd z ronda, \(max(1, exitNumber)). zjazd",
                                           "Im Kreisverkehr die \(max(1, exitNumber)). Ausfahrt nehmen",
                                           "Take the \(max(1, exitNumber)) exit at the roundabout")
                    steps.append(Maneuver(type: .roundabout, instruction: instruction, location: location,
                                          alongMeters: along, distanceMeters: 0, road: road, exit: max(1, exitNumber)))
                    edgeIndex += 1
                    continue
                }

                let nodeIndex = edgeIndex + 1
                if nodeIndex < chain.count - 1,
                   !used[edgeIndex].roundabout, !used[nodeIndex].roundabout {
                    let previous = used[edgeIndex], next = used[nodeIndex]
                    let node = chain[nodeIndex]
                    let a = LatLng(chain[nodeIndex - 1].lat, chain[nodeIndex - 1].lon)
                    let b = LatLng(node.lat, node.lon)
                    let c = LatLng(chain[nodeIndex + 1].lat, chain[nodeIndex + 1].lon)
                    let delta = (Geo.bearing(b, c) - Geo.bearing(a, b) + 540).truncatingRemainder(dividingBy: 360) - 180
                    let junctionDegree = (adjacency[node.id] ?? []).filter {
                        permitted($0, mode: mode, avoidHighways: avoidHighways, avoidTolls: avoidTolls)
                    }.count
                    let nameChanged = previous.name != next.name && (previous.name != nil || next.name != nil)
                    if junctionDegree > 2 || nameChanged {
                        let type: ManeuverType
                        let phrase: String
                        if abs(delta) < 38 {
                            type = .straight
                            phrase = L.t("Jedź dalej", "Weiterfahren", "Continue")
                        } else if delta > 0 {
                            type = .turnRight
                            phrase = L.t("Skręć w prawo", "Rechts abbiegen", "Turn right")
                        } else {
                            type = .turnLeft
                            phrase = L.t("Skręć w lewo", "Links abbiegen", "Turn left")
                        }
                        let along = Geo.project(b, on: line, cumulative: cumulative).along
                        let name = next.name
                        let localizedInstruction = name.map { phrase + L.t(" na ", " auf ", " onto ") + $0 } ?? phrase
                        steps.append(Maneuver(type: type, instruction: localizedInstruction, location: b,
                                              alongMeters: along, distanceMeters: 0, road: name))
                    }
                }
                edgeIndex += 1
            }
        }
        steps.append(Maneuver(type: .arrive, instruction: L.t("Jesteś na miejscu", "Sie haben Ihr Ziel erreicht", "You have arrived"),
                              location: line[line.count - 1], alongMeters: total, distanceMeters: 0))
        steps.sort { $0.alongMeters < $1.alongMeters }
        for i in 0..<(steps.count - 1) { steps[i].distanceMeters = max(0, steps[i + 1].alongMeters - steps[i].alongMeters) }
        return Route(mode: mode, polyline: line, distanceMeters: total, typicalSeconds: duration,
                     trafficSeconds: nil, summary: used.compactMap(\.name).first, maneuvers: steps, source: "offline-osm")
    }

    private func permitted(_ e: Edge, mode: TravelMode, avoidHighways: Bool, avoidTolls: Bool) -> Bool {
        if avoidHighways && ["motorway", "motorway_link", "trunk", "trunk_link"].contains(e.highway) { return false }
        if avoidTolls && e.toll { return false }
        if mode == .drive && ["cycleway", "footway", "pedestrian", "steps", "path", "bridleway"].contains(e.highway) { return false }
        if mode == .bike && ["motorway", "motorway_link", "steps"].contains(e.highway) { return false }
        if mode == .walk && ["motorway", "motorway_link"].contains(e.highway) { return false }
        if e.oneWay && !(mode == .walk) && !(mode == .bike && e.bicycleBothWays) {
            if e.reverseOnly != e.reversed { return false }
        }
        return true
    }
    private func defaultSpeed(_ h: String, mode: TravelMode) -> Double {
        switch mode {
        case .drive:
            switch h { case "motorway": return 100; case "trunk": return 80; case "primary": return 65
            case "secondary": return 55; case "tertiary": return 45; case "living_street": return 10
            case "service": return 20; default: return 35 }
        case .bike: return ["cycleway", "path"].contains(h) ? 17 : 15
        case .walk: return 4.5
        }
    }
}

private final class OSMXMLReader: NSObject, XMLParserDelegate {
    private(set) var nodes: [Int64: OfflineOSMRouter.Node] = [:]
    private(set) var ways: [OfflineOSMRouter.WayDraft] = []
    private var currentWay: OfflineOSMRouter.WayDraft?
    private var currentNode: OfflineOSMRouter.Node?
    private let data: Data
    init(data: Data) { self.data = data; super.init() }
    func read() -> Bool {
        let parser = XMLParser(data: data); parser.delegate = self
        parser.shouldResolveExternalEntities = false
        return parser.parse()
    }
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        switch elementName {
        case "node":
            if let id = Int64(attributeDict["id"] ?? ""), let lat = Double(attributeDict["lat"] ?? ""),
               let lon = Double(attributeDict["lon"] ?? "") {
                currentNode = OfflineOSMRouter.Node(id: id, lat: lat, lon: lon)
            }
        case "way":
            if let id = Int64(attributeDict["id"] ?? "") { currentWay = OfflineOSMRouter.WayDraft(id: id) }
        case "nd":
            if let ref = Int64(attributeDict["ref"] ?? "") { currentWay?.refs.append(ref) }
        case "tag":
            if let key = attributeDict["k"], let value = attributeDict["v"] { currentWay?.tags[key] = value }
        default: break
        }
    }
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "node", let node = currentNode { nodes[node.id] = node; currentNode = nil }
        if elementName == "way", let way = currentWay { ways.append(way); currentWay = nil }
    }
}
