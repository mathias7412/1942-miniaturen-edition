import Foundation
import MiniaturenCore

// On macOS -Duser.home redirects maps, but not java.util.prefs (CFPreferences).
enum SkinSelection {
    private static let domain = "games.strategy.triplea"
    private static let root = "/games/strategy/triplea/"
    private static let skins = ["world_war_ii_v5_1942/": "1942 Miniaturen-Edition",
                                "world_war_ii_pacific/": "Pacific 1940 Miniaturen-Edition"]
    private static var file: URL {
        URL.applicationSupportDirectory.appendingPathComponent("TripleA Miniaturen/Skins.json")
    }

    private static func preferences() throws -> UserDefaults {
        guard let prefs = UserDefaults(suiteName: domain) else {
            throw LauncherError.processFailed("TripleA-Einstellungen sind nicht verfügbar.")
        }
        return prefs
    }

    static func backup() throws {
        let manager = FileManager.default
        if manager.fileExists(atPath: file.path) {
            _ = try readBackup()
            return
        }
        let data = try preferences().dictionary(forKey: root)
        let ui = data?["ui/"] as? [String: Any]
        var previous = [String: String]()
        for map in skins.keys {
            previous[map] = (ui?[map] as? [String: Any])?["MapSkin"] as? String
        }
        try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(previous).write(to: file, options: .withoutOverwriting)
    }

    private static func readBackup() throws -> [String: String] {
        try JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))
    }

    static func restore() throws {
        let previous = try readBackup()
        let prefs = try preferences()
        var data = prefs.dictionary(forKey: root) ?? [:]
        var ui = data["ui/"] as? [String: Any] ?? [:]
        for (map, skin) in skins {
            guard var node = ui[map] as? [String: Any], node["MapSkin"] as? String == skin else { continue }
            node["MapSkin"] = previous[map]
            ui[map] = node
        }
        data["ui/"] = ui
        prefs.set(data, forKey: root)
        guard prefs.synchronize() else {
            throw LauncherError.processFailed("Skin-Auswahl konnte nicht zurückgesetzt werden.")
        }
        try FileManager.default.removeItem(at: file)
    }
}
