import SwiftUI

struct CycleDetailScreen: View {
    @Environment(\.coachStyle) private var style
    @AppStorage(CycleDashboardMetrics.focusStorageKey) private var focusStorageValue = ""
    let program: Program
    let now: Date

    var body: some View {
        let metrics = CycleDashboardMetrics(program: program, now: now, focusStorageValue: focusStorageValue)
        List {
            Section {
                if metrics.workouts.scheduledBeforeToday == 0 {
                    Text("Your first scheduled workout enters this summary the following day.")
                } else {
                    measurement("Visits finished",
                                value: "\(metrics.workouts.finishedScheduledBeforeToday) of \(metrics.workouts.scheduledBeforeToday)")
                    if metrics.plannedSetsScheduledBeforeToday > 0 {
                        measurement("Prescribed sets logged",
                                    value: "\(metrics.loggedSetsScheduledBeforeToday) of \(metrics.plannedSetsScheduledBeforeToday)")
                    }
                }
            } header: {
                Text("Current schedule through yesterday")
            } footer: {
                Text("Uses your current schedule, including skipped workouts and deloads. Moving a workout can change these totals. Late and partial workouts count as finished visits. The set count shows how much prescribed lifting you logged.")
            }

            Section("Lift comparison") {
                if let comparison = metrics.performance {
                    LiftComparisonView(comparison: comparison).padding(.vertical, 3)
                } else {
                    if let focus = metrics.selectedFocus { Text(focus.name).font(.headline) }
                    Text("Finish two sessions in the same slot and prescription this cycle with a matching load or rep count. Deloads are excluded.")
                        .foregroundStyle(style.muted)
                }
            }

            if let row = RowingBenchmark.latest(in: program) {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(row.minutes)-minute row").font(.headline)
                        Text("\(row.previousMeters.formatted()) m → \(row.latestMeters.formatted()) m")
                            .font(.body.weight(.medium)).monospacedDigit()
                        Text(row.previousDate.formatted(date: .abbreviated, time: .omitted)
                             + " → " + row.latestDate.formatted(date: .abbreviated, time: .omitted))
                            .font(.subheadline).foregroundStyle(style.muted)
                    }
                } header: {
                    Text("Rowing distance")
                } footer: {
                    Text("Two rows with the same prescription and logged minutes. Similar effort makes the distances easier to compare.")
                }
            }

            Section {
                guidance("Pick a smaller milestone",
                         "Keep the weight steady and aim for one more clean rep within the prescribed range. Compare the same exercise with similar rest and effort.")
                guidance("If performance keeps falling",
                         "Review missed sets and recovery. Use a lighter target if needed, then build back through the rep range.")
                guidance("Choose the next emphasis",
                         "Maintaining a lift is a valid goal. For a different challenge after the deload, Strength emphasizes heavier lifts and Hypertrophy gives you more weekly sets.")
            } header: {
                Text("General training guidance")
            } footer: {
                Text("Use these ideas when they fit your goals. A workout log tracks performance and attendance. It does not measure muscle growth or explain why performance changed.")
            }
        }
        .scrollContentBackground(.hidden)
        .coachBackground()
        .navigationTitle("Cycle details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func measurement(_ name: String, value: String) -> some View {
        LabeledContent(name) { Text(value).bold().monospacedDigit() }
    }

    private func guidance(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(style.muted)
        }
        .padding(.vertical, 4)
    }
}
