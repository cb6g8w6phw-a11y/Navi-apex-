import Foundation

/// One-way, non-destructive bridge from Navi's legacy UserDefaults keys to Kite's
/// PrefStore("settings") namespace. Unsupported values remain untouched in the old domain.
enum NaviLegacyMigration {
    private static let defaults = UserDefaults.standard
    private static let marker = "naviApex.kiteSettingsMigration.v1"

    static func run() {
        guard !defaults.bool(forKey: marker) else { return }

        // Kite's iOS PrefStore stores settings under "settings.<key>".
        let booleanKeys = [
            "voice", "traffic", "satellite", "terrain", "transitLines",
            "avoidTolls", "avoidHighways", "noGoogle", "speedCameras",
            "plateCameras", "cameraWarnings", "speedingAlert", "waze",
            "wazeAsked", "wazeOnMap", "wazeVoice", "wazeHeatmap",
            "policeRisk", "policeAircraft", "parkingButton"
        ]
        for key in booleanKeys {
            guard defaults.object(forKey: key) != nil,
                  defaults.object(forKey: "settings.\(key)") == nil,
                  let value = defaults.object(forKey: key) as? NSNumber else { continue }
            defaults.set(value, forKey: "settings.\(key)")
        }

        let integerKeys = ["wazeMaxAge"]
        for key in integerKeys {
            guard defaults.object(forKey: key) != nil,
                  defaults.object(forKey: "settings.\(key)") == nil,
                  let value = defaults.object(forKey: key) as? NSNumber else { continue }
            defaults.set(value, forKey: "settings.\(key)")
        }

        // Kite expects enum names, while Navi stored lower-case display values.
        if defaults.object(forKey: "settings.theme") == nil,
           let old = defaults.string(forKey: "theme")?.lowercased() {
            let mapped: String
            switch old {
            case "dark": mapped = "DARK"
            case "light": mapped = "LIGHT"
            default: mapped = "SYSTEM"
            }
            defaults.set(mapped, forKey: "settings.theme")
        }

        // Both apps use the same Waze kind keys (police, accident, hazard, weather, roadworks, closure, jam).
        if defaults.object(forKey: "settings.wazeKinds") == nil,
           let kinds = defaults.stringArray(forKey: "wazeKinds") {
            defaults.set(kinds, forKey: "settings.wazeKinds")
        }

        // Keep unsupported legacy settings and all fuel credentials/data intact for later integration.
        // Mark complete only after the compatible subset has been copied.
        defaults.set(true, forKey: marker)
    }
}
