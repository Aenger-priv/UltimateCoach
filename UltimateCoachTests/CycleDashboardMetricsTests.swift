import Foundation
import SwiftData
import XCTest
@testable import UltimateCoach

@MainActor
final class CycleDashboardMetricsTests: XCTestCase {
    func testAttendanceAndLoggedSetsUseClosedScheduleDatesAndCountDeloadWork() throws {
        let fixture = try Fixture(track: .hypertrophy)
        let first = fixture.day(week: 1, offset: -4, finished: true)
        fixture.exercise(first, logs: [(20, 10)])
        let skipped = fixture.day(week: 2, offset: -3)
        skipped.skippedAt = fixture.now
        fixture.exercise(skipped)
        let running = fixture.day(week: 3, offset: -2)
        running.startedAt = fixture.now
        fixture.exercise(running, logs: [(20, 7), (20, 6), (20, 5)])
        let moved = fixture.day(week: 4, offset: -1)
        fixture.exercise(moved)
        fixture.exercise(fixture.day(week: 5, offset: 0))
        fixture.exercise(fixture.day(week: 6, offset: 5, finished: true), logs: [(25, 8)])
        fixture.exercise(fixture.day(week: 13, offset: -5, finished: true), logs: [(10, 5)])
        fixture.day(week: 7, offset: 7).date = nil

        var metrics = fixture.metrics
        XCTAssertEqual(metrics.workouts.finishedWorkouts, 3)
        XCTAssertEqual(metrics.workouts.totalWorkouts, 8)
        XCTAssertEqual(metrics.workouts.finishedScheduledBeforeToday, 2)
        XCTAssertEqual(metrics.workouts.scheduledBeforeToday, 5)
        XCTAssertEqual(metrics.loggedSetsScheduledBeforeToday, 4)
        XCTAssertEqual(metrics.plannedSetsScheduledBeforeToday, 10)

        moved.date = fixture.now.addingTimeInterval(86400)
        metrics = fixture.metrics
        XCTAssertEqual(metrics.workouts.scheduledBeforeToday, 4)
        XCTAssertEqual(metrics.plannedSetsScheduledBeforeToday, 8)
    }

    func testFirstDayShowsNoAdherenceCohortOrComparablePerformance() throws {
        let fixture = try Fixture(track: .strength)
        fixture.exercise(fixture.day(week: 1, offset: 0, finished: true), logs: [(50, 5)])
        let metrics = fixture.metrics
        XCTAssertEqual(metrics.workouts.finishedWorkouts, 1)
        XCTAssertEqual(metrics.workouts.scheduledBeforeToday, 0)
        XCTAssertEqual(metrics.plannedSetsScheduledBeforeToday, 0)
        XCTAssertNil(metrics.performance)
    }

    func testStrengthComparisonUsesLastTwoSessionsOfSameSlotAndExcludesDeload() throws {
        let fixture = try Fixture(track: .strength)
        fixture.exercise(fixture.day(week: 1, offset: -20, finished: true), logs: [(60, 3)])
        let previous = fixture.day(week: 2, offset: -13, finished: true)
        fixture.exercise(previous, logs: [(65, 1), (60, 4)])
        let latest = fixture.day(week: 3, offset: -6, finished: true)
        fixture.exercise(latest, logs: [(60, 5), (500, 11)], rir: 2)
        fixture.exercise(fixture.day(week: 3, slot: 4, offset: -5, finished: true), logs: [(80, 5)])
        fixture.exercise(fixture.day(week: 13, offset: -3, finished: true), logs: [(40, 3)])
        fixture.exercise(fixture.day(week: 4, offset: -2), logs: [(90, 1)])
        let performance = try XCTUnwrap(fixture.metrics.performance)
        XCTAssertEqual(performance.name, "Bench Press")
        XCTAssertEqual(performance.metric, .repsAtSameLoad)
        XCTAssertEqual(performance.previousSet.weight, 60)
        XCTAssertEqual(performance.previousSet.reps, 4)
        XCTAssertNil(performance.previousSet.rir)
        XCTAssertEqual(performance.previousSet.date, previous.finishedAt)
        XCTAssertEqual(performance.latestSet.weight, 60)
        XCTAssertEqual(performance.latestSet.reps, 5)
        XCTAssertEqual(performance.latestSet.rir, 2)
        XCTAssertEqual(performance.latestSet.date, latest.finishedAt)
    }

    func testHypertrophyShowsSameRepResultAndNeverComparesUnmatchedLoads() throws {
        let fixture = try Fixture(track: .hypertrophy)
        fixture.exercise(fixture.day(week: 1, offset: -15, finished: true), logs: [(20, 12), (25, 8), (30, 5)])
        let comparable = fixture.day(week: 2, offset: -8, finished: true)
        fixture.exercise(comparable, logs: [(20, 14), (25, 8), (25, 7)])
        let performance = try XCTUnwrap(fixture.metrics.performance)
        XCTAssertEqual(performance.metric, .repsAtSameLoad)
        XCTAssertEqual(performance.sharedWeight, 25)
        XCTAssertEqual(performance.previousValue, 8)
        XCTAssertEqual(performance.latestValue, 8)

        fixture.exercise(fixture.day(week: 3, offset: -1, finished: true), logs: [(27.5, 10)])
        XCTAssertEqual(fixture.metrics.performance?.latestSet.date, comparable.finishedAt)
        XCTAssertEqual(fixture.metrics.performance?.latestSet.weight, 25)
    }

    func testDifferentPrescriptionCannotReplaceComparablePartialEvidence() throws {
        let fixture = try Fixture(track: .strength)
        let previous = fixture.day(week: 1, offset: -15, finished: true)
        let partial = fixture.day(week: 2, offset: -8, finished: true)
        let changedPrescription = fixture.day(week: 3, offset: -1, finished: true)
        fixture.exercise(previous, logs: [(50, 5), (50, 6)], rir: 3)
        fixture.exercise(partial, logs: [(50, 7)])
        fixture.exercise(changedPrescription, logs: [(50, 9), (50, 10)], maxReps: 12)

        let performance = try XCTUnwrap(fixture.metrics.performance)
        XCTAssertEqual(performance.previousSet.reps, 6)
        XCTAssertFalse(performance.previousWorkoutWasPartial)
        XCTAssertEqual(performance.latestSet.reps, 7)
        XCTAssertEqual(performance.latestSet.date, partial.finishedAt)
        XCTAssertTrue(performance.latestWorkoutWasPartial)
        XCTAssertNil(performance.latestSet.rir)
    }

    func testSelectedFocusUsesActualSetsFromItsLiftAndEquipment() throws {
        let fixture = try Fixture(track: .strength)
        let day1 = fixture.day(week: 1, offset: -8, finished: true)
        let day2 = fixture.day(week: 2, offset: -1, finished: true)
        fixture.exercise(day1, logs: [(60, 4)])
        fixture.exercise(day2, logs: [(60, 5)])
        fixture.exercise(day1, name: "Row", equipment: "dumbbell", logs: [(20, 8)])
        fixture.exercise(day2, name: "Row", equipment: "dumbbell", logs: [(22, 8)])
        fixture.exercise(day2, name: "Row", equipment: "machine", logs: [(30, 8)])
        let focus = CycleDashboardMetrics.LiftFocus(name: "Row", equipment: "dumbbell")
        let metrics = CycleDashboardMetrics(program: fixture.program, now: fixture.now, focus: focus)
        XCTAssertTrue(metrics.focusLifts.contains(focus))
        let performance = try XCTUnwrap(metrics.performance)
        XCTAssertEqual(performance.name, "Row")
        XCTAssertEqual(performance.equipment, "dumbbell")
        XCTAssertEqual(performance.metric, .loadAtSameReps)
        XCTAssertEqual(performance.previousSet.weight, 20)
        XCTAssertEqual(performance.latestSet.weight, 22)
        XCTAssertEqual(performance.latestSet.reps, 8)
    }

    func testComparisonDoesNotBorrowMatchingSetsAcrossCycles() throws {
        let old = try Fixture(track: .strength)
        let current = try Fixture(track: .strength)
        let previousCycle = old.day(week: 1, offset: -15, finished: true)
        let sameLiftThisCycle = current.day(week: 1, offset: -8, finished: true)
        old.exercise(previousCycle, logs: [(50, 4)])
        current.exercise(sameLiftThisCycle, logs: [(50, 5)])
        let mixedHistory = previousCycle.exercises + sameLiftThisCycle.exercises
        XCTAssertNil(CycleDashboardMetrics.latestComparison(in: mixedHistory))

        let next = current.day(week: 2, offset: -1, finished: true)
        current.exercise(next, logs: [(50, 6)])
        let result = try XCTUnwrap(CycleDashboardMetrics.latestComparison(in: mixedHistory + next.exercises))
        XCTAssertEqual(result.previousSet.date, sameLiftThisCycle.finishedAt)
        XCTAssertEqual(result.latestSet.date, next.finishedAt)
    }

    func testHypertrophyComparesLoadAtSharedRepsWhenTheWeightChanges() throws {
        let fixture = try Fixture(track: .hypertrophy)
        fixture.exercise(fixture.day(week: 1, offset: -8, finished: true), logs: [(25, 10), (27.5, 8)])
        fixture.exercise(fixture.day(week: 2, offset: -1, finished: true), logs: [(30, 10), (32.5, 8)])
        let performance = try XCTUnwrap(fixture.metrics.performance)
        XCTAssertEqual(performance.metric, .loadAtSameReps)
        XCTAssertEqual(performance.sharedReps, 10)
        XCTAssertEqual(performance.previousValue, 25)
        XCTAssertEqual(performance.latestValue, 30)
    }

    func testUnweightedBodyweightRemainsDistinctFromLoadedRepsAndEquipmentSwaps() throws {
        let fixture = try Fixture(track: .strength)
        let day = fixture.day(week: 1, offset: -15, finished: true)
        fixture.exercise(day, name: "Pull-Up", equipment: "bodyweight", logs: [(nil, 6), (10, 2)])
        let later = fixture.day(week: 2, offset: -8, finished: true)
        fixture.exercise(later, name: "Pull-Up", equipment: "machine", logs: [(10, 9)])
        XCTAssertNil(fixture.metrics.performance)

        let final = fixture.day(week: 3, offset: -1, finished: true)
        fixture.exercise(final, name: "Pull-Up", equipment: "bodyweight", logs: [(0, 8), (5, 5)])
        let performance = try XCTUnwrap(fixture.metrics.performance)
        XCTAssertEqual(performance.metric, .repsAtSameLoad)
        XCTAssertEqual(performance.previousValue, 6)
        XCTAssertEqual(performance.latestValue, 8)
        XCTAssertNil(performance.sharedWeight)
    }

    @MainActor
    private final class Fixture {
        let store: ModelContainer
        let program: Program
        let now = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
            .addingTimeInterval(43_200)

        init(track: TrainingTrack) throws {
            store = try ModelContainer(for: Program.self, DayPlan.self, DayExercise.self, ExerciseTemplate.self,
                                       ExerciseLog.self, Conditioning.self, ProgressionRule.self, PhaseState.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            program = Program(name: track.title, startDate: now.addingTimeInterval(-30 * 86400), totalWeeks: 13)
            program.trackCode = track.rawValue
            program.deloadWeek = 13
            store.mainContext.insert(program)
        }

        var metrics: CycleDashboardMetrics { CycleDashboardMetrics(program: program, now: now) }

        func day(week: Int, slot: Int = 1, offset: Int, finished: Bool = false) -> DayPlan {
            let day = DayPlan(program: program, weekIdx: week, dayIdx: slot)
            day.date = Calendar.current.date(byAdding: .day, value: offset, to: now)
            if finished { day.finishedAt = min(day.date ?? now, now) }
            store.mainContext.insert(day)
            if !program.days.contains(where: { $0 === day }) { program.days.append(day) }
            return day
        }

        func exercise(_ day: DayPlan, name: String = "Bench Press", equipment: String = "barbell",
                      logs: [(Double?, Int)] = [], rir: Double? = nil, maxReps: Int = 10) {
            let template = ExerciseTemplate(name: name, muscleGroup: "upper", equipment: equipment,
                                            defaultSets: 2, repMin: 5, repMax: maxReps, restSec: 120)
            let exercise = DayExercise(day: day, template: template, targetWeight: nil,
                                       targetRepsMin: 5, targetRepsMax: maxReps, sets: 2, orderIdx: 0,
                                       phase: program.track?.phase ?? "HYP")
            store.mainContext.insert(exercise)
            if !day.exercises.contains(where: { $0 === exercise }) { day.exercises.append(exercise) }
            for (index, value) in logs.enumerated() {
                let log = ExerciseLog(dayExercise: exercise, setIdx: index + 1, actualWeight: value.0,
                                      reps: value.1, rir: rir, timestamp: day.finishedAt ?? now)
                store.mainContext.insert(log)
                if !exercise.logs.contains(where: { $0 === log }) { exercise.logs.append(log) }
            }
        }
    }
}
