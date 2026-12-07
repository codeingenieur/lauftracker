# LaufTracker – instructions for Claude Code

Native iOS app (SwiftUI, SwiftData, iOS 17+) for preparing the half marathon
**"Landshut läuft" on April 4, 2027**: GPS run tracking, a 17-week training plan, an exercise library
(core, stability, stretching, mobility, foam roller), Apple Watch data via HealthKit, and a share extension
that imports exercises from Instagram/YouTube – including individual exercises read from screenshots
(OCR + Apple's on-device language model). Personal use only, not on the App Store.

## Language & style
- **Talk to the user in German.** All in-app UI text is German (informal "du", short, friendly).
- **Everything in the repo is English:** commit messages, code comments, doc comments, docs, script output.
  Write for humans: explain *why*, not what the next line does.
- Swift: [API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/) – descriptive names
  (no one-letter variables except `i`, `x`, `y`, `dx`, `dt` …), `///` doc comments on types and non-obvious
  members, `// MARK:` sections, no force unwraps/tries in app code.
  Formatting: swift-format (`.swift-format`); extra rules: SwiftLint (`.swiftlint.yml`, dev tool only, not part of
  the Xcode build).
- Python (`tools/`): PEP 8 and PEP 257 (docstrings), checked with `pycodestyle` and `pydocstyle`.
- **`scripts/lint.sh` must pass after every change** (`scripts/lint.sh --fix` auto-fixes formatting first).
- Never rename stored SwiftData properties, enum raw values, UserDefaults keys or plan session ids just to
  translate them – there is real data on the phone.

## Status (December 6, 2026)
- Builds without errors or warnings (Xcode 27.2, iOS 27.2); app runs on the user's iPhone.
- **App group and HealthKit both work with the free personal team** (team ID `M39X6NMC36`, set in the project).
- Still open: test the plan tab, exercises tab and sharing from Instagram/YouTube with the user; check the
  watch data after the first padel session (December 7).

## Further docs – read when relevant
- `docs/TRAINING_KNOWLEDGE.md` – the coaching line agreed with the user (target time, running rules, intervals,
  strength without weights). **Follow it for training questions and new exercises or plan texts.**
- `docs/DECISIONS.md` – what the user chose or rejected and why, plus setup lessons.
- `docs/TRAINING_PLAN.md` – structure of the 17-week plan. `docs/ROADMAP.md` – open ideas.

## User & training context (for domain decisions)
- Running beginner; since December 2026 plays **padel every other Monday** (first session 2026-12-07; before that
  tennis once a week). Sport, weekday and rhythm are configurable in the app (`RacketSport`); default is
  biweekly padel on Mondays.
- Wished for 1:30 h – discussed that this is unrealistic for a first half marathon. Plan target **1:55 h**
  (race pace 5:27 /km), changeable in the app. 1:30 h is a goal for 2028.
- **Equipment: one adjustable dumbbell, 3–10 kg** (since Dec 6, 2026), plus bodyweight, sofa/chair/bed, stairs,
  wall and a **foam roller**. No kettlebells, barbells, machines or bands – don't suggest those.
- **No jump rope and no jumping exercises** – explicitly rejected.
- Coaching line: tendons adapt more slowly than muscles → progress carefully; strength training is the effective
  injury prevention, stretching/rolling is mostly for well-being – communicate that honestly.

## Project structure
```
LaufTracker/                 App target
  LaufTrackerApp.swift       App + TabView (Plan · Laufen · Übungen · Verlauf · Statistik), seeding/import on launch
  RunTracker.swift           GPS (CLLocationUpdate.liveUpdates + CLBackgroundActivitySession), pace, splits, voice
  RecordView / HistoryView / StatsView   History mixes app runs + watch workouts; stats include fitness/load
  Health.swift               HealthStore: reads watch workouts, heart rate, resting HR, HRV, VO₂max;
                             zones/TRIMP, VDOT prediction
  HealthViews.swift          Watch workout row/detail, heart-rate zones, stats sections for fitness + weekly load
  HealthWriter.swift         Writes app runs to Apple Health (workout, route, pauses, energy), skips watch duplicates
  PhoneWatchBridge.swift     WatchConnectivity, iPhone side: sends plan days, live run status; runs remote commands
  Models.swift               SwiftData: Run, Exercise, SessionDone; ExerciseCategory; Fmt (formatting)
  TrainingPlan.swift         Plan as a pure function (nothing stored), racket-sport logic, exercise picks per session
  PlanView.swift             Plan tab: one row per day (main task + add-ons like stretching), session detail
  PlanSettingsView.swift     Plan settings (racket sport day and rhythm, reminders)
  Reminders.swift            Local notifications, always the next 30 days
  ExercisesView.swift        Library, detail, editing with sketch picker
  ExerciseLibrary.swift      Built-in exercises (versioned seeds) + ShareImporter
  ExerciseImport.swift       ImportSource, ExerciseExtractor: text → exercises (FoundationModels, keyword fallback)
  ImportReviewView.swift     Review sheet: tick/correct found exercises, flags weights and jumps
  Sketches.swift             Pose, SketchKind.suggest(for:), ExerciseSketchView (Canvas)
  SketchCatalog.swift        GENERATED – do not edit by hand
  Assets.xcassets/AppIcon    App icon "21,1", drawn by tools/icon/make_icon.swift
Shared/SharedStore.swift     In the app AND the extension: buffer for shared exercises (app group UserDefaults)
Shared/TextRecognizer.swift  In the app AND the extension: Vision OCR for screenshots
ShareExtension/              Share extension (SwiftUI form, LinkPresentation for the title)
Shared/WatchLink.swift       In the app AND the watch app: message keys, plan day, run-walk intervals, remote commands
LaufTrackerWatch/            Watch app (watchOS 10+), embedded in the iPhone app: today's session, runs recorded on the
                             watch (HKWorkoutSession + route, km taps, run-walk interval guidance), remote for iPhone runs
Config/                      Info.plist (UIBackgroundModes only), entitlements (app group, HealthKit)
scripts/                     build-sim.sh, install-device.sh, lint.sh
tools/sketches/              poses.py (sketch data), render.py (preview), generate_swift.py
tools/plantest/              Run the plan without an iPhone (run.sh)
tools/icon/make_icon.swift   Draw the app icon: swift tools/icon/make_icon.swift <dir> number,
                             then copy icon-number.png to AppIcon.png
tools/gen_pbxproj.py         EMERGENCY: regenerate the project file + scheme
docs/                        TRAINING_KNOWLEDGE.md, DECISIONS.md, TRAINING_PLAN.md, ROADMAP.md, sketches.png
```

## Build & install
```bash
scripts/build-sim.sh          # compile check, no signing needed – after EVERY code change
scripts/lint.sh               # swift-format + SwiftLint + PEP 8/257 – after EVERY code change
scripts/install-device.sh     # build + install on the connected iPhone + launch (team ID detected automatically)
```
- Bundle IDs: `de.tobias.lauftracker`, extension `de.tobias.lauftracker.share`, watch app
  `de.tobias.lauftracker.watchkitapp`; app group `group.de.tobias.lauftracker`.
- Signing: automatic, **free personal team** → the app runs for 7 days, then run `install-device.sh` again.
- On the very first launch the user has to trust the developer
  (Settings → General → VPN & Device Management).

## Rules for changes
- **SwiftData changes are additive only:** new properties always get a default value; never rename, delete or
  retype stored properties without a migration plan – the phone holds real runs.
- **New built-in exercises:** don't add them to existing seed lists; create a new list `seedsV3` with a new
  UserDefaults key `exerciseSeedV3` (otherwise existing installs never get them).
  `level: 2` + `replaces:` = harder variant that replaces the named exercise in the plan from week 5.
- **Sketches:** only via `tools/sketches/` (edit poses.py → look at render.py output → generate_swift.py).
  Always look at `preview.png` yourself before generating. Add new cases to `SketchKind.suggest(for:)` too.
- **Project file:** Xcode is the source of truth. Add new files to the right target in Xcode or the project file;
  files in `Shared/` belong to BOTH targets. Keep `tools/gen_pbxproj.py` in sync with new resources/settings.
- **Plan (`TrainingPlan.swift`)** is a pure function of date, racket sport and race pace. Sessions are ticked off
  via `SessionDone.key == PlanSession.id` ("yyyy-MM-dd-kind"). When changing weeks or kinds, make sure old
  ticks don't slide onto other sessions. Details and reasoning: `docs/TRAINING_PLAN.md`.
- Swift 5 language mode, deployment target iOS 17.0, no external dependencies.
- Check plan logic without an iPhone: `tools/plantest/run.sh [weekday [parity]]` (no arguments = app defaults)
  prints all 17 weeks including the exercise picks. Run it after changing `TrainingPlan.swift`; keep
  `tools/plantest/Stubs.swift` in sync when `Exercise` gets new fields.

## Known limitations
- **Watch app with the free team:** the watch must be known to Xcode, otherwise its profile only lists the iPhone and
  the watch refuses the app. With Xcode 27 the watch did not show up by itself (cable, Wi-Fi, restarts didn't help);
  what worked (2026-12-07): Device Hub → "+" → Nearby Device, then Developer Mode appears on the watch. The first
  connection ("Connecting to Apple Watch…") takes a few minutes. Then build the `LaufTrackerWatch` scheme once for
  the watch with `-allowProvisioningDeviceRegistration` so the profile includes it, run `install-device.sh`, and
  install on the watch with `xcrun devicectl device install app --device <watch> build/…/Watch/LaufTrackerWatch.app`
  (the first try may fail with IXRemoteErrorDomain 6, a retry worked).
  Starting an iPhone run from the watch needs the iPhone app in the foreground (iOS only starts background GPS there).
- **App group with the free team:** works (tested 2026-12-06). Free teams may only register a limited number of
  app IDs per week – don't add targets/bundle IDs without a good reason.
- **HealthKit with the free team:** works (2026-12-06). Reads watch data; writes only runs recorded in the app
  (`HealthWriter.swift`, with route) – other sports are started on the watch. Health data is not stored in SwiftData but
  re-read on every launch. HealthKit has no padel type → a watch workout recorded as tennis/pickleball (racket
  sport) or "Other" on the padel day ticks off the plan session.
- When sharing, Instagram usually provides only the link, no description; the title comes via LinkPresentation.
  For the actual exercises the user shares a screenshot; OCR runs in the extension, only text goes to the app.
- Exercise extraction uses FoundationModels (iOS 26+, Apple Intelligence on) behind `#available`; otherwise the
  keyword heuristic. Test it on the Mac without an iPhone by compiling `ExerciseImport.swift` + `SharedStore.swift`
  with a small `ExerciseCategory` stub (macOS has the same on-device model).
- Original videos are only linked, never copied or embedded.
- iOS allows at most 64 scheduled notifications → Reminders schedules 30 days and tops up on launch.
- Location: "While Using" + `CLBackgroundActivitySession` is enough to record with the screen locked.
