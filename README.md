# TripleA Miniaturen-Edition

Grafik-Erweiterung für TripleA World War II v5 1942 mit eigenen Miniaturen, HD-Zoom und überarbeiteten Kartengrenzen. Die Windows-Version bleibt unverändert. Dieses Repository ergänzt einen macOS-Launcher; die gemeinsamen Java-Klassen und Grafiken werden beim Build checksum-geprüft aus dem v1.2-Release-Asset übernommen, statt sie ein zweites Mal im Git-Repository abzulegen.

## macOS-Launcher bauen

Voraussetzungen für den Build: macOS 13 oder neuer, Swift 6, Xcode Command Line Tools, `curl`, `unzip`, `ditto`, `codesign` und `plutil`. Für den normalen Betrieb ist keine separate Java-Installation nötig: der Launcher nutzt die Runtime aus `TripleA.app`.

```sh
./scripts/build-macos.sh
```

Das Skript lädt das festgelegte v1.2-Referenzpaket, prüft dessen SHA-256 (`4bca262cc1a2a2a51f39c45f721553513e436946ca007738b9a741e46bc5f390`) und baut:

- App: `build/macos/TripleA Miniaturen.app`
- ZIP: `dist/TripleA-Miniaturen-macOS-universal.zip` (arm64 + x86_64 Launcher)

Ein vorhandenes Referenzpaket kann ohne erneuten Download übergeben werden:

```sh
MINIATUREN_RELEASE_ZIP="$HOME/Downloads/TripleA-Miniaturen-Edition-v1.2.zip" ./scripts/build-macos.sh
```

Die Swift-Konfigurationstests laufen ohne zusätzliche Test-Frameworks:

```sh
swift run MiniaturenCoreTests
```

## Installation und Start

1. Installiere TripleA als `/Applications/TripleA.app` und lade im TripleA-Menü **Download Maps** die Basiskarte **World War II v5 1942** und/oder **World War II Pacific**.
2. Entpacke das erzeugte ZIP und verschiebe **TripleA Miniaturen.app** bei Bedarf nach `~/Applications` oder `/Applications`.
3. Öffne die App und klicke **TripleA starten**. Beim Start werden die Miniaturen für vorhandene Karten eingerichtet; anschließend startet TripleA mit den Renderer-Klassen dieser Edition.
4. Wähle im TripleA-Menü das gewünschte Szenario: **World War II v5 1942 SE TR**, **World War II v5 1942 Second Edition** oder **World War II Pacific 1940 2nd Edition**.

Für eine alternative TripleA-Installation kann `TRIPLEA_HOME` auf das `.app`-Bundle zeigen. Für Finder-Starts lässt sich die Variable für die aktuelle macOS-Anmeldung setzen:

```sh
launchctl setenv TRIPLEA_HOME "$HOME/Applications/TripleA.app"
```

Rücknahme:

```sh
launchctl unsetenv TRIPLEA_HOME
```

Freigegeben sind **2026-12.16.16219** (Renderer-Basis) und **2026-12.16.16221** (auf dem Mac getestet). Andere Versionen werden mit einer verständlichen Fehlermeldung abgewiesen. Die App verändert das originale TripleA-Bundle nicht. Die 16221-Engine liegt zwei Commits vor 16219; dazwischen wurden nur KI-Kauflogik und Tests geändert.

## .tsvg-Dateien per Finder öffnen

Die App deklariert `.tsvg` als importierten Dateityp und `CFBundleDocumentTypes` als alternative Öffnen-mit-App, setzt sich aber nicht selbst als globale Standard-App ein.

Für eine einzelne Datei: Im Finder **ctrl-Klick → Öffnen mit → TripleA Miniaturen**. Um sie dauerhaft dieser App zuzuordnen, wähle die Datei und öffne **Ablage → Informationen → Öffnen mit**. **Alle ändern…** wirkt auf alle `.tsvg`-Dateien des Benutzerkontos und ist optional; notiere dann vorher die dort angezeigte bisherige App. Zur Wiederherstellung dieselbe Stelle öffnen und die frühere App erneut wählen.

Beim Öffnen eines Spielstands startet die App TripleA mit `-Dtriplea.start=pbem` und dem absoluten `-Dtriplea.game`-Pfad. Leerzeichen, Umlaute und Sonderzeichen werden als Argumentwert übergeben, nicht durch eine Shell zerlegt. Der Launcher verschickt keine E-Mail; Nachrichten werden erst nach der üblichen bewussten Aktion in TripleA versendet.

## Rücknahme und Grenzen

Beende zuerst alle TripleA- und Miniaturen-Fenster und die Apps mit ⌘Q. Vor dem ersten Installationslauf sichert der Launcher die Skin-Auswahl beider Karten in `~/Library/Application Support/TripleA Miniaturen/Skins.json`. Dieser Befehl stellt sie wieder her, sofern noch der jeweilige Miniaturen-Skin gewählt ist (Pfad bei Bedarf anpassen):

```sh
"$HOME/Applications/TripleA Miniaturen.app/Contents/MacOS/triplea-miniaturen" --restore-skins
```

Das ist keine Sicherung der Skin-Dateien. Eigene Varianten der unten genannten Ordner vor dem ersten Start separat sichern. Der gemeinsame Installer kann unvollständige Skins ergänzen oder überschreiben.

Die App selbst lässt sich durch Beenden und Löschen von **TripleA Miniaturen.app** entfernen; TripleA.app und Spielstände bleiben unangetastet. Der Java-Installer legt die beiden Miniaturen-Skins in den jeweiligen Kartenordnern an und wählt sie in den Karten-Einstellungen aus. Für eine Rückkehr zur Originaldarstellung kann in TripleA unter **View → Map Skins** der ursprüngliche Skin gewählt werden. Ein neu angelegter Skin-Ordner kann danach manuell entfernt werden:

- `~/triplea/downloadedMaps/world_war_ii_v5_1942/skins/miniaturen-1942-fraktionen`
- `~/triplea/downloadedMaps/world_war_ii_pacific/skins/pacific-1940-miniaturen-1.0`

Vorhandene Ordner mit diesen Namen nicht löschen, wenn sie vor der Installation schon existierten. TripleA-Einstellungen sind benutzerspezifisch; die Zuordnung `.tsvg` kann unabhängig davon im Finder zurückgesetzt werden.

Der lokale Build ist ad-hoc signiert. Das ist keine Developer-ID-Signierung und keine Notarisierung. Für eine öffentlich verteilte, Gatekeeper-vertrauenswürdige App sind Developer-ID-Signierung und Apple-Notarisierung nötig; dieser Build startet keinen kostenpflichtigen Apple-Dienst und entfernt keine Quarantäne-Attribute.

## Plattformstatus

- macOS 26.6.1, Apple Silicon arm64: lokaler Build und Smoke-Tests
- Intel: Launcher wird als x86_64-Komponente des Universal-Binaries gebaut; TripleA selbst muss auf dem Intel-Mac mit passender Intel-Runtime installiert sein. Auf realer Intel-Hardware noch nicht end-to-end geprüft
- Windows: Dateien und bestehende Windows-Starter werden durch die macOS-Änderungen nicht verändert
- 1942 Second Edition: lokaler Spielstart bei 200 %, HD-Zugriffe per Java Flight Recorder nachgewiesen. Pacific 1940: Skin installiert, keine Partie getestet.
- PBEM: Spielstandkopien über macOS „Öffnen mit“ (`open -a`) kalt und bei laufendem Launcher geladen, keine Empfänger eingetragen. Keine globale Standardzuordnung geändert, kein Versandtest.

![PBEM mit lokalem Testspielstand](macos/pbem.png)
