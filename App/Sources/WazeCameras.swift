import Foundation
import Compression

/**
 * Fixed speed cameras from Waze's own map tiles.
 *
 * Ported from Kite Maps (https://github.com/MatteoFX1/kite-maps),
 * Copyright (C) MatteoFX1 and contributors, GPL-3.0-or-later.
 * Kept alongside OpenStreetMap cameras; nearby duplicates are merged.
 */
public actor WazeCameras {
    public static let shared = WazeCameras()
    private struct CachedTile: Codable {
        let fetchedAt: Date
        let cameras: [RoadCamera]
    }
    private struct DiskCache: Codable { var tiles: [String: CachedTile] }
    private var tiles: [Int: CachedTile] = [:]
    private let cacheLifetime: TimeInterval = 7 * 24 * 60 * 60
    private var cacheLoaded = false
    private var saveTask: Task<Void, Never>?

    private init() {}

    private var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("waze-camera-tiles.json")
    }

    private func loadDiskCacheIfNeeded() {
        guard !cacheLoaded else { return }
        cacheLoaded = true
        guard let url = cacheURL, let data = try? Data(contentsOf: url),
              let saved = try? JSONDecoder().decode(DiskCache.self, from: data) else { return }
        let now = Date()
        for (key, tile) in saved.tiles {
            guard let id = Int(key) else { continue }
            let age = now.timeIntervalSince(tile.fetchedAt)
            if age >= 0, age < cacheLifetime { tiles[id] = tile }
        }
    }

    private func scheduleDiskSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            await self?.saveDiskCache()
        }
    }

    private func saveDiskCache() {
        guard let url = cacheURL else { return }
        let cache = DiskCache(tiles: Dictionary(uniqueKeysWithValues: tiles.map { (String($0.key), $0.value) }))
        guard let data = try? JSONEncoder().encode(cache) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static let rows = 18_000
    private static let maxRouteTiles = 700

    private func tileID(_ point: LatLng) -> Int {
        let x = (Int(point.lng * 1_000_000) + 180_000_000) / 10_000
        let y = (Int(point.lat * 1_000_000) + 90_000_000) / 10_000
        return x * Self.rows + y
    }

    private func tileIDs(_ line: [LatLng]) -> [Int] {
        guard var last = line.first else { return [] }
        var result = Set<Int>()
        func add(_ point: LatLng) {
            result.insert(tileID(point))
            for dy in [0.0014, -0.0014] {
                for dx in [0.0022, -0.0022] {
                    result.insert(tileID(LatLng(point.lat + dy, point.lng + dx)))
                }
            }
        }
        add(last)
        for point in line.dropFirst() {
            let distance = last.distance(to: point)
            let steps = max(1, Int(ceil(distance / 250)))
            for step in 1...steps {
                let t = Double(step) / Double(steps)
                add(LatLng(last.lat + (point.lat - last.lat) * t,
                           last.lng + (point.lng - last.lng) * t))
            }
            last = point
        }
        return Array(result).prefix(Self.maxRouteTiles).map { $0 }
    }

    /// Fetch Waze camera tiles near a route. A nil response means the feed was unavailable;
    /// an empty list means the feed answered but no additional cameras were found.
    public func alongRoute(_ line: [LatLng], near: LatLng) async -> [RoadCamera]? {
        guard line.count >= 2, AppSettings.shared.waze else { return [] }
        loadDiskCacheIfNeeded()
        let ids = tileIDs(line)
        let now = Date()
        for (id, tile) in tiles {
            if now.timeIntervalSince(tile.fetchedAt) > cacheLifetime { tiles[id] = nil }
        }
        let missing = ids.filter { tiles[$0] == nil }
        if !missing.isEmpty, let data = await WazeLive.shared.mapTiles(ids: missing, near: near) {
            for (id, bytes) in data {
                if let cameras = Self.parse(bytes) {
                    tiles[id] = CachedTile(fetchedAt: now, cameras: cameras)
                }
            }
            scheduleDiskSave()
        }
        let known = ids.flatMap { tiles[$0]?.cameras ?? [] }
        if known.isEmpty && !missing.isEmpty { return nil }
        return known
    }

    /// Fetch Waze camera tiles covering the visible map area (Kite Maps viewport flow).
    /// The request is bounded to 80 tiles; cached tiles are reused for seven days.
    public func inViewport(south: Double, west: Double, north: Double, east: Double,
                           near: LatLng) async -> [RoadCamera]? {
        guard AppSettings.shared.waze,
              south.isFinite, west.isFinite, north.isFinite, east.isFinite,
              south < north, west < east else { return [] }
        loadDiskCacheIfNeeded()

        let sw = tileID(LatLng(south, west))
        let ne = tileID(LatLng(north, east))
        let x0 = sw / Self.rows, x1 = ne / Self.rows
        let y0 = sw % Self.rows, y1 = ne % Self.rows
        guard x1 >= x0, y1 >= y0 else { return [] }
        let count = (x1 - x0 + 1) * (y1 - y0 + 1)
        guard count > 0, count <= 80 else { return [] }

        var ids: [Int] = []
        ids.reserveCapacity(count)
        for x in x0...x1 {
            for y in y0...y1 { ids.append(x * Self.rows + y) }
        }

        let now = Date()
        for (id, tile) in tiles where now.timeIntervalSince(tile.fetchedAt) > cacheLifetime {
            tiles[id] = nil
        }
        let missing = ids.filter { tiles[$0] == nil }
        if !missing.isEmpty, let data = await WazeLive.shared.mapTiles(ids: missing, near: near) {
            for (id, bytes) in data {
                if let cameras = Self.parse(bytes) {
                    tiles[id] = CachedTile(fetchedAt: now, cameras: cameras)
                }
            }
            scheduleDiskSave()
        }

        let known = ids.flatMap { tiles[$0]?.cameras ?? [] }
        if known.isEmpty && !missing.isEmpty { return nil }
        return known
    }

    /// Merge Waze's cameras with OSM. OSM wins within 60 m; Waze duplicates within 12 m collapse.
    public static func merge(base: [RoadCamera], waze: [RoadCamera]) -> [RoadCamera] {
        guard !waze.isEmpty else { return base }
        var output = base
        let mapped = base.filter { [.speed, .redLight, .combined].contains($0.kind) && $0.id > 0 }
        var added = base.filter { $0.id < 0 }
        func sameEnforcement(_ lhs: RoadCamera.Kind, _ rhs: RoadCamera.Kind) -> Bool {
            if lhs == rhs { return true }
            if lhs == .combined { return rhs == .speed || rhs == .redLight }
            if rhs == .combined { return lhs == .speed || lhs == .redLight }
            return false
        }
        for camera in waze {
            if output.contains(where: { $0.id == camera.id }) { continue }
            if mapped.contains(where: { existing in
                sameEnforcement(existing.kind, camera.kind) &&
                abs(existing.location.lat - camera.location.lat) < 0.001 &&
                existing.location.distance(to: camera.location) < 60
            }) { continue }
            if added.contains(where: { existing in
                sameEnforcement(existing.kind, camera.kind) &&
                abs(existing.location.lat - camera.location.lat) < 0.001 &&
                existing.location.distance(to: camera.location) < 12
            }) { continue }
            added.append(camera)
            output.append(camera)
        }
        return output
    }

    private static func u32(_ bytes: Data, _ offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= bytes.count else { return 0 }
        return UInt32(bytes[offset]) |
            (UInt32(bytes[offset + 1]) << 8) |
            (UInt32(bytes[offset + 2]) << 16) |
            (UInt32(bytes[offset + 3]) << 24)
    }

    private static func inflate(_ bytes: Data, offset: Int, packedSize: Int, fullSize: Int) -> Data? {
        guard packedSize > 0, fullSize > 0, fullSize <= 8_000_000,
              offset >= 0, offset + packedSize <= bytes.count else { return nil }
        var output = Data(count: fullSize)
        let decoded = output.withUnsafeMutableBytes { dst in
            bytes.withUnsafeBytes { src in
                guard let dstBase = dst.bindMemory(to: UInt8.self).baseAddress,
                      let srcBase = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(dstBase, fullSize, srcBase.advanced(by: offset),
                                                 packedSize, nil, COMPRESSION_ZLIB)
            }
        }
        guard decoded == fullSize else { return nil }
        return output
    }

    /// Parse the WZDF tile envelope and its table 25 (camera records) and table 26 (tile id).
    public static func parse(_ data: Data) -> [RoadCamera]? {
        let magic: [UInt8] = [87, 90, 68, 70] // WZDF
        var header: Int?
        if data.count >= 20 {
            for offset in 0...(data.count - 20) {
                if data[offset] == magic[0], data[offset + 1] == magic[1],
                   data[offset + 2] == magic[2], data[offset + 3] == magic[3] {
                    header = offset
                    break
                }
            }
        }
        guard let start = header else { return nil }
        let packed = Int(u32(data, start + 12))
        let full = Int(u32(data, start + 16))
        guard let unpacked = inflate(data, offset: start + 20, packedSize: packed, fullSize: full) else { return nil }
        return parseTables(unpacked)
    }

    // Waze table 25 camera record kinds observed in Kite's Waze tile fixture:
    // 2 = speed camera, 3 = red-light camera. Keep unknown kinds out rather than guessing.
    static func parseTables(_ bytes: Data) -> [RoadCamera]? {
        let tableCount = Int(u32(bytes, 0))
        let bits = Int(u32(bytes, 4))
        guard tableCount > 26, tableCount < 200, (0...15).contains(bits),
              8 + tableCount * 4 <= bytes.count else { return nil }
        let base = 8 + tableCount * 4
        let mask = (1 << bits) - 1
        func table(_ index: Int) -> Data {
            let start = index == 0 ? 0 : (Int(u32(bytes, 8 + (index - 1) * 4)) + mask) & ~mask
            let end = Int(u32(bytes, 8 + index * 4))
            guard end > start, base + end <= bytes.count else { return Data() }
            return bytes.subdata(in: (base + start)..<(base + end))
        }
        let header = table(26)
        guard header.count >= 4 else { return nil }
        let tile = Int(u32(header, 0))
        let west = Double(tile / rows * 10_000 - 180_000_000) / 1_000_000
        let south = Double(tile % rows * 10_000 - 90_000_000) / 1_000_000
        let records = table(25)
        var cameras: [RoadCamera] = []
        var offset = 0
        while offset + 16 <= records.count {
            // Waze stores coordinates as signed millionths of a degree.
            // Decode as Int32 so western and southern hemisphere positions remain negative.
            let lng = Double(Int32(bitPattern: u32(records, offset))) / 1_000_000
            let lat = Double(Int32(bitPattern: u32(records, offset + 4))) / 1_000_000
            let rawKind = records[offset + 10]
            let limit = records[offset + 11]
            let number = Int(records[offset + 12]) | (Int(records[offset + 13]) << 8)
            offset += 16
            let cameraKind: RoadCamera.Kind
            switch rawKind {
            case 2: cameraKind = .speed
            case 3: cameraKind = .redLight
            default: continue
            }
            guard lat >= Double(south) - 0.001, lat <= Double(south) + 0.011,
                  lng >= Double(west) - 0.001, lng <= Double(west) + 0.011 else { continue }
            cameras.append(RoadCamera(id: -(Int64(tile) * 100_000 + Int64(number) + 1),
                                      kind: cameraKind, location: LatLng(lat, lng),
                                      maxspeedKmh: limit > 0 ? Double(limit) : nil))
        }
        return cameras
    }
}
