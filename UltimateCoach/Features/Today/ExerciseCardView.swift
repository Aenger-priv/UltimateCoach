import SwiftUI

struct ExerciseCardView: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.locale) private var locale
    @AppStorage("units_kg") private var unitsKg = true
    let exercise: DayExercise
    var onLog: () -> Void
    var onEditTarget: () -> Void
    var onSwap: () -> Void
    var reviewsStartingLoad = false

    private var canLog: Bool { exercise.day.status == .inProgress && exercise.logs.count < exercise.sets }

    var body: some View {
        if reviewsStartingLoad { content } else { content.coachCard() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(exercise.template.name)
                    .font(.headline).accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                if !ExerciseSubstitution.choices(for: exercise).isEmpty {
                    Spacer(minLength: 4)
                    Menu {
                        Button("Swap exercise", systemImage: "arrow.left.arrow.right", action: onSwap)
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Options for \(exercise.template.name)")
                }
            }
            if exercise.day.status == .finished {
                performedWork
            } else {
                Text("\(exercise.sets) sets · \(exercise.targetRepsMin)–\(exercise.targetRepsMax) reps")
                    .font(.subheadline).foregroundStyle(style.muted)
                if let weight = exercise.targetWeight {
                    Text(WeightUnit.formatted(weight, useKilograms: unitsKg))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                } else {
                    Text("Bodyweight").font(.subheadline).foregroundStyle(style.muted)
                }
                if let note = exercise.targetNote {
                    Text(note).font(.footnote).foregroundStyle(style.muted)
                }
            }
            if !exercise.day.program.isArchived && exercise.day.status == .planned && exercise.logs.isEmpty {
                if reviewsStartingLoad {
                    Button(action: onEditTarget) {
                        Label("Edit target weight", systemImage: "slider.horizontal.3")
                            .frame(minHeight: 48, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Edit target weight, \(exercise.template.name)")
                    .accessibilityIdentifier("reviewTarget_\(exercise.orderIdx)")
                } else {
                    Button("Edit target weight", systemImage: "slider.horizontal.3", action: onEditTarget)
                        .buttonStyle(CoachActionStyle(primary: false))
                        .accessibilityLabel("Edit target weight, \(exercise.template.name)")
                }
            }
            if canLog || !exercise.logs.isEmpty {
                Button(action: onLog) {
                    Label(canLog ? "Log set" : "View sets", systemImage: canLog ? "plus" : "list.bullet")
                }
                .buttonStyle(CoachActionStyle(primary: false))
                .accessibilityLabel("\(canLog ? "Log set" : "View sets"), \(exercise.template.name)")
                .accessibilityIdentifier("exerciseAction_\(exercise.orderIdx)")
            }
        }
    }

    private var performedWork: some View {
        VStack(alignment: .leading, spacing: 5) {
            if exercise.logs.isEmpty {
                Text("No sets logged")
            } else {
                Text("\(exercise.logs.count) of \(exercise.sets) sets logged")
                ForEach(exercise.logs.sorted { $0.setIdx < $1.setIdx }) { log in
                    let actual = WorkoutSetReadback.format(
                        displayWeight: log.actualWeight.map { WeightUnit.display($0, useKilograms: unitsKg) },
                        reps: log.reps, useKilograms: unitsKg,
                        bodyweight: exercise.template.equipment.lowercased() == "bodyweight", locale: locale
                    )
                    Text("Set \(log.setIdx) · \(actual)")
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(style.muted)
    }
}
