import SwiftUI

struct CycleDashboard: View {
    @Environment(\.coachStyle) private var style
    @AppStorage("units_kg") private var unitsKg = true
    @AppStorage(CycleDashboardMetrics.focusStorageKey) private var focusStorageValue = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    let program: Program
    let now: Date

    var body: some View {
        let metrics = CycleDashboardMetrics(program: program, now: now, focusStorageValue: focusStorageValue)
        Section("Current cycle") {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(program.track?.title ?? "Original program")
                        .font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text(cycleStage).font(.subheadline).foregroundStyle(style.muted)
                        .lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                }
                CycleCompletionBar(workouts: metrics.workouts)
            }
            .padding(.vertical, 6)

            metricRow("Current schedule through yesterday", symbol: "calendar.badge.checkmark") {
                if metrics.workouts.scheduledBeforeToday > 0 {
                    Text("\(metrics.workouts.finishedScheduledBeforeToday) of \(metrics.workouts.scheduledBeforeToday) visits finished")
                    Text("\(metrics.loggedSetsScheduledBeforeToday) of \(metrics.plannedSetsScheduledBeforeToday) prescribed sets logged")
                } else {
                    Text("Shows totals starting the day after your first scheduled workout.")
                }
            }
            NavigationLink("Cycle details") {
                CycleDetailScreen(program: program, now: now)
            }
            .accessibilityIdentifier("cycleDetails")
        }

        Section("Lift comparison") {
            if !metrics.focusLifts.isEmpty {
                focusPicker(metrics)
            }
            metricRow(comparisonTitle(metrics), symbol: "chart.xyaxis.line") {
                if let comparison = metrics.performance {
                    Text(comparison.summary(useKilograms: unitsKg)).foregroundStyle(.primary)
                    Text(comparison.previousDate.formatted(date: .abbreviated, time: .omitted)
                         + " and " + comparison.latestDate.formatted(date: .abbreviated, time: .omitted))
                    Text(comparison.workoutTitle)
                } else {
                    Text("Finish two sessions in the same slot and rep prescription with a matching load or rep count.")
                }
            }
            if let comparison = metrics.performance {
                NavigationLink("View comparison evidence") {
                    ScrollView {
                        LiftComparisonView(comparison: comparison).coachCard().coachPage()
                    }
                    .coachBackground()
                    .navigationTitle("Lift comparison")
                    .navigationBarTitleDisplayMode(.inline)
                }
                .accessibilityIdentifier("liftComparisonEvidence")
            }
        }
    }

    private func focusPicker(_ metrics: CycleDashboardMetrics) -> some View {
        Picker("Focus lift", selection: Binding(
            get: { metrics.selectedFocus?.storageValue ?? "" },
            set: { focusStorageValue = $0 }
        )) {
            Text("Latest available comparison").tag("")
            ForEach(metrics.focusLifts) { lift in
                Text("\(lift.name) · \(lift.equipment.capitalized)").tag(lift.storageValue)
            }
        }
        .pickerStyle(.navigationLink)
        .accessibilityIdentifier("progressFocusLift")
    }

    private func comparisonTitle(_ metrics: CycleDashboardMetrics) -> String {
        metrics.performance?.name ?? metrics.selectedFocus?.name ?? "No comparable sessions yet"
    }

    private var cycleStage: String {
        if let first = program.days.compactMap(\.date).min(), first > now {
            return "Starts " + first.formatted(date: .abbreviated, time: .omitted)
        }
        switch program.stage(now: now) {
        case .training:
            let today = Calendar.current.startOfDay(for: now)
            let active = program.days.first { $0.status == .inProgress }
            let next = program.days.filter { $0.status == .planned && ($0.date ?? .distantPast) >= today }
                .min { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
            if let day = active ?? next {
                let label = active == nil ? "Next workout" : "In progress"
                return day.isDeload ? "\(label) · Deload" : "\(label) · Week \(day.weekIdx) of \(program.trainingWeeks)"
            }
            return "\(program.trainingWeeks) training weeks"
        case .deload: return "Deload week"
        case .readyForNextTrack: return "Ready for the next cycle"
        }
    }

    private func metricRow(_ title: String, symbol: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: symbol)
                    .font(.body.weight(.medium)).foregroundStyle(style.accent)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                VStack(alignment: .leading, spacing: 2) { value() }
                    .font(.subheadline).foregroundStyle(style.muted)
            }
            .lineLimit(nil).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}
