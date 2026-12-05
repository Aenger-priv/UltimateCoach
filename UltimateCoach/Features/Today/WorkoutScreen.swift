import SwiftUI
import SwiftData

struct WorkoutScreen: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.coachAppearance) private var appearance
    @Environment(\.showWorkoutProgress) private var showWorkoutProgress
    @AppStorage("adaptive_rest") private var adaptiveRest = false
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("units_kg") private var unitsKg = true
    let day: DayPlan
    @State private var selectedExercise: DayExercise?
    @State private var selectedTarget: DayExercise?
    @State private var swapExercise: DayExercise?
    @State private var showConditioning = false
    @State private var openConditioningAfterLogging = false
    @State private var showReschedule = false
    @State private var confirmEarlyStart = false
    @State private var confirmFinish = false
    @State private var confirmSkip = false
    @State private var message: String?
    @State private var lastSaved: WorkoutLogging.SavedSet?

    private struct UpcomingTarget: Identifiable {
        let current: DayExercise
        let next: DayExercise
        var id: PersistentIdentifier { next.persistentModelID }
    }

    private var exercises: [DayExercise] { day.exercises.sorted { $0.orderIdx < $1.orderIdx } }
    private var canStart: Bool { day.status == .planned && !day.program.isArchived }
    private var reviewsStartingLoads: Bool { canStart && day.weekIdx == 1 }
    private var conditioningIsNext: Bool {
        day.status == .inProgress && day.nextExercise() == nil && day.hasUnloggedConditioning
    }
    private var isEarly: Bool {
        guard let date = day.date else { return false }
        return Calendar.current.compare(date, to: .now, toGranularity: .day) == .orderedDescending
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView { workoutContent }
                .onChange(of: day.status) { _, status in
                    if status == .finished || status == .inProgress {
                        scroll.scrollTo("workoutSummary", anchor: .top)
                    }
                }
        }
        .coachBackground()
        .navigationTitle("Workout")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) {
            if !typeSize.isAccessibilitySize { restTimer }
        }
        .safeAreaInset(edge: .bottom) { workoutActions }
        .sheet(item: $selectedExercise, onDismiss: showRequestedConditioning) {
            WorkoutLogger(exercise: $0, lastSaved: $lastSaved, onConditioning: chooseConditioningFromLogger)
        }
        .sheet(item: $selectedTarget) { TargetLoadSheet(exercise: $0) }
        .sheet(item: $swapExercise) { ExerciseSwapSheet(exercise: $0, onSwap: { lastSaved = nil }) }
        .sheet(isPresented: $showConditioning) {
            if let conditioning = day.conditioning { ConditioningLogSheet(conditioning: conditioning) }
        }
        .sheet(isPresented: $showReschedule) { WorkoutRescheduleSheet(day: day) }
        .confirmationDialog("Start this workout early?", isPresented: $confirmEarlyStart, titleVisibility: .visible) {
            Button("Start early", action: startWorkout)
            Button("Keep scheduled date", role: .cancel) {}
        } message: {
            if let date = day.date {
                Text("This workout is scheduled for \(date.formatted(date: .complete, time: .omitted)). Starting now keeps its scheduled date in Program.")
            }
        }
        .confirmationDialog("Finish this workout?", isPresented: $confirmFinish, titleVisibility: .visible) {
            if day.hasUnloggedConditioning {
                Button("Log conditioning") { showConditioning = true }
                    .accessibilityIdentifier("finishLogConditioning")
            }
            Button("Finish and save", action: finishWorkout)
            Button("Keep workout open", role: .cancel) {}
        } message: {
            Text(finishWarning)
        }
        .confirmationDialog("Skip this workout?", isPresented: $confirmSkip, titleVisibility: .visible) {
            Button("Skip workout") { attempt { try WorkoutSession.skip(day, context: context) } }
        }
        .alert("Workout action failed", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
    }

    private var workoutContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if typeSize.isAccessibilitySize { restTimer }
            summary.id("workoutSummary")
            if day.status == .finished {
                if let showWorkoutProgress {
                    Button("View Progress", systemImage: "chart.line.uptrend.xyaxis", action: showWorkoutProgress)
                        .buttonStyle(CoachActionStyle(primary: false))
                }
                exerciseSection("Lifting results")
                conditioningCard
                completionSummary
            } else {
                if canStart { preparation }
                if reviewsStartingLoads {
                    startingLoadReview
                }
                if canStart { plannedActions }
                if day.status == .inProgress, !day.hasResults {
                    Button("Cancel empty workout") { attempt { try WorkoutSession.cancelEmpty(day, context: context) } }
                        .buttonStyle(CoachActionStyle(primary: false))
                }
                if !reviewsStartingLoads { exerciseSection("Exercises") }
                conditioningCard
            }
        }
        .coachPage()
    }

    private var preparation: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Workout plan").font(.headline).accessibilityAddTraits(.isHeader)
            Text("\(exercises.count) lifting exercises · \(day.plannedSets) sets")
                .foregroundStyle(style.muted)
            if let conditioning = day.conditioning {
                Text("Conditioning: \(conditioning.protocolText)").foregroundStyle(style.muted)
            }
        }
        .coachCard()
    }

    private var startingLoadReview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Review starting loads").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Text("Check the suggested weights against what you can lift for the prescribed reps. Edit any target before starting.")
                .font(.subheadline)
                .foregroundStyle(style.muted)
            ForEach(exercises) { exercise in
                Divider()
                exerciseCard(exercise, reviewsStartingLoad: true)
            }
        }
        .coachCard()
    }

    private var plannedActions: some View {
        VStack(spacing: 8) {
            Button(isEarly ? "Start workout early" : "Start workout", systemImage: "play.fill") {
                if isEarly { confirmEarlyStart = true } else { startWorkout() }
            }
            .buttonStyle(CoachActionStyle())
            if !day.hasResults {
                actionLayout {
                    Button("Reschedule", systemImage: "calendar") { showReschedule = true }
                    Button("Skip workout", systemImage: "forward.end") { confirmSkip = true }
                }
                .buttonStyle(CoachActionStyle(primary: false))
            }
        }
    }

    @ViewBuilder
    private func exerciseSection(_ title: String) -> some View {
        if !exercises.isEmpty {
            Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            ForEach(exercises) { exercise in exerciseCard(exercise) }
        }
    }

    private func exerciseCard(_ exercise: DayExercise, reviewsStartingLoad: Bool = false) -> some View {
        ExerciseCardView(exercise: exercise, onLog: { selectedExercise = exercise },
                         onEditTarget: { selectedTarget = exercise }, onSwap: { swapExercise = exercise },
                         reviewsStartingLoad: reviewsStartingLoad)
    }

    @ViewBuilder
    private var conditioningCard: some View {
        if let conditioning = day.conditioning {
            ConditioningCardView(conditioning: conditioning, onLog: { showConditioning = true },
                                 showsLogAction: !conditioningIsNext)
        }
    }

    private var actionLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
    }

    @ViewBuilder
    private var workoutActions: some View {
        if day.status == .inProgress {
            let next = day.nextExercise()
            VStack(alignment: .leading, spacing: 6) {
                if let next {
                    Text("\(next.template.name) · Set \(next.logs.count + 1) of \(next.sets)")
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                actionLayout {
                    if let next {
                        Button("Log next set", systemImage: "plus") { selectedExercise = next }
                            .buttonStyle(CoachActionStyle())
                    } else if conditioningIsNext {
                        Button("Log conditioning", systemImage: "plus") { showConditioning = true }
                            .buttonStyle(CoachActionStyle())
                            .accessibilityIdentifier("logNextConditioning")
                    }
                    if day.hasResults {
                        Button("Finish workout") {
                            if day.hasRemainingWork { confirmFinish = true } else { finishWorkout() }
                        }
                        .buttonStyle(CoachActionStyle(primary: next == nil && !conditioningIsNext))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(maxWidth: 656)
            .frame(maxWidth: .infinity)
            .coachBar()
        }
    }

    private var finishWarning: String {
        let sets = day.remainingSets == 1 ? "1 planned lifting set" : "\(day.remainingSets) planned lifting sets"
        if day.remainingSets == 0 { return "Conditioning is still unlogged. You can save the work you’ve done." }
        if day.hasUnloggedConditioning { return "\(sets) and conditioning are still unlogged." }
        return "\(sets) remain unlogged. You can save the work you’ve done."
    }

    @ViewBuilder
    private var restTimer: some View {
        if day.status == .inProgress, selectedExercise == nil, let deadline = day.restUntil {
            RestTimer(deadline: deadline, suggestion: adaptiveRest && day.hasRestSuggestion, onExtend: {
                attempt { try WorkoutSession.extendRest(day, context: context, adaptiveRest: adaptiveRest) }
            }, onEnd: {
                attempt { try WorkoutSession.endRest(day, context: context) }
            })
        }
    }

    private var completionSummary: some View {
        let upcoming = exercises.compactMap { exercise in
            WorkoutLogging.nextPlannedExposure(after: exercise).map { UpcomingTarget(current: exercise, next: $0) }
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Next workout targets").font(.headline).accessibilityAddTraits(.isHeader)
            if upcoming.isEmpty {
                Text("No later targets for these lifts are on the schedule.")
                    .font(.subheadline).foregroundStyle(style.muted)
            }
            ForEach(upcoming) { pair in
                VStack(alignment: .leading, spacing: 4) {
                    Text(pair.next.template.name).font(.subheadline.weight(.semibold))
                    let weight = pair.next.targetWeight.map { WeightUnit.formatted($0, useKilograms: unitsKg) } ?? "Bodyweight"
                    Text("\(weight) · \(pair.next.sets) sets of \(pair.next.targetRepsMin)–\(pair.next.targetRepsMax) reps")
                    if let date = pair.next.day.date {
                        Text(pair.next.day.isDeload ? "Deload · \(date.formatted(date: .abbreviated, time: .omitted))"
                             : date.formatted(date: .abbreviated, time: .omitted))
                            .foregroundStyle(style.muted)
                    }
                    Text(targetExplanation(from: pair.current, to: pair.next)).foregroundStyle(style.muted)
                }
                .font(.subheadline)
            }
        }
        .coachCard()
    }

    private func targetExplanation(from exercise: DayExercise, to next: DayExercise) -> String {
        if next.manualTarget == true { return "You set this target." }
        if next.day.isDeload { return "This is the planned recovery target." }
        if exercise.logs.count < exercise.sets {
            return "The schedule still has this target. This lift had unlogged sets."
        }
        if let note = next.targetNote { return note }
        if next.targetWeight == exercise.targetWeight {
            return "The planned load is unchanged. No new load recommendation is available."
        }
        return "This is the load currently on the schedule."
    }

    private var summary: some View {
        let showsArtwork = appearance == .nordicClub && day.status == .finished
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if showsArtwork {
                    Image(systemName: day.hasRemainingWork ? "checkmark.circle" : "checkmark.circle.fill")
                        .font(.title2.weight(.semibold))
                        .accessibilityHidden(true)
                }
                Text(statusTitle)
                    .font(day.status == .finished ? .title2.bold() : .subheadline.weight(.semibold))
            }
            .foregroundStyle(style.accent)
            Text(day.isDeload ? "Deload · \(day.workoutTitle)" : "Week \(day.weekIdx) · \(day.workoutTitle)")
                .font(.title.bold()).accessibilityAddTraits(.isHeader)
                .foregroundStyle(style.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(showsArtwork ? "nordicWorkoutSummary" : "workoutTitle")
            workoutDates
            if day.isDeload, day.status != .finished {
                Text("Leave at least four reps in reserve. Use a lighter load or stop earlier if needed.")
                    .foregroundStyle(style.muted)
            }
            if day.status != .planned {
                Text("\(day.loggedSets) of \(day.plannedSets) sets saved")
                    .foregroundStyle(style.muted)
                if let minutes = day.conditioning?.loggedMinutes {
                    Text("\(minutes) min conditioning saved").foregroundStyle(style.muted)
                } else if day.status == .finished, day.hasUnloggedConditioning {
                    Text("Conditioning not logged").foregroundStyle(style.muted)
                }
            }
        }
        .coachCard(showsArtwork: showsArtwork)
    }

    private var statusTitle: String {
        if day.status == .finished { return day.hasRemainingWork ? "Finished early" : "Workout complete" }
        if day.program.isArchived && day.status == .planned { return "Archived" }
        return day.status.rawValue
    }

    @ViewBuilder
    private var workoutDates: some View {
        let calendar = Calendar.current
        let started = day.startedAt
        let finished = day.finishedAt
        if let scheduled = day.date, finished == nil || [started, finished].compactMap({ $0 }).contains(where: {
            !calendar.isDate($0, inSameDayAs: scheduled)
        }) {
            Text("Scheduled: \(scheduled.formatted(date: .complete, time: .omitted))")
                .foregroundStyle(style.text)
                .accessibilityIdentifier("workoutScheduledDate")
        }
        if let started, (finished ?? day.date).map({ !calendar.isDate($0, inSameDayAs: started) }) ?? true {
            Text("Started: \(started.formatted(date: .complete, time: .omitted))")
                .foregroundStyle(style.text)
                .accessibilityIdentifier(finished == nil ? "workoutActualDate" : "workoutStartedDate")
        }
        if let finished {
            Text("Finished: \(finished.formatted(date: .complete, time: .omitted))")
                .foregroundStyle(style.text)
                .accessibilityIdentifier("workoutActualDate")
        }
    }

    private func startWorkout() {
        attempt { try WorkoutSession.start(day, context: context) }
    }

    private func finishWorkout() {
        attempt {
            try WorkoutSession.finish(day, context: context)
            lastSaved = nil
        }
    }

    private func chooseConditioningFromLogger() {
        openConditioningAfterLogging = true
        selectedExercise = nil
    }

    private func showRequestedConditioning() {
        if openConditioningAfterLogging {
            openConditioningAfterLogging = false
            showConditioning = true
        }
    }

    private func attempt(_ action: () throws -> Void) {
        do { try action() }
        catch { message = error.localizedDescription }
    }
}
