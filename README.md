# LaufTracker

Personal iOS app for preparing the half marathon **"Landshut läuft" (April 4, 2027)**.
The app itself speaks German; everything in this repo is English.

- **Running:** GPS recording even with the screen locked, live pace, kilometer splits with voice announcements
- **Plan:** 17-week training plan with runs, core & stability, stretching and foam rolling; configurable
  tennis/padel day and rhythm; reminders
- **Exercises:** 29 exercises with stick-figure sketches (bodyweight + foam roller only); add your own via the
  share button from Instagram/YouTube
- **Apple Watch:** workouts, heart-rate zones, weekly training load, VO₂max, resting heart rate and HRV via
  Apple Health (read-only)
- **History & stats:** map, splits, weekly kilometers, half-marathon prediction

![Exercise sketches](docs/sketches.png)

## Getting started
Requirements: Mac with a current Xcode, Apple ID signed in to Xcode, iPhone connected by cable,
Developer Mode on.

```bash
scripts/build-sim.sh        # compile check (simulator)
scripts/install-device.sh   # build, install on the iPhone and launch
```
With a free Apple ID the app runs for 7 days – then run `scripts/install-device.sh` again.
Saved runs and exercises are kept.

**Enable the share button:** in Instagram or YouTube tap Share → "More" on the far right → turn on LaufTracker.

**Connect the Apple Watch:** Statistik tab → "Mit Apple Health verbinden" → allow everything.

## Working with Claude Code
Start `claude` in the repo folder (or Claude app → Code tab → pick the folder). Project rules and context are in
[`CLAUDE.md`](CLAUDE.md), the training plan in [`docs/TRAINING_PLAN.md`](docs/TRAINING_PLAN.md),
open ideas in [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Code style
- Swift: [API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/), formatted with
  swift-format ([`.swift-format`](.swift-format)) and checked with SwiftLint ([`.swiftlint.yml`](.swiftlint.yml)).
- Python tools: PEP 8 / PEP 257.

```bash
scripts/lint.sh         # run all checks
scripts/lint.sh --fix   # auto-fix formatting, then check
```
SwiftLint is a development tool only (`brew install swiftlint`); the app itself has no external dependencies.

## Changing sketches
```bash
python3 tools/sketches/render.py splitSquat   # preview -> tools/sketches/preview.png (needs matplotlib)
python3 tools/sketches/generate_swift.py      # rewrites LaufTracker/SketchCatalog.swift
```
