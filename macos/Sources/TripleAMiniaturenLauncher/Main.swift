import AppKit
import Foundation
import MiniaturenCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var receivedDocument = false
    private var launcherWindow: NSWindow?
    private var statusLabel: NSTextField?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        guard !receivedDocument else { return }
        if CommandLine.arguments.count == 2, !CommandLine.arguments[1].hasPrefix("-") {
            _ = openSavegame(URL(fileURLWithPath: CommandLine.arguments[1]))
        } else {
            showLauncherWindow()
        }
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        openSavegame(URL(fileURLWithPath: filename))
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        guard filenames.count == 1, let filename = filenames.first else {
            showError("Bitte jeweils nur eine .tsvg-Datei gleichzeitig öffnen.")
            sender.reply(toOpenOrPrint: .failure)
            return
        }
        let succeeded = openSavegame(URL(fileURLWithPath: filename))
        sender.reply(toOpenOrPrint: succeeded ? .success : .failure)
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows flag: Bool
    ) -> Bool {
        if !flag { showLauncherWindow() }
        return true
    }

    @objc private func startTripleA() {
        _ = launchGame(savegame: nil)
    }

    private func openSavegame(_ url: URL) -> Bool {
        receivedDocument = true
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              TripleAInstallation.isSavegame(url),
              FileManager.default.isReadableFile(atPath: url.path) else {
            showError(LauncherError.invalidSavegame(url).localizedDescription)
            return false
        }
        return launchGame(savegame: url)
    }

    private func launchGame(savegame: URL?) -> Bool {
        do {
            let installation = try TripleAInstallation.detect()
            let packageRoot = Bundle.main.resourceURL!
                .appendingPathComponent("MiniaturenEdition", isDirectory: true)
            try SkinSelection.backup()
            let warnings = try installSkins(installation: installation, packageRoot: packageRoot)

            let classes = packageRoot.appendingPathComponent("classes", isDirectory: true)
            let classpath = "\(classes.path):\(installation.engine.path)"
            let process = Process()
            process.executableURL = installation.java
            process.currentDirectoryURL = installation.root
            process.arguments = TripleAInstallation.engineArguments(
                classpath: classpath, savegame: savegame)
            try process.run()
            launcherWindow?.orderOut(nil)
            statusLabel?.stringValue = "TripleA wurde gestartet."
            if warnings.count == 2 {
                showWarning(warnings.joined(separator: "\n"))
            }
            return true
        } catch {
            showError(error.localizedDescription)
            return false
        }
    }

    private func installSkins(installation: TripleAInstallation, packageRoot: URL) throws -> [String] {
        let logback = packageRoot.appendingPathComponent("Quellcode/Install-Logback.xml")
        let classpath = "\(packageRoot.appendingPathComponent("classes").path):\(installation.engine.path)"
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("triplea-miniaturen-install-\(UUID().uuidString).log")
        guard FileManager.default.createFile(atPath: logURL.path, contents: nil) else {
            throw LauncherError.processFailed("Das Protokoll für die Skin-Installation konnte nicht angelegt werden.")
        }
        defer { try? FileManager.default.removeItem(at: logURL) }

        let logHandle = try FileHandle(forWritingTo: logURL)
        defer { try? logHandle.close() }
        let installer = Process()
        installer.executableURL = installation.java
        installer.currentDirectoryURL = installation.root
        installer.arguments = [
            "-Xmx1g",
            "-Djava.awt.headless=true",
            "-Dlogback.configurationFile=\(logback.path)",
            "-cp", classpath,
            "InstallBundle", packageRoot.path
        ]
        installer.standardOutput = logHandle
        installer.standardError = logHandle
        try installer.run()
        installer.waitUntilExit()
        guard installer.terminationStatus == 0 else {
            let details = (try? String(contentsOf: logURL, encoding: .utf8)) ?? "Keine weiteren Details."
            throw LauncherError.processFailed(
                "Die Miniaturen konnten nicht für die installierten Karten eingerichtet werden.\n\n\(details)")
        }
        try logHandle.synchronize()
        let output = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        return output.split(whereSeparator: \.isNewline)
            .map(String.init)
            .filter { $0.hasPrefix("Fuer die ") }
    }

    private func showLauncherWindow() {
        if let launcherWindow {
            launcherWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let title = NSTextField(labelWithString: "TripleA Miniaturen")
        title.font = .boldSystemFont(ofSize: 22)
        let description = NSTextField(wrappingLabelWithString:
            "Startet TripleA mit den Miniaturen für 1942 und Pacific 1940.\nZum Öffnen eines E-Mail-Spielstands die .tsvg-Datei im Finder doppelklicken.")
        description.maximumNumberOfLines = 0
        let button = NSButton(title: "TripleA starten", target: self, action: #selector(startTripleA))
        button.bezelStyle = .rounded
        button.keyEquivalent = "\r"
        let status = NSTextField(labelWithString: "")
        status.textColor = .secondaryLabelColor
        statusLabel = status

        let stack = NSStackView(views: [title, description, button, status])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 480, height: 220))
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -28),
            stack.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            description.widthAnchor.constraint(equalToConstant: 424)
        ])

        let window = NSWindow(
            contentRect: content.frame,
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        window.title = "TripleA Miniaturen"
        window.contentView = content
        window.center()
        window.makeKeyAndOrderFront(nil)
        launcherWindow = window
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showWarning(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Eine Miniaturen-Karte fehlt"
        alert.informativeText = "TripleA wurde gestartet, aber die folgende Basiskarte ist nicht installiert:\n\n\(message)\n\nLade die Karte über TripleA → Download Maps und starte den Launcher danach erneut."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "TripleA Miniaturen konnte nicht gestartet werden"
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

@main
struct LauncherEntry {
    @MainActor
    static func main() {
        if CommandLine.arguments == [CommandLine.arguments[0], "--restore-skins"] {
            do { try SkinSelection.restore() }
            catch { FileHandle.standardError.write(Data(error.localizedDescription.utf8)); exit(1) }
            return
        }
        let application = NSApplication.shared
        let menu = NSMenu()
        let item = menu.addItem(withTitle: "Miniaturen", action: nil, keyEquivalent: "")
        item.submenu = NSMenu()
        item.submenu?.addItem(withTitle: "TripleA Miniaturen beenden",
                              action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        application.mainMenu = menu
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) {
            application.run()
        }
    }
}