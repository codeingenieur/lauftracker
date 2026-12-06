# LaufTracker – Arbeitsanweisungen für Claude Code

Native iOS-App (SwiftUI, SwiftData, iOS 17+) für die Vorbereitung auf den Halbmarathon
**„Landshut läuft“ am 4. April 2027**: GPS-Lauftracking, 17-Wochen-Trainingsplan, Übungsbibliothek
(Core, Stabi, Dehnen, Mobilität, Faszienrolle) und eine Teilen-Erweiterung, mit der Übungen aus
Instagram/YouTube übernommen werden. Nur für den eigenen Gebrauch, kein App Store.

**Sprache:** Mit dem Nutzer Deutsch sprechen. Alle UI-Texte auf Deutsch (du-Form, kurz, freundlich).

## Stand (6. Dezember 2026)
- Erster Xcode-Build (Xcode 27.2, iOS 27.2) war **auf Anhieb grün – keine Fehler, keine Warnungen**.
  App inkl. Plan, Übungen und Teilen-Erweiterung läuft auf dem iPhone.
- **App Group funktioniert mit dem kostenlosen persönlichen Team** (Team-ID `M39X6NMC36`, in der Projektdatei eingetragen).
- Noch offen: mit dem Nutzer Plan-Tab, Übungen-Tab und Teilen aus Instagram/YouTube durchtesten.

## Weitere Doku – bei Bedarf lesen
- `docs/TRAININGSWISSEN.md` – fachliche Linie aus der Beratung (Zielzeit, Laufregeln, Intervalle, Kraft ohne Gewichte).
  **Bei Trainingsfragen und neuen Übungen/Plan-Texten daran halten.**
- `docs/ENTSCHEIDUNGEN.md` – Chronik, was der Nutzer gewählt/abgelehnt hat und warum, Setup-Erkenntnisse.
- `docs/TRAININGSPLAN.md` – Aufbau des 17-Wochen-Plans. `docs/ROADMAP.md` – offene Ideen.

## Nutzer & Trainingskontext (für fachliche Entscheidungen)
- Laufeinsteiger, spielt seit Dezember 2026 **alle zwei Wochen montags Padel** (erster Termin 7.12.2026; vorher
  1× pro Woche Tennis). Sportart, Tag und Rhythmus in der App einstellbar (`RacketSport`), Standard = Padel 14-täglich Mo.
- Wunschzeit war 1:30 h – mit ihm besprochen, dass das im ersten Halbmarathon unrealistisch ist.
  Planziel **1:55 h** (Ziel-Pace 5:27 /km), Zielzeit in der App änderbar. 1:30 h ist ein Ziel für 2028.
- **Keine Gewichte, kein Zugang dazu.** Nur Eigengewicht, Sofa/Stuhl, Treppe, Wand und eine **Faszienrolle**.
  Keine Übungen mit Hanteln/Kettlebells vorschlagen.
- **Kein Springseil und keine Sprungübungen** – ausdrücklich abgelehnt.
- Fachliche Linie: Sehnen passen sich langsamer an als Muskeln → vorsichtig steigern; Krafttraining ist der
  wirksame Verletzungsschutz, Dehnen/Rollen eher fürs Wohlbefinden – ehrlich so kommunizieren.

## Projektstruktur
```
LaufTracker/                 App-Target
  LaufTrackerApp.swift       App + TabView (Plan · Laufen · Übungen · Verlauf · Statistik), Seed/Import beim Start
  RunTracker.swift           GPS (CLLocationUpdate.liveUpdates + CLBackgroundActivitySession), Pace, Splits, Ansage
  RecordView / HistoryView / StatsView   Verlauf mischt App-Läufe + Watch-Trainings; Statistik mit Fitness/Belastung
  Health.swift               HealthStore (liest nur): Watch-Trainings, Puls, Ruhepuls, HRV, VO₂max; Zonen/TRIMP, VDOT
  HealthViews.swift          Watch-Training-Zeile/Detail, Pulszonen, Statistik-Abschnitte Fitness + Wochenbelastung
  Models.swift               SwiftData: Run, Exercise, SessionDone; ExerciseCategory; Fmt (Formatierung)
  TrainingPlan.swift         Plan als reine Funktion (kein Speicher), Tennis-Logik, Übungsauswahl pro Einheit
  PlanView.swift             Plan-Tab, Einheit-Detail, Einstellungen (Tennistag, Erinnerung)
  Reminders.swift            lokale Mitteilungen, immer die nächsten 30 Tage
  ExercisesView.swift        Bibliothek, Detail, Bearbeiten mit Skizzenauswahl
  ExerciseLibrary.swift      eingebaute Übungen (versionierte Seeds) + ShareImporter
  Sketches.swift             Pose, SketchKind.suggest(for:), ExerciseSketchView (Canvas)
  SketchCatalog.swift        GENERIERT – nicht von Hand ändern
  Assets.xcassets/AppIcon    App-Icon „21,1“ – erzeugt mit tools/icon/make_icon.swift
Shared/SharedStore.swift     in App UND Erweiterung: Zwischenspeicher geteilter Übungen (App-Group-UserDefaults)
ShareExtension/              Teilen-Erweiterung (SwiftUI-Formular, LinkPresentation für den Titel)
Config/                      Info.plist (nur UIBackgroundModes), Entitlements (App Group)
scripts/                     build-sim.sh, install-device.sh
tools/sketches/              poses.py (Skizzen-Daten), render.py (Vorschau), generate_swift.py
tools/plantest/              Plan ohne iPhone durchrechnen (run.sh)
tools/icon/make_icon.swift   App-Icon zeichnen: swift tools/icon/make_icon.swift <ordner> number → icon-number.png nach AppIcon.png kopieren
tools/gen_pbxproj.py         NOTFALL: Projektdatei + Schema neu erzeugen
docs/                        TRAININGSWISSEN.md, ENTSCHEIDUNGEN.md, TRAININGSPLAN.md, ROADMAP.md, skizzen.png
```

## Bauen & Installieren
```bash
scripts/build-sim.sh          # Kompilier-Check, keine Signierung nötig – nach JEDER Codeänderung
scripts/install-device.sh     # Bauen + aufs angeschlossene iPhone + starten (Team-ID wird automatisch ermittelt)
```
- Bundle-IDs: `de.tobias.lauftracker`, Erweiterung `de.tobias.lauftracker.share`; App Group `group.de.tobias.lauftracker`.
- Signierung: automatisch, **kostenloses persönliches Team** → App läuft 7 Tage, dann `install-device.sh` erneut.
- Beim allerersten Start auf dem iPhone muss der Nutzer dem Entwickler vertrauen
  (Einstellungen → Allgemein → VPN & Geräteverwaltung).

## Regeln für Änderungen
- **SwiftData nur additiv ändern:** neue Properties immer mit Standardwert; gespeicherte Properties nie
  umbenennen/löschen/Typ ändern ohne Migrationsplan – auf dem iPhone liegen echte Läufe.
- **Neue eingebaute Übungen:** nicht in bestehende Seed-Listen schreiben, sondern neue Liste `seedsV3` mit neuem
  UserDefaults-Schlüssel `exerciseSeedV3` (sonst bekommen bestehende Installationen sie nie).
  `level: 2` + `replaces:` = schwerere Variante, ersetzt ab Woche 5 die genannte Übung im Plan.
- **Skizzen:** nur über `tools/sketches/` (poses.py ändern → render.py ansehen → generate_swift.py). Die Vorschau
  `preview.png` immer selbst ansehen, bevor generiert wird. Neue Fälle auch in `SketchKind.suggest(for:)` eintragen.
- **Projektdatei:** Xcode ist die Quelle der Wahrheit. Neue Dateien in Xcode bzw. per Projektdatei dem richtigen
  Target hinzufügen; `Shared/`-Dateien gehören in BEIDE Targets.
- **Plan (`TrainingPlan.swift`)** ist eine reine Funktion von Datum, Tennistag und Ziel-Pace. Abgehakt wird über
  `SessionDone.key == PlanSession.id` ("yyyy-MM-dd-kind"). Wer Wochen/Arten ändert, prüft, dass alte Häkchen
  nicht auf andere Einheiten rutschen. Details und Begründungen: `docs/TRAININGSPLAN.md`.
- Swift-5-Sprachmodus, Deployment Target iOS 17.0, keine externen Abhängigkeiten.
- Planlogik ohne iPhone prüfen: `tools/plantest/run.sh [Tag [Parität]]` (ohne Argumente = App-Standard) druckt alle 17 Wochen inkl. Übungsauswahl.
  Nach Änderungen an `TrainingPlan.swift` laufen lassen; bei neuen Exercise-Feldern `tools/plantest/Stubs.swift` mitziehen.

## Bekannte Grenzen
- **App Group mit kostenlosem Team:** funktioniert (getestet 6.12.2026). Kostenlose Teams dürfen nur eine
  begrenzte Zahl App-IDs pro Woche registrieren – keine weiteren Targets/Bundle-IDs ohne Not anlegen.
- Instagram liefert beim Teilen meist nur den Link, keine Beschreibung; der Titel kommt per LinkPresentation.
- Originalvideos werden nur verlinkt, nie kopiert oder eingebettet.
- iOS erlaubt max. 64 geplante Mitteilungen → Reminders plant 30 Tage und füllt beim Öffnen nach.
- **HealthKit mit kostenlosem Team:** funktioniert (6.12.2026), nur Lesen. Health-Daten werden nicht in SwiftData
  gespeichert, sondern bei jedem Öffnen neu gelesen. Padel gibt es in HealthKit nicht als Art → Watch-Training als
  Tennis/Pickleball (Schlägersport) oder „Andere“ am Padel-Tag hakt die Plan-Einheit ab.
- Standort: „Beim Verwenden“ + `CLBackgroundActivitySession` reicht für Aufzeichnung bei gesperrtem Display.
