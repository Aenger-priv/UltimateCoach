import Foundation
import SwiftData

struct CycleDashboardMetrics {
    struct Workouts {
        let finishedWorkouts: Int
        let totalWorkouts: Int
        let scheduledBeforeToday: Int
        let finishedScheduledBeforeToday: Int

        init(program: Program, now: Date = .now, calendar: Calendar = .current) {
            let today = calendar.startOfDay(for: now)
            let due = program.days.filter { $0.date.map { $0 < today } == true }
            finishedWorkouts = program.days.count { $0.status == .finished }
            totalWorkouts = program.days.count
            scheduledBeforeToday = due.count
            finishedScheduledBeforeToday = due.count { $0.status == .finished }
        }
    }

    struct LiftFocus: Hashable, Identifiable {
        let name: String
        let equipment: String

        var id: String { storageValue }
        // Prefix the length so imported names may contain any separator.
        var storageValue: String { "\(equipment.utf8.count):\(equipment)\(name)" }

        init(name: String, equipment: String) {
            self.name = name
            self.equipment = equipment
        }

        init(_ exercise: DayExercise) {
            self.init(name: exercise.template.name, equipment: exercise.template.equipment)
        }
    }

    enum PerformanceMetric {
        case repsAtSameLoad, loadAtSameReps
    }

    struct SetEvidence {
        let weight: Double?
        let reps: Int
        let rir: Double?
        let date: Date

        init(_ log: ExerciseLog) {
            weight = log.actualWeight
            reps = log.reps
            rir = log.rir
            date = log.timestamp
        }
    }

    struct Performance {
        let lift: LiftFocus
        let metric: PerformanceMetric
        let previousSet: SetEvidence
        let latestSet: SetEvidence
        let previousWorkoutWasPartial: Bool
        let latestWorkoutWasPartial: Bool
        let previousRecordedSets: Int
        let latestRecordedSets: Int
        let workoutTitle: String
        let trackTitle: String
        let repMinimum: Int
        let repMaximum: Int
        let prescribedSets: Int

        var name: String { lift.name }
        var equipment: String { lift.equipment }
        var previousDate: Date { previousSet.date }
        var latestDate: Date { latestSet.date }
        var previousValue: Double { value(for: previousSet) }
        var latestValue: Double { value(for: latestSet) }
        var sharedWeight: Double? {
            guard metric == .repsAtSameLoad, let weight = latestSet.weight, weight > 0 else { return nil }
            return weight
        }
        var sharedReps: Int? { metric == .loadAtSameReps ? latestSet.reps : nil }

        private func value(for set: SetEvidence) -> Double {
            metric == .repsAtSameLoad ? Double(set.reps) : set.weight ?? 0
        }
    }

    static let focusStorageKey = "progress_focus_lift"

    let workouts: Workouts
    let loggedSetsScheduledBeforeToday: Int
    let plannedSetsScheduledBeforeToday: Int
    let focusLifts: [LiftFocus]
    let selectedFocus: LiftFocus?
    let performance: Performance?

    init(program: Program, now: Date = .now, calendar: Calendar = .current, focus: LiftFocus? = nil) {
        self.init(program: program, now: now, calendar: calendar, focusStorageValue: focus?.storageValue ?? "")
    }

    init(program: Program, now: Date = .now, calendar: Calendar = .current, focusStorageValue: String) {
        workouts = Workouts(program: program, now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let dueExercises = program.days.filter { $0.date.map { $0 < today } == true }.flatMap(\.exercises)
        loggedSetsScheduledBeforeToday = dueExercises.reduce(0) { $0 + min($1.logs.count, $1.sets) }
        plannedSetsScheduledBeforeToday = dueExercises.reduce(0) { $0 + $1.sets }
        let exercises = program.days.filter { !$0.isDeload }.flatMap(\.exercises)
        focusLifts = Set(exercises.map(LiftFocus.init)).sorted {
            ($0.name.localizedLowercase, $0.equipment, $0.name) < ($1.name.localizedLowercase, $1.equipment, $1.name)
        }
        selectedFocus = focusLifts.first { $0.storageValue == focusStorageValue }
        performance = Self.latestComparison(in: exercises, focus: selectedFocus)
    }

    private struct Prescription: Hashable {
        let program: PersistentIdentifier
        let lift: LiftFocus
        let day: Int
        let order: Int
        let phase: String
        let minReps: Int
        let maxReps: Int
        let sets: Int
        let restSeconds: Int
        let tempo: String?

        init(_ exercise: DayExercise) {
            program = exercise.day.program.persistentModelID
            lift = LiftFocus(exercise)
            day = exercise.day.dayIdx
            order = exercise.orderIdx
            phase = exercise.phase
            minReps = exercise.targetRepsMin
            maxReps = exercise.targetRepsMax
            sets = exercise.sets
            restSeconds = exercise.restSeconds
            tempo = exercise.template.tempo
        }
    }

    private struct Exposure {
        let exercise: DayExercise
        let lastSetDate: Date
        let byLoad: [Double: SetEvidence]
        let byReps: [Int: SetEvidence]

        init?(_ exercise: DayExercise) {
            let bodyweight = exercise.template.equipment.lowercased() == "bodyweight"
            var byLoad: [Double: SetEvidence] = [:]
            var byReps: [Int: SetEvidence] = [:]
            for log in exercise.logs where log.reps > 0 {
                let weight = log.actualWeight ?? 0
                guard weight.isFinite, weight >= 0, bodyweight || weight > 0 else { continue }
                // Treat negligible conversion differences as the same load, preserving positive added weight.
                let scaled = weight * 1_000
                let rounded = scaled.isFinite ? scaled.rounded() / 1_000 : weight
                let load = rounded > 0 ? rounded : weight
                let set = SetEvidence(log)
                if let existing = byLoad[load] {
                    if (set.reps, set.date) > (existing.reps, existing.date) { byLoad[load] = set }
                } else {
                    byLoad[load] = set
                }
                if weight > 0 {
                    if let existing = byReps[log.reps] {
                        if (weight, set.date) > (existing.weight ?? 0, existing.date) {
                            byReps[log.reps] = set
                        }
                    } else {
                        byReps[log.reps] = set
                    }
                }
            }
            guard let lastSetDate = exercise.logs.map(\.timestamp).max(), !byLoad.isEmpty else { return nil }
            self.exercise = exercise
            self.lastSetDate = lastSetDate
            self.byLoad = byLoad
            self.byReps = byReps
        }
    }

    static func latestComparison(in exercises: [DayExercise], focus: LiftFocus? = nil) -> Performance? {
        let eligible = exercises.filter { exercise in
            exercise.day.status == .finished && !exercise.day.isDeload
                && (focus == nil || LiftFocus(exercise) == focus)
        }
        let cohorts = Dictionary(grouping: eligible, by: Prescription.init)
        let comparisons = cohorts.compactMap { prescription, exercises -> (Performance, Int, Int)? in
            guard let comparison = latestPair(in: exercises) else { return nil }
            return (comparison, prescription.day, prescription.order)
        }
        // Pick by recency and exercise order. The direction of change never affects selection.
        return comparisons.max { left, right in
            let (lhs, lhsDay, lhsOrder) = left
            let (rhs, rhsDay, rhsOrder) = right
            if lhs.latestDate != rhs.latestDate { return lhs.latestDate < rhs.latestDate }
            if lhs.previousDate != rhs.previousDate { return lhs.previousDate < rhs.previousDate }
            return (rhsDay, rhsOrder, rhs.name, rhs.equipment) < (lhsDay, lhsOrder, lhs.name, lhs.equipment)
        }?.0
    }

    private static func latestPair(in exercises: [DayExercise]) -> Performance? {
        let exposures = exercises.compactMap(Exposure.init).sorted {
            ($0.lastSetDate, $0.exercise.day.weekIdx) > ($1.lastSetDate, $1.exercise.day.weekIdx)
        }
        for (index, latest) in exposures.enumerated() {
            for previous in exposures.dropFirst(index + 1) where previous.exercise.day !== latest.exercise.day {
                if let result = compare(previous: previous, latest: latest) { return result }
            }
        }
        return nil
    }

    private static func compare(previous: Exposure, latest: Exposure) -> Performance? {
        // At a shared load use the best rep count. Otherwise use the heaviest sets at the highest shared reps.
        if let load = latest.byLoad.keys.filter({ previous.byLoad[$0] != nil }).max(),
           let earlierSet = previous.byLoad[load], let laterSet = latest.byLoad[load] {
            return performance(.repsAtSameLoad, earlierSet, laterSet, previous: previous, latest: latest)
        }
        guard let reps = latest.byReps.keys.filter({ previous.byReps[$0] != nil }).max(),
              let earlierSet = previous.byReps[reps], let laterSet = latest.byReps[reps] else { return nil }
        return performance(.loadAtSameReps, earlierSet, laterSet, previous: previous, latest: latest)
    }

    private static func performance(_ metric: PerformanceMetric, _ previousSet: SetEvidence, _ latestSet: SetEvidence,
                                    previous: Exposure, latest: Exposure) -> Performance {
        let exercise = latest.exercise
        return Performance(lift: LiftFocus(exercise), metric: metric, previousSet: previousSet, latestSet: latestSet,
                           previousWorkoutWasPartial: previous.exercise.day.hasRemainingWork,
                           latestWorkoutWasPartial: exercise.day.hasRemainingWork,
                           previousRecordedSets: previous.exercise.logs.count, latestRecordedSets: exercise.logs.count,
                           workoutTitle: exercise.day.workoutTitle,
                           trackTitle: exercise.day.program.track?.title ?? "Original program",
                           repMinimum: exercise.targetRepsMin, repMaximum: exercise.targetRepsMax,
                           prescribedSets: exercise.sets)
    }
}
