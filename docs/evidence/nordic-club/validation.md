# Classic and Nordic Club simulator validation

## Configuration

- Xcode 27.2 (27B52), iOS 26.0 (23A343), arm64 simulators.
- The appearance checks use a dedicated iPhone SE (3rd generation). The suite explicitly selects standard Large and Accessibility XXXL Dynamic Type. The existing regression suite uses a dedicated iPhone 15.
- The appearance tests use an in-memory workout store. The standard-size screenshots show the same Strength week 1, day 1 session, with the same 50 kg target and one logged set. A long exercise name and deterministic adaptive rest offer exercise the logger's wrapping and timer layout. The appearance preference is tested across launches using the app's UserDefaults in the dedicated simulator.

## Executed checks

- The first palette and preference increment built and passed all 58 unit tests on the iPhone SE, with no failures or skips.
- The integrated app built and passed all 58 unit tests and 10 existing Classic UI tests on the iPhone 15. The UI flows covered workout onboarding, logging and history, adaptive rest, large text, cycle coaching and scheduling, and manual rowing setup.
- The standard-size appearance test passed on the iPhone SE. It verified Classic with no saved preference, immediate appearance switching, and persistence when relaunching with either choice. The same active workout retained one saved set, its prescription of 3 sets of 3–5 reps at 50 kg, and a continuously decreasing rest timer across the switch.
- The final iPhone SE Accessibility XXXL run had two failed cases and no passes. Both failed the `isHittable` query for the long exercise title after ending rest. Earlier captures from the same logger layout visibly show the full title in both appearances. The Classic case stopped after ending rest and before exercising the keyboard. The Nordic case successfully toggled effort, typed on the software decimal keyboard during rest, saved and undid a set, ended rest, reopened the logger, and verified that rest stayed ended before reaching the failed assertion. Both themes passed the stacked-control, suggestion consumption, and 48-point Save checks before the failure.
- The first appearance run failed because the Settings picker had no accessible selection value. The app now exposes the current choice, which the standard test verified. Early largest-text attempts failed when querying text inside a native Stepper, tapping a partially visible Classic effort switch, or trying to return the title to the top with swipe gestures. The existing Classic large-text save and undo case passed on the iPhone 15.

XCUITest checked accessibility labels for the timer, rest actions, weight field in Nordic Club, and logging actions. A manual VoiceOver session and physical-device testing were outside this run.

## Standard-size screenshots

| Screen | Classic | Nordic Club |
| --- | --- | --- |
| Today | [Classic](classic-today.png) | [Nordic Club](nordic-today.png) |
| Set logger | [Classic](classic-logger.png) | [Nordic Club](nordic-logger.png) |
| Finished workout | [Classic](classic-summary.png) | [Nordic Club](nordic-summary.png) |

Both logger captures show the full exercise name and rest offer, with Save visible at the bottom. The Nordic timer uses more vertical space. On the iPhone SE, scroll to see the full weight field. The [Program](nordic-program.png) and [Progress](nordic-progress.png) renders show the inherited coral tint.

For the opaque Nordic palette, the sRGB contrast calculation gives 12.87:1 for chalk text on slate, 8.10:1 for muted text on slate, 5.98:1 for coral on slate, and 7.57:1 for dark lettering on the coral action button. The photograph occupies its own area above the text.

## Largest-text screenshots

| Logger position | Classic | Nordic Club |
| --- | --- | --- |
| Rest controls | [Classic](classic-logger-largest-text-rest.png) | [Nordic Club](nordic-logger-largest-text-rest.png) |
| Full exercise title after ending rest | [Classic](classic-logger-largest-text-exercise.png) | [Nordic Club](nordic-logger-largest-text-exercise.png) |
| Weight entry with software keyboard | No iPhone SE capture | [Nordic Club](nordic-logger-largest-text-keyboard.png) |

The exercise title captures are from the initial run. The rest and keyboard captures are from the final run. All are actual iPhone SE simulator renders. The keyboard screenshot shows a temporary test input that was undone.

## Reproduce

Use isolated simulators with iOS 26 or later. Substitute their UUIDs and use a fresh result directory when rerunning these commands.

```sh
qa_dir=/tmp/ultimatecoach-nordic-qa
se='platform=iOS Simulator,id=5F5BF904-B5BD-4C81-B1CF-A56DE8B67255'
iphone_15='platform=iOS Simulator,id=88486D79-DB87-49D0-933D-B11D1339CC9D'

run_tests() {
  xcodebuild -project UltimateCoach.xcodeproj -scheme UltimateCoach -parallel-testing-enabled NO "$@" test
}

# First increment
run_tests -destination "$se" -derivedDataPath "$qa_dir/DerivedData" \
  -resultBundlePath "$qa_dir/increment-1.xcresult" -only-testing:UltimateCoachTests

# Integrated regression suite
run_tests -destination "$iphone_15" -derivedDataPath "$qa_dir/RegressionDerivedData" \
  -resultBundlePath "$qa_dir/regression-1.xcresult" -skip-testing:UltimateCoachUITests/AppearanceUITests

# Appearance suite with passing standard-size case
run_tests -destination "$se" -derivedDataPath "$qa_dir/DerivedData" \
  -resultBundlePath "$qa_dir/appearance-2.xcresult" -only-testing:UltimateCoachUITests/AppearanceUITests

# Final largest-text rerun
run_tests -destination "$se" -derivedDataPath "$qa_dir/DerivedData" \
  -resultBundlePath "$qa_dir/appearance-4.xcresult" \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testClassicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testNordicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable

xcrun xcresulttool export attachments --path "$qa_dir/appearance-4.xcresult" \
  --output-path "$qa_dir/appearance-attachments"
```

The raw result bundles and command logs are under `/tmp/ultimatecoach-nordic-qa/`. The `appearance-4.log` failures are at log lines 228 (Classic) and 464 (Nordic Club).
