import SwiftUI
import SwiftData

struct ProgressScreen: View {
    @Environment(\.coachStyle) private var style
    @Query private var days: [DayPlan]
    @Query private var programs: [Program]
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date()

    var body: some View {
        NavigationStack {
            List {
                let history = days.filter(\.hasResults).sorted {
                    ($0.progressActivityDate ?? .distantPast) > ($1.progressActivityDate ?? .distantPast)
                }
                Section("Workout history") {
                    if let latest = history.first {
                        NavigationLink { WorkoutScreen(day: latest) } label: {
                            WorkoutHistoryRow(day: latest)
                        }
                        .accessibilityIdentifier("historyWorkout_\(latest.weekIdx)_\(latest.dayIdx)")
                        if history.count > 1 {
                            NavigationLink("All workout history") {
                                List(history) { day in
                                    NavigationLink { WorkoutScreen(day: day) } label: {
                                        WorkoutHistoryRow(day: day)
                                    }
                                }
                                .scrollContentBackground(.hidden)
                                .coachBackground()
                                .navigationTitle("Workout history")
                                .navigationBarTitleDisplayMode(.inline)
                            }
                        }
                    } else {
                        Text("Your saved sets and conditioning will appear here.")
                            .foregroundStyle(style.muted)
                    }
                }
                if let program = programs.first(where: { !$0.isArchived }) {
                    CycleDashboard(program: program, now: now)
                }
                let groups = ExerciseTrendGroup.collect(from: history)
                if !groups.isEmpty {
                    Section("Exercise trends") {
                        ForEach(groups) { group in
                            NavigationLink {
                                ExerciseTrendScreen(group: group)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(group.id.name).font(.headline)
                                    Text(group.id.equipment.capitalized)
                                        .font(.subheadline).foregroundStyle(style.muted)
                                }
                                .padding(.vertical, 5)
                            }
                            .accessibilityIdentifier("exerciseTrend_\(group.id.name)_\(group.id.equipment)")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .coachBackground()
            .navigationTitle("Progress")
            .onAppear { now = .now }
            .onChange(of: scenePhase) { if scenePhase == .active { now = .now } }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in now = .now }
        }
    }
}
