# Decisions & history

How the app came about and why it is built the way it is – summarized from the chat (December 1–6, 2026).
Before acting on a new idea, check here whether it was already rejected or deliberately decided.

## Timeline
| Date | Step |
|------|------|
| Dec 1 | Half-marathon coaching, target time discussed (1:55 instead of 1:30), race "Landshut läuft" on 2027-04-04 |
| Dec 1 | Wish: "rebuild something like Runtastic" → native iOS app (v1: GPS, pace, splits, voice, history, stats) |
| Dec 2 | Mac setup: macOS Sonoma 14.6 → macOS 27.2.1, Xcode 15.3 → 27.2; v1 on the iPhone via Xcode |
| Dec 4 | v2: training plan, exercise library with sketches, share extension, reminders |
| Dec 4 | v3: bodyweight progressions from week 5, foam roller, tibialis raises (weights/jump rope rejected) |
| Dec 4 | Moved into the git repo `codeingenieur/lauftracker` with CLAUDE.md, scripts and tools |
| Dec 6 | Repo moved to `~/development/lauftracker`, first Xcode build green, app group works with the free team |
| Dec 6 | Padel instead of tennis, app icon, Apple Watch data via HealthKit, repo switched to English |

## Product decisions (chosen by the user)
- **Native app instead of a web app:** a web app or Claude artifact cannot use GPS, or pauses it when the screen
  locks. A native iOS app with background location solves both.
- **Importing exercises via the share button** (share extension). Instagram & co. don't allow reading saved posts
  automatically, so the user shares them one by one. (The alternative "send collected links to Claude" was not
  chosen.)
- **Individual exercises from screenshots (Dec 6):** the user wanted the concrete exercises, not just a link.
  The video itself can't be analyzed (it would have to be downloaded – rights, and Instagram doesn't hand it out),
  and Instagram shares only the link, no caption. Chosen: the user shares a **screenshot** (or picks one under
  "+"), Vision OCR reads the text on the phone, Apple's on-device language model (FoundationModels, iOS 26+, needs
  Apple Intelligence) splits it into exercises, the user ticks and corrects them. Without Apple Intelligence a
  line-based keyword heuristic is used. Exercises with weights or jumps are flagged and start unticked. The small
  model's translations can drift, so the original name is kept in the details. Rejected for now: fetching YouTube
  descriptions via the YouTube Data API (needs an API key).
- **Static sketches** (start → end as stick figures) instead of an animated figure or text only. Original videos
  are only linked, never copied (rights, and technically not possible).
- **"You plan for me":** Claude created the 17-week plan; the user only adjusts racket sport day, reminders and
  target time.
- **Equipment:** bodyweight and a foam roller; **one adjustable dumbbell, 3–10 kg** (mentioned Dec 6 – earlier we assumed no weights).
- **Watch app (Dec 7):** the user wanted both a standalone run on the watch (phone stays home) and a remote for runs
  recorded on the iPhone; runs may start on either device. Watch runs are saved to Health by the watch and show up
  in the iPhone history like any watch workout; app runs overlapping a watch run are not written to Health (no
  double rings). The watch app knows the plan via the application context (next 7 days), so run-walk intervals
  are guided with taps (run = two taps, walk = long buzz) even without the phone. Other sports stay with Apple's
  Workout app.
- **Runs go to Apple Health (Dec 6):** the user starts runs in the app and wants them in Health; padel and other
  sports are started on the watch, not in the app. So the app writes only its own runs (outdoor running workout
  with route, pause events, distance and an energy estimate of 1 kcal/kg/km) and doesn't read them back. Runs
  that overlap a watch running workout are not written, to avoid doubled rings.
- **Instagram folder "Dehnenundso" (Dec 6):** the user wanted all saved reels judged. Done with Playwright in a
  private Chromium profile (the user logged in by hand; profile deleted afterwards). **Never change anything in the user's
  Instagram** (no unsaving, moving or deleting) – reels only ever become exercises in the app: caption + 8 frames per reel,
  judged against TRAINING_KNOWLEDGE. 12 exercises were imported as the user's own exercises with the reel link
  (`ExerciseLibrary.instagramPicks`, key `exerciseImportInstagramV1`). Rejected: handstand challenge, a life-habits
  carousel, two relaxation positions, a lymph routine with hops; duplicates of existing exercises skipped.
- **No jump rope, no jumping exercises.**
- **Tennis → padel (Dec 6):** now plays padel only every other Monday, starting Dec 7. The plan supports a sport
  name and a biweekly rhythm; in padel weeks the intervals move to Thursday.
- **App icon (Dec 6):** out of three drafts (orange runner · dark "21,1" with running track · blue GPS route)
  the user picked **"21,1"**.
- **Apple Watch (Dec 6):** the user wants watch data in the app (first padel session Dec 7, 2 h). Implemented via
  HealthKit (read-only, no watch app of our own): watch workouts in the history, automatic plan ticks, weekly
  load (Edwards TRIMP, acute:chronic ratio with a tendon warning), fitness = VO₂max + half-marathon prediction
  (VDOT), resting heart rate, HRV. Communicated honestly: padel yields training load but no fitness estimate;
  VO₂max comes from outdoor runs/walks. Max heart rate: highest workout heart rate, at least 186
  (Tanaka formula, age 31), adjustable in the stats tab.
- **Repo language (Dec 6):** everything in the repo is English (commits, comments, docs); chat and app UI stay
  German. Swift formatted with swift-format, Python tools follow PEP 8/257.
- **SwiftLint (Dec 6):** added at the user's request on top of swift-format, as a development tool only
  (Homebrew, `scripts/lint.sh`), not as an Xcode build phase – the app keeps zero external dependencies.
  Configured to agree with swift-format (120 columns, trailing commas); lines that are only a German UI string
  are exempt from the length limit. One-letter names were replaced by descriptive ones.

## Technical decisions
- iOS 17 minimum, SwiftUI + SwiftData, no external dependencies, Swift 5 language mode.
- GPS via `CLLocationUpdate.liveUpdates(.fitness)` + `CLBackgroundActivitySession` (background modes:
  location updates, audio for the kilometer announcements).
- Plan as a pure function (no stored plan) → changes to racket sport day or target time apply immediately.
- Sketches as pose strings generated from `tools/sketches/poses.py` (single source, preview via Python).
- Project file in the classic format (objectVersion 56) with a shared scheme so `xcodebuild` works without the
  Xcode GUI.
- Free Apple ID: the app runs for 7 days → run `scripts/install-device.sh` again.
- Health data is not persisted; HealthKit stays the source of truth and is re-read on launch.

## Setup lessons
- **Apple Watch not visible in Xcode 27 (Dec 7):** generic steps (cable, same Wi-Fi, restarts, iPhone hotspot – a
  paired watch can't even join its own iPhone's hotspot) didn't help. Device Hub → "+" → Nearby Device did. Lesson:
  research known issues first instead of trial and error. Details in CLAUDE.md (Known limitations).
- Xcode 15.3 could not install on iOS 27 and no longer launched on the new macOS; the App Store only offered the
  Xcode update after the macOS upgrade. The iOS platform download is needed on first launch.
- On the first device build macOS asks for keychain access for `codesign` → "Always Allow".
- First launch on the iPhone: Settings → General → VPN & Device Management → trust the developer.
- Device: "Tobiass iPhone (4)", iOS 27.2; Mac: MacBook Air M1, macOS 27.2.1, Xcode 27.2.
- Claude Code is built into the Claude desktop app (Code tab). Xcode also offers an MCP server
  (`xcrun mcpbridge`, enable under Xcode → Settings → Intelligence) – optional, `xcodebuild` is enough.
- A launch right after installing fails if the iPhone is locked; the install itself succeeds.

## Open points from the chat
- Test with the user: plan tab, exercises tab, sharing from Instagram/YouTube, reminders.
- After the 5 km test (Jan 31) and 10 km test (Mar 7): adjust the target time together.
- More ideas: see `docs/ROADMAP.md`.
