import Foundation
import MiniaturenCore

@main
struct InstallationTests {
    static func main() throws {
        try testUsesBundledRuntimeFromConfiguredAppWithSpacesAndUnicode()
        try testRejectsUnsupportedEngineVersion()
        try testBuildsPBEMArgumentsWithoutShellReparsing()
        try testRecognizesOnlyTSVGSavegamesCaseInsensitively()
        print("PASS: 4 launcher configuration tests")
    }

    private static func testUsesBundledRuntimeFromConfiguredAppWithSpacesAndUnicode() throws {
        let base = temporaryDirectory("TripleA Installation Ä")
        defer { try? FileManager.default.removeItem(at: base) }
        let expected = try makeInstallation(at: base, version: "2026-12.16.16221")
        let found = try TripleAInstallation.detect(
            environment: ["TRIPLEA_HOME": base.path],
            defaultRoot: URL(fileURLWithPath: "/Applications/TripleA.app"))
        try expect(found.root == base.standardizedFileURL, "configured root preserved")
        try expect(found.java == expected.java, "bundled Java detected")
        try expect(found.engine == expected.engine,
                   "engine detected: got \(found.engine.path), expected \(expected.engine.path)")
        try expect(found.version == "2026-12.16.16221", "engine version parsed")
    }

    private static func testRejectsUnsupportedEngineVersion() throws {
        let base = temporaryDirectory("TripleA Unsupported")
        defer { try? FileManager.default.removeItem(at: base) }
        _ = try makeInstallation(at: base, version: "2026-12.16.16222")
        do {
            _ = try TripleAInstallation.detect(
                environment: ["TRIPLEA_HOME": base.path],
                defaultRoot: URL(fileURLWithPath: "/Applications/TripleA.app"))
            throw TestFailure(message: "unsupported engine should be rejected")
        } catch let error as TestFailure {
            throw error
        } catch {
            try expect(String(describing: error).contains("2026-12.16.16222"),
                       "unsupported version appears in error")
        }
    }

    private static func testBuildsPBEMArgumentsWithoutShellReparsing() throws {
        let save = URL(fileURLWithPath: "/tmp/Mein Spiel – Ägäis.tsvg")
        let classpath = "/tmp/Miniaturen Paket/classes:/Applications/TripleA.app/engine.jar"
        let args = TripleAInstallation.engineArguments(classpath: classpath, savegame: save)
        try expect(args.contains("-Dtriplea.start=pbem"), "PBEM flag included")
        try expect(args.contains("-Dtriplea.game=/tmp/Mein Spiel – Ägäis.tsvg"),
                   "save path preserved as one argument")
        try expect(args.contains(classpath), "Unix classpath preserved as one argument")
        try expect(args.last == "org.triplea.game.client.HeadedGameRunner", "main class last")
    }

    private static func testRecognizesOnlyTSVGSavegamesCaseInsensitively() throws {
        try expect(TripleAInstallation.isSavegame(URL(fileURLWithPath: "Süden.TSVG")),
                   "uppercase TSVG accepted")
        try expect(!TripleAInstallation.isSavegame(URL(fileURLWithPath: "Süden.zip")),
                   "other extension rejected")
    }

    private static func makeInstallation(at root: URL, version: String) throws
        -> (java: URL, engine: URL) {
        let java = root.appendingPathComponent(
            "Contents/Resources/jre.bundle/Contents/Home/bin/java")
        let engine = root.appendingPathComponent(
            "Contents/Resources/app/bin/game-headed-\(version).jar")
        try FileManager.default.createDirectory(
            at: java.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: engine.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: java)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: java.path)
        try Data().write(to: engine)
        return (java.standardizedFileURL, engine.standardizedFileURL.resolvingSymlinksInPath())
    }

    private static func temporaryDirectory(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(
            "\(name)-\(UUID().uuidString)")
    }

    private static func expect(_ condition: Bool, _ message: String) throws {
        if !condition { throw TestFailure(message: message) }
    }
}

struct TestFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}
