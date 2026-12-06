# Entscheidungen & Verlauf

Wie die App entstanden ist und warum sie so gebaut ist – zusammengefasst aus dem Chat (1.–6. Dezember 2026).
Bei neuen Ideen zuerst hier schauen, ob etwas schon verworfen oder bewusst so entschieden wurde.

## Chronik
| Datum | Schritt |
|-------|---------|
| 1.12. | Halbmarathon-Beratung, Zielzeit besprochen (1:55 statt 1:30), Ziel „Landshut läuft“ 4.4.2027 |
| 1.12. | Wunsch: „eine Art Runtastic nachbauen“ → native iOS-App (v1: GPS, Pace, Splits, Ansage, Verlauf, Statistik) |
| 2.12. | Mac-Setup: macOS Sonoma 14.6 → macOS 27.2.1, Xcode 15.3 → 27.2; v1 per Xcode aufs iPhone |
| 4.12. | v2: Trainingsplan, Übungsbibliothek mit Skizzen, Teilen-Erweiterung, Erinnerungen |
| 4.12. | v3: Eigengewicht-Stufen ab Woche 5, Faszienrolle, Schienbeinheben (Gewichte/Springseil abgelehnt) |
| 4.12. | Umzug in Git-Repo `codeingenieur/lauftracker` mit CLAUDE.md, Skripten, Werkzeugen |
| 6.12. | Repo nach `~/development/lauftracker`, erster Xcode-Build grün, App Group mit kostenlosem Team ok |

## Produktentscheidungen (vom Nutzer gewählt)
- **Native App statt Web-App:** Eine Web-App/Claude-Artifact kann kein GPS nutzen bzw. pausiert GPS bei gesperrtem
  Display. Native iOS-App mit Hintergrund-Standort löst beides.
- **Import von Übungen über den Teilen-Button** (Share Extension). Instagram & Co. erlauben kein automatisches
  Auslesen gespeicherter Beiträge – deshalb teilt der Nutzer einzeln. (Alternative „Links gesammelt an Claude
  schicken“ wurde nicht gewählt.)
- **Statische Skizzen** (Start → Ende als Strichfigur) statt animierter Figur oder nur Text. Originalvideos werden
  nur verlinkt, nie kopiert (Rechte + technisch nicht möglich).
- **„Du planst für mich“:** Claude hat den 17-Wochen-Plan erstellt; Nutzer passt nur Tennistag, Erinnerung und
  Zielzeit an.
- **Ausstattung:** keine Gewichte (kein Zugang), nur Eigengewicht und Faszienrolle.
- **Kein Springseil, keine Sprungübungen.**
- **Tennis → Padel (6.12.):** spielt aktuell nur noch alle zwei Wochen montags Padel, ab 7.12. Plan unterstützt
  dafür Sportart + 14-täglichen Rhythmus; Intervalle wandern in Padel-Wochen auf Donnerstag.

## Technische Entscheidungen
- iOS 17 als Minimum, SwiftUI + SwiftData, keine externen Abhängigkeiten, Swift-5-Sprachmodus.
- GPS über `CLLocationUpdate.liveUpdates(.fitness)` + `CLBackgroundActivitySession` (Hintergrund-Modi:
  Location updates, Audio für die Kilometer-Ansage).
- Plan als reine Funktion (kein gespeicherter Plan) → Tennistag/Zielzeit-Änderungen wirken sofort.
- Skizzen als Posen-Strings, erzeugt aus `tools/sketches/poses.py` (eine Quelle, Vorschau per Python).
- Projektdatei im klassischen Format (objectVersion 56) und geteiltes Schema, damit `xcodebuild` ohne Xcode-GUI läuft.
- Kostenlose Apple-ID: App läuft 7 Tage → `scripts/install-device.sh` erneut.

- 6.12.2026 App-Icon: aus drei Entwürfen (Läufer orange · „21,1“ dunkel mit Laufbahn · GPS-Route blau) hat der
  Nutzer **„21,1“** gewählt.

- 6.12.2026 Apple Watch: Nutzer will Watch-Daten (erstes Padel 7.12., 2 h) in der App. Umgesetzt über HealthKit
  (nur Lesen, keine eigene Watch-App): Watch-Trainings im Verlauf, Plan-Häkchen automatisch, Wochenbelastung
  (Edwards-TRIMP, akut/chronisch-Verhältnis mit Sehnen-Hinweis), Fitness = VO₂max + HM-Prognose (VDOT), Ruhepuls, HRV.
  Ehrlich kommuniziert: Padel liefert Belastung, aber keine Fitness-Schätzung; VO₂max kommt von Läufen/Gehen draußen.
  Maximalpuls: höchster Trainingspuls, mindestens 186 (Tanaka, 31 J.), in der Statistik änderbar.

## Erkenntnisse aus dem Setup
- Xcode 15.3 konnte nicht auf iOS 27 installieren und startete unter neuem macOS nicht mehr; der App Store zeigte
  das Xcode-Update erst nach dem macOS-Upgrade. Plattform-Download (iOS) beim ersten Start nötig.
- Beim ersten Gerätebuild fragt macOS nach dem Schlüsselbund-Zugriff für `codesign` → „Immer erlauben“.
- Erster Start auf dem iPhone: Einstellungen → Allgemein → VPN & Geräteverwaltung → Entwickler vertrauen.
- Gerät: „Tobiass iPhone (4)“, iOS 27.2; Mac: MacBook Air M1, macOS 27.2.1, Xcode 27.2.
- Claude Code ist in der Claude-Desktop-App eingebaut (Code-Tab). Xcode bietet zusätzlich einen MCP-Server
  (`xcrun mcpbridge`, Freigabe unter Xcode → Settings → Intelligence) – optional, `xcodebuild` reicht.

## Offene Punkte aus dem Chat
- Mit dem Nutzer testen: Plan-Tab, Übungen-Tab, Teilen aus Instagram/YouTube, Erinnerungen.
- Nach dem 5-km-Test (31.1.) und 10-km-Test (7.3.): Zielzeit gemeinsam anpassen.
- Weitere Ideen siehe `docs/ROADMAP.md`.
