import Foundation

public enum LauncherError: LocalizedError {
    case installationNotFound(URL)
    case runtimeNotFound(URL)
    case engineNotFound(URL)
    case unsupportedEngine(String, supported: [String])
    case invalidSavegame(URL)
    case processFailed(String)

    public var errorDescription: String? {
        switch self {
        case .installationNotFound(let root):
            return "TripleA.app wurde unter \(root.path) nicht gefunden. Installiere TripleA oder setze TRIPLEA_HOME auf den Pfad zur TripleA.app."
        case .runtimeNotFound(let java):
            return "Die mit TripleA ausgelieferte Java-Runtime fehlt oder ist nicht ausführbar: \(java.path)"
        case .engineNotFound(let directory):
            return "Die TripleA-Engine wurde in \(directory.path) nicht gefunden. Prüfe die Installation."
        case .unsupportedEngine(let version, let supported):
            return "TripleA-Engine \(version) ist nicht freigegeben. Unterstützt: \(supported.joined(separator: ", "))."
        case .invalidSavegame(let file):
            return "Bitte eine vorhandene TripleA-Spielstandsdatei mit der Endung .tsvg auswählen: \(file.path)"
        case .processFailed(let detail):
            return detail
        }
    }
}

public struct TripleAInstallation: Equatable {
    public static let supportedEngineVersions = [
        "2026-12.16.16219",
        "2026-12.16.16221"
    ]

    public let root: URL
    public let java: URL
    public let engine: URL
    public let version: String

    public static func detect(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        defaultRoot: URL = URL(fileURLWithPath: "/Applications/TripleA.app"),
        fileManager: FileManager = .default
    ) throws -> TripleAInstallation {
        let requestedRoot = environment["TRIPLEA_HOME"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? defaultRoot
        let root = requestedRoot.standardizedFileURL
        guard fileManager.fileExists(atPath: root.path) else {
            throw LauncherError.installationNotFound(root)
        }

        let java = root.appendingPathComponent(
            "Contents/Resources/jre.bundle/Contents/Home/bin/java")
        guard fileManager.isExecutableFile(atPath: java.path) else {
            throw LauncherError.runtimeNotFound(java)
        }

        let engineDirectory = root.appendingPathComponent("Contents/Resources/app/bin")
        let candidates = (try? fileManager.contentsOfDirectory(
            at: engineDirectory, includingPropertiesForKeys: nil)) ?? []
        let engineFiles = candidates.filter {
            $0.lastPathComponent.hasPrefix("game-headed-") && $0.pathExtension == "jar"
        }
        guard !engineFiles.isEmpty else {
            throw LauncherError.engineNotFound(engineDirectory)
        }

        let engineByVersion = engineFiles.reduce(into: [String: URL]()) { result, file in
            let name = file.deletingPathExtension().lastPathComponent
            let version = String(name.dropFirst("game-headed-".count))
            result[version] = file.resolvingSymlinksInPath()
        }
        let matchingVersions = supportedEngineVersions.filter { engineByVersion[$0] != nil }
        guard let version = matchingVersions.first, let engine = engineByVersion[version] else {
            let found = engineByVersion.keys.sorted().joined(separator: ", ")
            throw LauncherError.unsupportedEngine(found.isEmpty ? "unbekannt" : found,
                                                   supported: supportedEngineVersions)
        }
        return TripleAInstallation(root: root, java: java, engine: engine, version: version)
    }

    public static func isSavegame(_ url: URL) -> Bool {
        url.pathExtension.caseInsensitiveCompare("tsvg") == .orderedSame
    }

    public static func engineArguments(classpath: String, savegame: URL? = nil) -> [String] {
        var arguments = ["-Xmx4g", "--enable-native-access=ALL-UNNAMED"]
        if let savegame {
            arguments.append("-Dtriplea.start=pbem")
            arguments.append("-Dtriplea.game=\(savegame.standardizedFileURL.path)")
        }
        arguments.append(contentsOf: ["-cp", classpath,
                                      "org.triplea.game.client.HeadedGameRunner"])
        return arguments
    }
}
