import SwiftUI
import SwiftData

struct ContentView: View {
    @Query private var programs: [Program]
    @AppStorage("rest_whistle") private var restWhistle = false
    @AppStorage(CoachAppearance.storageKey) private var appearance = CoachAppearance.classic
    @State private var selectedTab = "today"

    private var whistleDeadline: Date? {
        guard restWhistle, let program = programs.first(where: { !$0.isArchived }) else { return nil }
        return program.days.first(where: { $0.status == .inProgress })?.restUntil
    }

    private var progressNavigation: (() -> Void)? {
        guard selectedTab != "progress" else { return nil }
        return { selectedTab = "progress" }
    }

    var body: some View {
        Group {
            if programs.isEmpty {
                StartDateSetupView()
            } else {
                TabView(selection: $selectedTab) {
                    Tab("Today", systemImage: "bolt.fill", value: "today") { TodayView() }
                    Tab("Program", systemImage: "calendar", value: "program") { ProgramScreen() }
                    Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: "progress") { ProgressScreen() }
                    Tab("Settings", systemImage: "gearshape", value: "settings") { SettingsView() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(appearance.style.accent)
        .environment(\.coachAppearance, appearance)
        .environment(\.showWorkoutProgress, progressNavigation)
        .onChange(of: whistleDeadline, initial: true) { _, deadline in RestWhistle.schedule(for: deadline) }
    }
}
