import SwiftUI
import SwiftData

struct WorkoutLogger: View {
    @State private var exercise: DayExercise
    @Binding var lastSaved: WorkoutLogging.SavedSet?
    let onConditioning: () -> Void

    init(exercise: DayExercise, lastSaved: Binding<WorkoutLogging.SavedSet?>, onConditioning: @escaping () -> Void) {
        _exercise = State(initialValue: exercise)
        _lastSaved = lastSaved
        self.onConditioning = onConditioning
    }

    var body: some View {
        let next = exercise.day.nextExercise(excluding: exercise)
        LoggerSheetView(exercise: exercise, lastSaved: $lastSaved, onNext: next.map { next in
            { exercise = next }
        }, onConditioning: next == nil && exercise.day.status == .inProgress && exercise.day.hasUnloggedConditioning
            ? onConditioning : nil)
        .id(exercise.persistentModelID)
    }
}
