# Integration and independent review

Reviewed on 2026-12-03 using the configured builder, tester, and reviewer roles. The main session integrated the work on `feature/nordic-club-appearance`.

## Findings

The reviewer identified no high or critical source defect. Review covered the shared palette, preference storage, environment propagation, Today, logger, rest timer, finished summary, and inherited Program/Progress tint. It included actual Classic and Nordic standard screenshots, both appearances' largest-text logger captures, and the Nordic keyboard capture.

**Medium severity: unresolved focused accessibility test failures.** The final iPhone SE Accessibility XXXL run failed both tests (2/2), at `AppearanceUITests.swift:125` and `:170`. Each fails on `isHittable` for the non-interactive exercise-title `StaticText`. That property checks for a tappable point; it does not establish whether the full multiline title is readable. Earlier same-size screenshots show the complete title, so the reviewer did not classify these failures as evidence of a high-severity app defect. They remain real validation failures: the checked-in focused suite is not green and needs a meaningful visibility/scroll assertion in follow-up. No further remediation was attempted after the workflow's three-iteration limit.

The final Nordic test reached effort entry, the numeric keyboard with active rest, save, undo, End rest, and reopening the logger before its title assertion failed. The final Classic test stopped at its title assertion before keyboard/effort checks. The complete Classic SE keyboard/effort flow therefore remains unverified by that run. The implementation is delivered with incomplete accessibility qualification; do not interpret source review as a fully passing acceptance result.

Simulator testing found an empty accessibility value on the native appearance picker. The builder added an explicit selected value; the subsequent standard appearance test verified it. Other initial UI-test failures involved querying a native Stepper as separate static text, tapping an offscreen portion of a large switch, and screenshot scroll positioning. The tester corrected those test interactions.

## Integration decisions

- Classic remains the default; both appearances remain dark. A device preference is stored separately from workout backups. Environment changes preserve view identity and do not replace the workout store.
- Nordic Club uses the bundled original photograph only on Today and finished summaries. The diagonal oar-blade cut, labels, controls, and timers are drawn in SwiftUI.
- At accessibility text sizes the rest timer scrolls with the workout/logger content. This keeps entry fields and the fixed save action reachable on the iPhone SE; viewing the timer again can require scrolling.
- The implementation changes presentation and debug-only in-memory test fixtures. It does not change training prescriptions, adaptive-rest decisions, analytics, or the backup format.
- The user's final instruction to commit and push each main increment supersedes the handoff's earlier local-only instruction. Only the feature branch was pushed.

## Remaining verification limits

VoiceOver labels and values were checked through the accessibility tree, but a manual spoken VoiceOver walkthrough and physical-device testing were not performed. Simulator coverage is recorded in [validation.md](validation.md).
