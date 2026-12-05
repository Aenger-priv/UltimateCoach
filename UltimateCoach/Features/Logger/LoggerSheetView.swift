import SwiftUI
import SwiftData

struct LoggerSheetView: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.dismiss) private var dismiss
    @AppStorage("adaptive_rest") private var adaptiveRest = false
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("units_kg") private var unitsKg = true
    @AppStorage("barbell_inc") private var barbellInc = 2.5
    @AppStorage("db_inc") private var dbInc = 2.0
    @AppStorage("enable_rir") private var enableRIR = true
    let exercise: DayExercise
    @Binding var lastSaved: WorkoutLogging.SavedSet?
    let onNext: (() -> Void)?
    let onConditioning: (() -> Void)?
    @State private var weightText = ""
    @State private var reps = 8
    @State private var rir = 2.0
    @State private var recordEffort = false
    @State private var nextTarget: Target?
    @State private var previousSet: ExerciseLog?
    @State private var errorMessage: String?
    @State private var editing: ExerciseLog?
    @State private var scrollTarget: String?
    @FocusState private var weightFocused: Bool

    private var canLog: Bool { exercise.day.status == .inProgress && exercise.logs.count < exercise.sets }
    private var usesAddedWeight: Bool { exercise.template.equipment.lowercased() == "bodyweight" }
    private var increment: Double { exercise.template.equipment == "barbell" ? barbellInc : dbInc }
    private var sortedLogs: [ExerciseLog] { exercise.logs.sorted { $0.setIdx < $1.setIdx } }
    private var canUndo: Bool {
        editing == nil && exercise.day.status == .inProgress && lastSaved?.log.dayExercise === exercise
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    content
                }
                .onChange(of: scrollTarget) { _, target in
                    if let target { proxy.scrollTo(target, anchor: .top) }
                    scrollTarget = nil
                }
            }
            .coachBackground()
            .navigationTitle("Set log")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !typeSize.isAccessibilitySize { restTimer }
            }
            .safeAreaInset(edge: .bottom) { saveBar }
            .alert("Could not save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
            .onAppear {
                fill(from: sortedLogs.last)
                if exercise.day.status == .inProgress {
                    previousSet = try? WorkoutLogging.previousSet(for: exercise, context: context)
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Large text puts the timer in the scroll view so the set fields remain reachable.
            if typeSize.isAccessibilitySize { restTimer }
            VStack(alignment: .leading, spacing: 12) {
                Text(exercise.template.name)
                    .font(.title2.bold())
                    .foregroundStyle(style.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("loggerExerciseTitle")
                target
                if canLog || editing != nil {
                    Divider()
                    entry.id("setEntry")
                }
            }
            .coachCard()

            if exercise.logs.count >= exercise.sets, editing == nil {
                VStack(alignment: .leading, spacing: 8) {
                    Label("All \(exercise.sets) sets saved", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(style.accent)
                    if let target = nextTarget {
                        Text("Next target · \(target.repMin)–\(target.repMax) reps" +
                             (target.weight.map { " · " + WeightUnit.formatted($0, useKilograms: unitsKg) } ?? ""))
                        if let note = WorkoutLogging.nextTargetNote(after: exercise) {
                            Text(note).font(.footnote).foregroundStyle(style.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .coachCard()
            }
            if canLog {
                coaching
            } else if let previousSet {
                lastWorkout(previousSet).coachCard()
            }
            if !sortedLogs.isEmpty { savedSets.id("savedSets") }
        }
        .coachPage()
    }

    @ViewBuilder
    private var restTimer: some View {
        if exercise.day.status == .inProgress, !weightFocused || typeSize.isAccessibilitySize,
           let deadline = exercise.day.restUntil {
            RestTimer(deadline: deadline, suggestion: adaptiveRest && exercise.day.hasRestSuggestion,
                      onExtend: extendTimer, onEnd: clearTimer)
        }
    }

    @ViewBuilder
    private var saveBar: some View {
        if canLog || editing != nil || onNext != nil || onConditioning != nil || canUndo {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                if canUndo {
                    Button(action: undoSet) {
                        Text("Undo")
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 48, minHeight: 48)
                    }
                    .accessibilityLabel("Undo last set")
                }
                if canLog || editing != nil {
                    let title = editing == nil ? "Save set \(exercise.logs.count + 1)" : "Save changes"
                    Button(action: saveSet) {
                        VStack(spacing: 3) {
                            if typeSize.isAccessibilitySize {
                                Text(title)
                            } else {
                                Label(title, systemImage: "checkmark")
                            }
                            Text(saveReadback).font(.caption.weight(.medium))
                        }
                    }
                        .buttonStyle(CoachActionStyle())
                        .accessibilityLabel(Text(title))
                        .accessibilityValue(Text(saveReadback))
                        .accessibilityIdentifier("saveSet")
                } else if let onNext {
                    Button("Next exercise", systemImage: "arrow.right", action: onNext)
                        .buttonStyle(CoachActionStyle())
                } else if let onConditioning {
                    Button("Log conditioning", systemImage: "plus", action: onConditioning)
                        .buttonStyle(CoachActionStyle())
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(maxWidth: 656)
            .frame(maxWidth: .infinity)
            .coachBar()
            .animation(nil, value: canUndo)
            .animation(nil, value: exercise.logs.count)
        }
    }

    private var target: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                targetLabels
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 4) {
                targetLabels
            }
        }
        .font(.subheadline)
        .foregroundStyle(style.text)
    }

    @ViewBuilder
    private var targetLabels: some View {
        Text("Target").fontWeight(.semibold).foregroundStyle(style.accent)
        Text("\(exercise.sets) sets of \(exercise.targetRepsMin)–\(exercise.targetRepsMax) reps")
        Text(exercise.targetWeight.map { WeightUnit.formatted($0, useKilograms: unitsKg) } ?? "Bodyweight")
            .foregroundStyle(style.muted)
    }

    private var coaching: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let previousSet { lastWorkout(previousSet) }
            DisclosureGroup("Progression details") {
                VStack(alignment: .leading, spacing: 8) {
                    if !exercise.day.isDeload, (exercise.targetWeight ?? 0) > 0 {
                        let work = WorkoutLogging.liftExposure(for: exercise)
                        Text(exercise.logs.isEmpty
                             ? "Reach the top of the range on every set in two sessions at this load to earn an increase."
                             : "\(work.topSets) of \(exercise.sets) sets qualify toward a load increase.")
                        if !exercise.logs.isEmpty {
                            ProgressView(value: Double(work.topSets), total: Double(max(1, exercise.sets)))
                                .tint(style.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    if exercise.day.isDeload {
                        Text("Aim for 4 or more reps in reserve.")
                    } else {
                        let reserve = exercise.day.program.track == nil && exercise.phase == "STR" ? 1 : 2
                        Text("Aim for \(reserve) reps in reserve. Skipping the effort rating assumes \(reserve) for progression.")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .font(.subheadline)
                .foregroundStyle(style.muted)
                .padding(.top, 8)
            }
        }
        .coachCard()
    }

    private func lastWorkout(_ log: ExerciseLog) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Last set from a previous workout").font(.subheadline.weight(.semibold))
            Text(setSummary(log))
            Text(log.timestamp.formatted(date: .abbreviated, time: .omitted)).font(.subheadline)
        }
        .foregroundStyle(style.muted)
    }

    private func setSummary(_ log: ExerciseLog) -> String {
        WorkoutSetReadback.format(displayWeight: log.actualWeight.map { WeightUnit.display($0, useKilograms: unitsKg) },
                                  reps: log.reps, useKilograms: unitsKg,
                                  bodyweight: usesAddedWeight, locale: locale)
    }

    private var entry: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(editing.map { "Editing set \($0.setIdx)" } ?? "Set \(exercise.logs.count + 1) of \(exercise.sets)")
                .font(.headline).foregroundStyle(style.text).accessibilityAddTraits(.isHeader)
            let weightLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5)) : AnyLayout(HStackLayout(spacing: 12))
            weightLayout {
                Text(usesAddedWeight ? "Added weight" : "Weight")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(style.text)
                HStack {
                    TextField("Weight", text: $weightText)
                        .keyboardType(.decimalPad)
                        .focused($weightFocused)
                        .accessibilityLabel(unitsKg ? "Weight in kilograms" : "Weight in pounds")
                        .accessibilityIdentifier("weightInput")
                        .frame(minHeight: 48)
                        .foregroundStyle(style.text)
                    Text(unitsKg ? "kg" : "lb").foregroundStyle(style.muted)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 12)
                .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
            }
            Stepper(value: $reps, in: 1...100) {
                Text("Reps: \(reps)")
                    .foregroundStyle(style.text)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: 44)
            .accessibilityIdentifier("repsInput")
            Stepper {
                Text("Adjust by \(WeightUnit.formatted(increment, useKilograms: unitsKg))")
                    .fixedSize(horizontal: false, vertical: true)
            } onIncrement: { adjustWeight(by: increment) }
              onDecrement: { adjustWeight(by: -increment) }
            if enableRIR || editing?.rir != nil {
                Toggle("Record reps in reserve", isOn: $recordEffort)
                    .fixedSize(horizontal: false, vertical: true)
                if recordEffort {
                    Stepper(value: $rir, in: 0...6, step: 0.5) {
                        Text("Reps in reserve: \(rir.formatted())")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("How many more reps could you have done?")
                        .font(.footnote).foregroundStyle(style.muted)
                }
            }
            if editing != nil {
                Button("Cancel edit") {
                    editing = nil
                    fill(from: sortedLogs.last)
                    scrollTarget = "savedSets"
                }
                    .buttonStyle(CoachActionStyle(primary: false))
            }
        }
    }

    private var savedSets: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Saved sets").font(.headline).foregroundStyle(style.text).accessibilityAddTraits(.isHeader)
            ForEach(sortedLogs) { log in
                VStack(alignment: .leading, spacing: 4) {
                    Text("Set \(log.setIdx)").font(.subheadline.weight(.semibold))
                    Text(setSummary(log))
                        .foregroundStyle(style.muted)
                    if let reserve = log.rir {
                        Text("\(reserve.formatted()) reps in reserve").foregroundStyle(style.muted)
                    }
                    if exercise.day.status != .skipped {
                        Button("Edit set \(log.setIdx)") {
                            editing = log
                            fill(from: log, includeEffort: true)
                            scrollTarget = "setEntry"
                        }
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44, alignment: .leading)
                    }
                }
            }
        }
        .coachCard()
    }

    private var enteredWeight: Double? {
        try? FloatingPointFormatStyle<Double>.number.locale(locale).parseStrategy.parse(weightText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var saveReadback: String {
        guard let enteredWeight else { return "Enter a weight · \(reps) reps" }
        return WorkoutSetReadback.format(displayWeight: enteredWeight, reps: reps, useKilograms: unitsKg,
                                         bodyweight: usesAddedWeight, locale: locale)
    }

    private func fill(from log: ExerciseLog?, includeEffort: Bool = false) {
        let kg = log?.actualWeight ?? exercise.targetWeight ?? 0
        weightText = WeightUnit.display(kg, useKilograms: unitsKg)
            .formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...3)))
        reps = log?.reps ?? exercise.targetRepsMin
        if reps > 100 { reps = 100 }
        let reserve = exercise.day.isDeload ? 4.0 : (exercise.day.program.track == nil && exercise.phase == "STR" ? 1 : 2)
        rir = (includeEffort ? log?.rir : nil) ?? reserve
        recordEffort = includeEffort && log?.rir != nil
    }

    private func adjustWeight(by delta: Double) {
        let base = enteredWeight.map { WeightUnit.kilograms($0, useKilograms: unitsKg) } ?? exercise.targetWeight ?? 0
        weightText = WeightUnit.display(min(500, max(0, base + delta)), useKilograms: unitsKg)
            .formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...3)))
    }

    private func clearTimer() {
        do { try WorkoutSession.endRest(exercise.day, context: context) }
        catch { errorMessage = error.localizedDescription }
    }

    private func extendTimer() {
        do { try WorkoutSession.extendRest(exercise.day, context: context, adaptiveRest: adaptiveRest) }
        catch { errorMessage = error.localizedDescription }
    }

    private func undoSet() {
        guard let lastSaved else { return }
        fill(from: lastSaved.log, includeEffort: true)
        do {
            try WorkoutLogging.undo(lastSaved, context: context)
            self.lastSaved = nil
            nextTarget = nil
            scrollTarget = "setEntry"
        } catch {
            self.lastSaved = nil
            errorMessage = error.localizedDescription
        }
    }

    private func saveSet() {
        weightFocused = false
        guard let enteredWeight else { errorMessage = "Enter a valid weight."; return }
        let kg = WeightUnit.kilograms(enteredWeight, useKilograms: unitsKg)
        do {
            if let log = editing {
                nextTarget = try WorkoutLogging.editSet(log, kilograms: kg, reps: reps,
                    rir: recordEffort ? rir : nil, barbellIncrement: barbellInc, dumbbellIncrement: dbInc, context: context)
                editing = nil
                lastSaved = nil
                scrollTarget = "savedSets"
            } else {
                let saved = try WorkoutLogging.logSet(exercise: exercise, kilograms: kg, reps: reps,
                    rir: recordEffort ? rir : nil, barbellIncrement: barbellInc, dumbbellIncrement: dbInc, context: context, adaptiveRest: adaptiveRest)
                lastSaved = saved
                nextTarget = saved.nextTarget
            }
            fill(from: sortedLogs.last)
        } catch { errorMessage = error.localizedDescription }
    }
}
