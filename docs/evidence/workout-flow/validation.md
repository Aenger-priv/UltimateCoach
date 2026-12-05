# Workout coaching flow validation

## Simulator setup

- iOS Simulator 26.0 (23A343) with Xcode 27.2 (27B52).
- Dedicated iPhone SE (3rd generation) for small-screen flow and Dynamic Type checks. Dedicated iPhone 15 for the regression suite.
- UI fixtures use an in-memory workout store. The planned flow starts from Strength week 1, day 1, where the first lift prescribes 3 sets of 3–5 reps at 50 kg. The test edits the target to 55 kg and saves a set at 52 kg for 4 reps to distinguish the prescription from the actual result.
- The populated Progress fixture logs two sessions at 45 kg with 8 then 9 Barbell Row reps, alongside a separate Bench Press comparison. Raw results and logs are under `/tmp/ultimatecoach-flow-qa/`.

## Final outcomes

**85 of 85 distinct cases passed** across the regression runs and targeted replays, counting each case once by its XCTest identifier.

| Coverage | Passed | Results |
| --- | ---: | --- |
| Unit tests | 66/66 | `full-4.xcresult` |
| Existing UI regressions, iPhone 15 | 10/10 | Nine passed in `full-4.xcresult`. The remaining onboarding, logging, raw trend and history case passed against the final disclosure in `regression-5.xcresult`. |
| Focused UI tests, iPhone SE | 9/9 | Four passed in `se-3.xcresult`, one in `se-5.xcresult`, two in `se-6.xcresult`, and both largest-text logger tests in `merge-gate-1.xcresult`. |

The focused standard-size tests passed appearance persistence, early start without changing the scheduled date, actual values before saving, pounds readback, logging the last pending conditioning, both appearances' paths from planned workout to history, and populated progress comparisons with relaunch persistence. Classic added conditioning after an early finish. Nordic Club recorded it from the finish prompt and verified the saved set and next scheduled target in the same workout. Both Accessibility XXXL logger tests passed end to end on the final replay. A manual VoiceOver walkthrough, physical-device testing, and a physical PM5 transfer were outside these simulator checks.

The Nordic Accessibility XXXL test previously stopped at **End rest** in `se-6.xcresult`. The [recorded frame before that tap](nordic-largest-text-end-rest-diagnostic.png) shows most of the control behind the translucent navigation bar even though XCUITest called it hittable. After the user asked to complete the merge, the test replay scrolled the button into the unobscured viewport and verified its tap point. The tap cleared rest, and the test confirmed that rest remained cleared after closing and reopening the logger. The two-case `merge-gate-1.xcresult` recorded no failures and `TEST SUCCEEDED`. Classic took 42.394 seconds and Nordic Club took 63.039 seconds.

## Diagnostic runs

Both initial destinations stopped at the compiler before running tests. The first fix added the SwiftData import and explicit model identity in the missed-workout list. The next build caught a stale argument label in the newly added readback unit tests, which now use the renamed display-weight parameter.

The first runtime run on iPhone 15 (`full-3.xcresult`) passed all 66 unit tests. Across the unit and UI bundles it recorded 76 of 85 cases passing, with 9 failed cases. The first focused iPhone SE run (`se-3.xcresult`) passed 4 of 9 cases. The initial five-case iPhone SE replay (`se-4.xcresult`) improved control reachability and captured the selected lift evidence, but all five cases stopped at later assertions. The replay used these findings to scope the logger title to the sheet, reach the native effort switch and weight entry with shorter drags, and resolve the visible reps control separately from its accessibility subelements.

`full-4.xcresult` passed 66 unit tests and 9 existing UI tests. Its remaining UI case stopped when the original raw-trends disclosure appeared to be tappable but did not expose the trend controls after the tap. `se-5.xcresult` passed the Classic planned-workout path and the Classic logger at Accessibility XXXL. The three remaining iPhone SE cases stopped at the Nordic effort scroll, duplicate nodes for the system confirmation action, and the same raw-trends disclosure. The final replay uses a slow drag targeted at the native switch track, an explicitly scoped confirmation action, and a full-row disclosure with an accessibility value for its expanded state.

## Engine coverage

Xcode's `xccov` report for `full-4.xcresult` counted 756 covered lines of 782 executable lines across 13 files under the app's `Engine` directory (96.68%). This weights by executable line count. The subsequent Progress disclosure change does not change any Engine source.

## Standard text screenshots

| Workout stage | Classic | Nordic Club |
| --- | --- | --- |
| Planned workout on Today | [Classic](classic-planned-today.png) | [Nordic Club](nordic-planned-today.png) |
| Review starting loads | [Classic](classic-starting-load-review.png) | [Nordic Club](nordic-starting-load-review.png) |
| Prefilled weight and reps | [Classic](classic-logger-prefilled.png) | [Nordic Club](nordic-logger-prefilled.png) |
| Edited actual values and software keyboard | [Classic](classic-logger-actual-keyboard.png) | [Nordic Club](nordic-logger-actual-keyboard.png) |
| Rest and Undo after saving | [Classic](classic-logger-after-save.png) | [Nordic Club](nordic-logger-after-save.png) |
| Partially finished workout | [Classic](classic-partial-summary.png) | [Nordic Club](nordic-partial-summary.png) |
| Same finished workout in Progress | [Classic](classic-finished-result-in-progress.png) | [Nordic Club](nordic-finished-result-in-progress.png) |

The [early-start screen](early-start-scheduled-and-actual.png) shows both dates. The [full Nordic summary](nordic-full-summary.png) follows logging the last pending conditioning. The [next-workout targets](nordic-next-workout-targets.png) show the unchanged 50 kg prescription after the partial session, separate from the 52 kg actual set. [Classic matched lift](classic-progress-populated-comparison.png), [Nordic latest workout](nordic-progress-recent-result.png), [Nordic selected lift](nordic-progress-selected-focus.png), [Nordic set evidence](nordic-progress-comparison-evidence.png), and the [Nordic raw chart](nordic-progress-populated-raw-chart.png) use populated fixtures.

## Accessibility XXXL screenshots

| Logger position | Classic | Nordic Club |
| --- | --- | --- |
| Stacked rest controls | [Classic](classic-logger-largest-text-rest.png) | [Nordic Club](nordic-logger-largest-text-rest.png) |
| Fully wrapped exercise title | [Classic](classic-logger-largest-text-exercise.png) | [Nordic Club](nordic-logger-largest-text-exercise.png) |
| Weight, Save values and software keyboard | [Classic](classic-logger-largest-text-keyboard.png) | [Nordic Club](nordic-logger-largest-text-keyboard.png) |

All six screenshots in the table are attachments from `merge-gate-1.xcresult`. The same run captured Nordic Club [before tapping End rest](nordic-logger-largest-text-before-end-rest.png) and [after the rest control disappeared](nordic-logger-largest-text-after-end-rest.png). The wrapped-title image was captured after reopening the logger. The largest-text keyboard case appends a digit to the synthetic weight, saves it, and undoes the set.

## Replay commands

Use dedicated test simulators and fresh result bundle paths when rerunning.

```sh
qa=/tmp/ultimatecoach-flow-qa
se='platform=iOS Simulator,id=5F5BF904-B5BD-4C81-B1CF-A56DE8B67255'
iphone15='platform=iOS Simulator,id=88486D79-DB87-49D0-933D-B11D1339CC9D'
run_tests() {
  xcodebuild -project UltimateCoach.xcodeproj -scheme UltimateCoach -parallel-testing-enabled NO "$@" test
}

run_tests -destination "$iphone15" -derivedDataPath "$qa/iPhone15" -resultBundlePath "$qa/full-4.xcresult" \
  -skip-testing:UltimateCoachUITests/AppearanceUITests -skip-testing:UltimateCoachUITests/WorkoutFlowUITests
run_tests -destination "$se" -derivedDataPath "$qa/SE" -resultBundlePath "$qa/se-3.xcresult" \
  -only-testing:UltimateCoachUITests/AppearanceUITests -only-testing:UltimateCoachUITests/WorkoutFlowUITests
run_tests -destination "$se" -derivedDataPath "$qa/SE" -resultBundlePath "$qa/se-5.xcresult" \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testClassicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testNordicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable \
  -only-testing:UltimateCoachUITests/WorkoutFlowUITests/testClassicPlannedWorkoutShowsActualValuesAndCanCorrectConditioningAfterFinish \
  -only-testing:UltimateCoachUITests/WorkoutFlowUITests/testNordicPlannedWorkoutShowsActualValuesAndOpensTheFinishedResultInProgress \
  -only-testing:UltimateCoachUITests/WorkoutFlowUITests/testFocusComparisonUsesActualMatchedSetsAndPersistsAcrossLaunches
run_tests -destination "$se" -derivedDataPath "$qa/SE" -resultBundlePath "$qa/se-6.xcresult" \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testNordicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable \
  -only-testing:UltimateCoachUITests/WorkoutFlowUITests/testNordicPlannedWorkoutShowsActualValuesAndOpensTheFinishedResultInProgress \
  -only-testing:UltimateCoachUITests/WorkoutFlowUITests/testFocusComparisonUsesActualMatchedSetsAndPersistsAcrossLaunches
run_tests -destination "$iphone15" -derivedDataPath "$qa/iPhone15" -resultBundlePath "$qa/regression-5.xcresult" \
  -only-testing:UltimateCoachUITests/UltimateCoachUITests/testOnboardingLoggingResumeAndHistory
run_tests -destination "$se" -derivedDataPath "$qa/SE" -resultBundlePath "$qa/merge-gate-1.xcresult" \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testClassicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable \
  -only-testing:UltimateCoachUITests/AppearanceUITests/testNordicLoggerAtLargestTextKeepsRestAndLoggingActionsReachable

xcrun xccov view --report --json "$qa/full-4.xcresult"
```
