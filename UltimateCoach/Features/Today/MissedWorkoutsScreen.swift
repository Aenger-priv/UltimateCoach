import SwiftUI
import SwiftData

struct MissedWorkoutsScreen: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date()
    let days: [DayPlan]

    var body: some View {
        let missed = Self.pending(days, asOf: now)
        List {
            if missed.isEmpty {
                Text("No missed workouts to review.")
            } else {
                Section {
                    ForEach(missed, id: \.persistentModelID) { day in
                        NavigationLink { WorkoutScreen(day: day) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Week \(day.weekIdx) · \(day.workoutTitle)").font(.headline)
                                if let date = day.date {
                                    Text(date.formatted(date: .complete, time: .omitted))
                                        .font(.subheadline)
                                        .foregroundStyle(style.muted)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } header: {
                    Text("Open a workout to log it, reschedule it, or skip it.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .coachBackground()
        .navigationTitle("Missed workouts")
        .onChange(of: scenePhase) { if scenePhase == .active { now = Date() } }
    }

    static func pending(_ days: [DayPlan], asOf date: Date) -> [DayPlan] {
        let today = Calendar.current.startOfDay(for: date)
        return days.filter { day in
            day.status == .planned && !day.hasResults && day.date.map { $0 < today } == true
        }
        .sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }
}
