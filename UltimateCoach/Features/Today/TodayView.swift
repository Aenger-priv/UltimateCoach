import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.coachAppearance) private var appearance
    @Environment(\.modelContext) private var context
    @Query(sort: \DayPlan.date) private var allDays: [DayPlan]
    @Query private var programs: [Program]
    private var days: [DayPlan] { allDays.filter { !$0.program.isArchived } }
    private var activeProgram: Program? { programs.first { !$0.isArchived } }
    @Environment(\.scenePhase) private var scenePhase
    @State private var currentDate = Date()
    @State private var restartFrom: Program?
    @State private var rescheduling: DayPlan?
    @State private var confirmingSkip = false
    @State private var skipError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(currentDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(style.muted)
                    if let active = days.first(where: { $0.status == .inProgress }) {
                        workoutCard(active, eyebrow: "IN PROGRESS", action: "Resume workout")
                    } else if let program = activeProgram, program.stage(now: currentDate) == .readyForNextTrack {
                        CycleActions(program: program, now: currentDate).coachCard()
                    } else if let today = days.first(where: isToday) {
                        workoutCard(today, eyebrow: today.status == .finished ? "SESSION SAVED" : "ON THE SCHEDULE",
                                    action: today.status == .finished ? "View workout" : "Open workout")
                    } else if let next = nextWorkout {
                        Text("Rest day").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                        workoutCard(next, eyebrow: "UP NEXT", action: "Preview workout")
                    } else if activeProgram == nil, let archived = Program.latestArchived(in: programs) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Ready for a new program").font(.title2.bold())
                            Text("Your saved workouts are in Progress.").foregroundStyle(style.muted)
                            Button("Choose next track", systemImage: "arrow.right") { restartFrom = archived }
                                .buttonStyle(CoachActionStyle())
                        }
                        .coachCard()
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("No upcoming workouts").font(.title2.bold())
                            Text("Open Program to review your schedule and revisit missed workouts.")
                                .foregroundStyle(style.muted)
                        }
                        .coachCard()
                    }
                    if let missedWorkout {
                        missedCard(missedWorkout)
                    }
                    if !laterWorkouts.isEmpty {
                        Text("Coming up").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        ForEach(laterWorkouts) { day in
                            NavigationLink {
                                WorkoutScreen(day: day)
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(day.isDeload ? "Deload · \(day.workoutTitle)" : "Week \(day.weekIdx) · \(day.workoutTitle)")
                                            .font(.headline)
                                        if let date = day.date {
                                            Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                                                .font(.subheadline).foregroundStyle(style.muted)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                                        .foregroundStyle(style.muted).accessibilityHidden(true)
                                }
                                .coachCard()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .coachPage()
            }
            .coachBackground()
            .navigationTitle("Today")
            .sheet(item: $restartFrom) { StartDateSetupView(previous: $0) }
            .sheet(item: $rescheduling) { WorkoutRescheduleSheet(day: $0) }
            .alert("Skip this missed workout?", isPresented: $confirmingSkip, presenting: missedWorkout) { day in
                Button("Skip workout", role: .destructive) {
                    do { try WorkoutSession.skip(day, context: context) }
                    catch { skipError = error.localizedDescription }
                }
                Button("Keep workout", role: .cancel) {}
            } message: { _ in
                Text("Your other workouts keep their dates.")
            }
            .alert("Could not skip workout", isPresented: Binding(get: { skipError != nil },
                                                                  set: { if !$0 { skipError = nil } })) {
                Button("OK") { skipError = nil }
            } message: { Text(skipError ?? "") }
            .onChange(of: scenePhase) { _, phase in if phase == .active { currentDate = Date() } }
        }
    }

    private func missedCard(_ day: DayPlan) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Missed workout", systemImage: "calendar.badge.exclamationmark")
                .font(.headline).accessibilityAddTraits(.isHeader)
            Text("Week \(day.weekIdx) · \(day.workoutTitle)")
            if let date = day.date {
                Text(date.formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline).foregroundStyle(style.muted)
            }
            Button("Reschedule", systemImage: "calendar") { rescheduling = day }
                .buttonStyle(CoachActionStyle(primary: false))
            Button("Skip workout") { confirmingSkip = true }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            if missedWorkouts.count > 1 {
                Text("\(missedWorkouts.count) missed workouts").foregroundStyle(style.muted)
                NavigationLink("Review missed workouts") { MissedWorkoutsScreen(days: missedWorkouts) }
                    .buttonStyle(CoachActionStyle(primary: false))
            }
        }
        .coachCard()
    }

    private func workoutCard(_ day: DayPlan, eyebrow: String, action: String) -> some View {
        let showsArtwork = appearance == .nordicClub
        return VStack(alignment: .leading, spacing: 14) {
            Label(eyebrow, systemImage: "bolt.fill")
                .font(.caption.weight(.bold)).tracking(1)
                .foregroundStyle(style.accent)
            Text(day.isDeload ? "Deload · \(day.workoutTitle)" : "Week \(day.weekIdx) · \(day.workoutTitle)")
                .font(.title.weight(.bold)).accessibilityAddTraits(.isHeader)
                .foregroundStyle(style.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(showsArtwork ? "nordicWorkoutHero" : "todayWorkoutTitle")
            if let date = day.date, !Calendar.current.isDate(date, inSameDayAs: currentDate) {
                Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .foregroundStyle(style.muted)
            }
            Text("\(day.exercises.count) exercises · \(day.plannedSets) sets")
                .foregroundStyle(style.muted)
            if day.status == .inProgress, day.plannedSets > 0 {
                ProgressView(value: min(Double(day.loggedSets) / Double(day.plannedSets), 1))
                    .accessibilityLabel("Workout progress")
                    .accessibilityValue("\(day.loggedSets) of \(day.plannedSets) sets saved")
            }
            NavigationLink { WorkoutScreen(day: day) } label: {
                Label(action, systemImage: "arrow.right")
            }
            .buttonStyle(CoachActionStyle())
        }
        .coachCard(showsArtwork: showsArtwork)
    }

    private func isToday(_ day: DayPlan) -> Bool {
        day.status != .skipped && day.date.map { Calendar.current.isDate($0, inSameDayAs: currentDate) } == true
    }

    private var upcoming: [DayPlan] {
        days.filter { $0.status == .planned && ($0.date ?? .distantPast) > currentDate }
    }

    private var nextWorkout: DayPlan? { upcoming.first }

    private var missedWorkout: DayPlan? { missedWorkouts.first }

    private var missedWorkouts: [DayPlan] {
        guard activeProgram?.stage(now: currentDate) != .readyForNextTrack else { return [] }
        return MissedWorkoutsScreen.pending(days, asOf: currentDate)
    }

    private var laterWorkouts: [DayPlan] {
        let hasCurrentWorkout = days.contains { $0.status == .inProgress || isToday($0) }
        return Array(upcoming.dropFirst(hasCurrentWorkout ? 0 : 1).prefix(2))
    }
}
