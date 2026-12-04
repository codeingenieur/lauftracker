# LaufTracker

Eigene iOS-App für die Vorbereitung auf den Halbmarathon **„Landshut läuft“ (4. April 2027)**.

- **Laufen:** GPS-Aufzeichnung auch bei gesperrtem Display, Live-Pace, Kilometer-Splits mit Sprachansage
- **Plan:** 17-Wochen-Trainingsplan mit Läufen, Core & Stabi, Dehnen und Faszienrolle, Tennistag einstellbar, Erinnerungen
- **Übungen:** 29 Übungen mit Strichfiguren-Skizze (nur Eigengewicht + Faszienrolle), eigene Übungen per Teilen-Button aus Instagram/YouTube
- **Verlauf & Statistik:** Karte, Splits, Wochenkilometer, Halbmarathon-Hochrechnung

![Übungsskizzen](docs/skizzen.png)

## Loslegen
Voraussetzungen: Mac mit aktuellem Xcode, Apple-ID in Xcode angemeldet, iPhone per Kabel, Entwicklermodus an.

```bash
scripts/build-sim.sh        # Kompilier-Check (Simulator)
scripts/install-device.sh   # Bauen, aufs iPhone installieren und starten
```
Mit kostenloser Apple-ID läuft die App 7 Tage – danach `scripts/install-device.sh` erneut ausführen.
Deine gespeicherten Läufe und Übungen bleiben dabei erhalten.

**Teilen-Button aktivieren:** In Instagram oder YouTube auf Teilen → ganz rechts „Mehr“ → LaufTracker einschalten.

## Mit Claude Code arbeiten
Im Repo-Ordner `claude` starten (oder Claude-App → Code-Tab → Ordner wählen). Alle Projektregeln und der
Kontext stehen in [`CLAUDE.md`](CLAUDE.md), der Trainingsplan in [`docs/TRAININGSPLAN.md`](docs/TRAININGSPLAN.md),
offene Ideen in [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Skizzen ändern
```bash
python3 tools/sketches/render.py splitSquat   # Vorschau → tools/sketches/preview.png (braucht matplotlib)
python3 tools/sketches/generate_swift.py      # schreibt LaufTracker/SketchCatalog.swift
```
