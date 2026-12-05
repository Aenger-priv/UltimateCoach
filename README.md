# UltimateCoach

An offline iPhone and iPad app for following a strength or hypertrophy track, logging workouts, and reviewing progress.

## Run locally

Use Xcode 27.2 and an installed iOS Simulator. The app uses Swift 6 language mode and targets iOS/iPadOS 26 or later. It uses Apple frameworks and has no third-party packages.

From this repository directory:

```sh
open UltimateCoach.xcodeproj
xcodebuild -project UltimateCoach.xcodeproj -scheme UltimateCoach \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.0' test
```

Use `xcrun simctl list devices available` to choose another installed simulator. The shared scheme runs unit and UI tests with coverage. `.xcode-version` records the verified toolchain.

## Use the app

- **Today** opens the scheduled workout, resumes the active one, and links to missed workouts to reschedule or skip. Starting a future session asks you to confirm an early start; scheduled and performed dates remain distinct.
- **Program** shows 12 training weeks and a lighter Week 13. Rescheduling moves only the selected workout. Use **End program early** at the bottom of the tab to archive the current cycle and choose a fresh start.
- **Workout** puts **Log next set** within reach. Adjust the actual weight and reps, then check the values displayed with Save. Progression details can be expanded separately. You can undo the latest set or move to the next exercise from the logger. Add 30 seconds or end rest from the timer bar. Use an exercise’s menu to swap it before logging. The finish flow identifies remaining lifting and conditioning; the recap separates actual saved sets from the next planned targets, including unchanged targets.
- **Progress** puts the latest saved session near the top. Choose a focus lift for comparisons of finished sessions within the same cycle, workout slot, and prescription, with a matching load or rep count. Comparison evidence includes actual sets, dates, recorded effort, and incomplete-workout context. Raw weight/estimated-max charts remain available under **Raw logged trends**. Current-schedule visit and set totals describe the current plan rather than historical punctuality; a partial finished workout counts as a visit. Earlier sessions remain in workout history. General training guidance is labeled separately from calculated observations.
- **Conditioning → Set up RowErg** prepares the rowing target for a Concept2 PM5 over Bluetooth. Choose a duration for timed ranges or follow the manual setup in ErgData. Log the result before finishing, or correct a finished visit later; historical corrections retain the original workout date. See the [RowErg setup guide](docs/CONCEPT2.md).
- **Settings** sets weight units and increments, previews schedule moves, and exports or restores backups. The optional coach whistle under **Rest timer** uses iPhone notifications, including when the screen is locked. Enable **Adaptive rest suggestions** there to try an occasional extra-rest cue after hard sets. [How the timer learns](docs/ADAPTIVE_REST.md). Preferences are stored separately from workout backups.

Under **Settings → Appearance**, choose **Classic** (the default) or **Nordic Club**. You can switch during a workout and keep its progress. The app remembers your choice on this device.

See the [workout-flow validation and simulator screenshots](docs/evidence/workout-flow/validation.md) and [implementation review](docs/evidence/workout-flow/review.md) for the current UX changes.

The rest whistle is a shortened, quieter edit of [Referee whistle blow, gymnasium.wav by SpliceSound](https://freesound.org/people/SpliceSound/sounds/218318/), released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

Choose Hypertrophy or Strength before starting and review the first week's dates and starting loads. After the deload, the opposite track is a rotation default; it is not a personalized recommendation based on your results. You can repeat either track. See the [programming and research notes](docs/TRAINING_TRACKS.md) and [original revival audit](docs/REVIVAL_PLAN.md).

## Layout

- `UltimateCoach/Features/` contains the SwiftUI screens and shared visual styles.
- `UltimateCoach/Engine/` contains progression, units, phase, and conditioning helpers.
- `UltimateCoach/Models/` and `UltimateCoach/Persistence/` contain the SwiftData models, workout writes, seed, and backup code.
- `UltimateCoachTests/` and `UltimateCoachUITests/` cover engine behavior, data round trips, and user flows. The UI tests use an in-memory store through the `--ui-testing` launch argument.

## Development delivery

Requested changes use short-lived feature branches. The agent runs the relevant build and tests, obtains independent review, commits and pushes, then creates and squash-merges the PR without requiring routine owner interaction. Any configured remote checks must also pass. Local `main` is updated after the merge. This keeps a change and validation record while making delivery hands-off for the owner; GitHub auto-merge does not need to be enabled.
