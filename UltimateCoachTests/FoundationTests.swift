import XCTest
import SwiftData
@testable import UltimateCoach

@MainActor
final class FoundationTests: XCTestCase {
    private func container() throws -> ModelContainer {
        try ModelContainer(for: Program.self, DayPlan.self, ExerciseTemplate.self, DayExercise.self,
            ExerciseLog.self, ProgressionRule.self, PhaseState.self, Conditioning.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func testPoundsRoundTripPreservesKilograms() {
        let displayed = WeightUnit.display(60, useKilograms: false)
        XCTAssertEqual(displayed, 132.277, accuracy: 0.001)
        XCTAssertEqual(WeightUnit.kilograms(displayed, useKilograms: false), 60, accuracy: 0.00001)
    }

    func testSetReadbackKeepsDisplayedUnitsAndDistinguishesBodyweightFromMissingWeight() {
        let english = Locale(identifier: "en_US")
        let norwegian = Locale(identifier: "nb_NO")
        let pounds = WeightUnit.display(50, useKilograms: false)
        XCTAssertEqual(WorkoutSetReadback.format(displayWeight: pounds, reps: 4, useKilograms: false,
                                                 bodyweight: false, locale: english), "110.231 lb × 4 reps")
        XCTAssertEqual(WorkoutSetReadback.format(displayWeight: 52.5, reps: 1, useKilograms: true,
                                                 bodyweight: false, locale: norwegian), "52,5 kg × 1 rep")
        XCTAssertEqual(WorkoutSetReadback.format(displayWeight: 0, reps: 6, useKilograms: true,
                                                 bodyweight: true, locale: english), "Bodyweight · 6 reps")
        XCTAssertEqual(WorkoutSetReadback.format(displayWeight: nil, reps: 6, useKilograms: true,
                                                 bodyweight: false, locale: english), "6 reps · no weight recorded")
    }

    func testIncompleteOrLighterWorkDoesNotIncreaseTarget() {
        let target = Target(weight: 60, repMin: 8, repMax: 12, sets: 3, phase: "HYP")
        let rule = Rule(equipment: "barbell", barbellInc: 2.5, dbInc: 2, deloadPct: 0.1, missLimit: 3)
        for logs in [[], [SetLog(weight: 60, reps: 12, rir: 2)], Array(repeating: SetLog(weight: 20, reps: 12, rir: 2), count: 3)] {
            let work = LiftExposure(target: target, logs: logs, reserve: 2)
            XCTAssertEqual(LiftRecommendation.assess(work, previous: [work], rule: rule).target, target)
        }
    }

    func testFailedRowingDoesNotProgress() {
        XCTAssertEqual(nextRowingPrescription(previous: "Zone2 26-30m", success: false), "Zone2 26-30m")
    }

    func testSeedIsIdempotentAndUsesSelectedStartDate() async throws {
        let store = try container()
        let date = Calendar.current.startOfDay(for: Date())
        try await SeedData.seedIfNeeded(context: store.mainContext, overrideStartDate: date)
        try await SeedData.seedIfNeeded(context: store.mainContext, overrideStartDate: .distantPast)
        let programs = try store.mainContext.fetch(FetchDescriptor<Program>())
        XCTAssertEqual(programs.count, 1)
        XCTAssertEqual(programs[0].startDate, date)
        XCTAssertEqual(programs[0].days.count, 48)
        XCTAssertEqual(try store.mainContext.fetchCount(FetchDescriptor<DayExercise>()), 228)
    }

    func testLoggingUpdatesCorrectDayAndPreventsExtraSets() async throws {
        let store = try container()
        let context = store.mainContext
        try await SeedData.seedIfNeeded(context: context)
        let days = try context.fetch(FetchDescriptor<DayPlan>())
        let day = try XCTUnwrap(days.first { $0.weekIdx == 1 && $0.dayIdx == 2 })
        let squat = try XCTUnwrap(day.exercises.first { $0.template.name == "Back Squat" })
        let nextDay = try XCTUnwrap(days.first { $0.weekIdx == 2 && $0.dayIdx == 2 })
        let nextSquat = try XCTUnwrap(nextDay.exercises.first { $0.template === squat.template })
        try WorkoutSession.start(day, context: context)
        for index in 0..<squat.sets {
            let next = try WorkoutLogging.saveSet(exercise: squat, kilograms: 80, reps: 10, rir: 2,
                barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
            if index < squat.sets - 1 { XCTAssertNil(next) }
        }
        XCTAssertEqual(squat.logs.count, 4)
        XCTAssertEqual(nextSquat.targetWeight, 80)
        XCTAssertEqual(nextSquat.targetNote, LiftRecommendation.Reason.confirmTopSets.guidance)
        XCTAssertThrowsError(try WorkoutLogging.saveSet(exercise: squat, kilograms: 80, reps: 10, rir: 2,
            barbellIncrement: 2.5, dumbbellIncrement: 2, context: context))
        XCTAssertEqual(squat.logs.count, 4)
    }

    func testUndoLastSetRestoresTheNextWeightAndPriorRestDeadline() throws {
        let store = try container()
        let context = store.mainContext
        let program = try SeedData.startCycle(.hypertrophy, starts: .now, context: context)
        let first = try XCTUnwrap(program.days.first { $0.weekIdx == 1 && $0.dayIdx == 1 }?
            .exercises.first { $0.template.name == "Bench Press" })
        try WorkoutSession.start(first.day, context: context)
        for _ in 0..<first.sets {
            try WorkoutLogging.saveSet(exercise: first, kilograms: 50, reps: 12, rir: 2,
                barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        }
        try WorkoutSession.finish(first.day, context: context)
        let exercise = try XCTUnwrap(program.days.first { $0.weekIdx == 2 && $0.dayIdx == 1 }?
            .exercises.first { $0.template.name == "Bench Press" })
        let next = try XCTUnwrap(program.days.first { $0.weekIdx == 3 && $0.dayIdx == 1 }?
            .exercises.first { $0.template === exercise.template })
        let deload = try XCTUnwrap(program.days.first { $0.isDeload && $0.dayIdx == 1 }?
            .exercises.first { $0.template === exercise.template })
        let originalDeloadLoad = deload.targetWeight
        try WorkoutSession.start(exercise.day, context: context)
        for _ in 0..<(exercise.sets - 1) {
            try WorkoutLogging.saveSet(exercise: exercise, kilograms: 50, reps: 12, rir: 2,
                barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        }
        let rest = try XCTUnwrap(exercise.day.restUntil)
        try WorkoutSession.extendRest(exercise.day, context: context)
        let longerRest = rest.addingTimeInterval(30)
        XCTAssertEqual(exercise.day.restUntil, longerRest)
        let last = try WorkoutLogging.logSet(exercise: exercise, kilograms: 50, reps: 12, rir: 2,
            barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        XCTAssertEqual(next.targetWeight, 52.5)
        XCTAssertEqual(WorkoutLogging.changedTargets(after: exercise.day).map(\.targetWeight), [52.5])
        try WorkoutLogging.undo(last, context: context)
        XCTAssertEqual(exercise.logs.count, exercise.sets - 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExerciseLog>()), first.sets + exercise.sets - 1)
        XCTAssertEqual(exercise.day.restUntil, longerRest)
        XCTAssertEqual(next.targetWeight, 50)
        XCTAssertNil(next.targetNote)
        XCTAssertEqual(deload.targetWeight, originalDeloadLoad)
        XCTAssertTrue(WorkoutLogging.changedTargets(after: exercise.day).isEmpty)
        XCTAssertThrowsError(try WorkoutLogging.undo(last, context: context))
        try WorkoutSession.endRest(exercise.day, context: context)
        XCTAssertNil(exercise.day.restUntil)
    }

    func testCorrectingFirstConfirmationAfterSecondWorkoutOnlyRecalculatesUpcomingLoad() throws {
        let store = try container()
        let context = store.mainContext
        let program = try SeedData.startCycle(.strength, starts: .now, context: context)
        let bench = program.days.filter { $0.dayIdx == 1 && !$0.isDeload }.sorted { $0.weekIdx < $1.weekIdx }
            .compactMap { day in day.exercises.first { $0.template.name == "Bench Press" } }
        for exercise in bench.prefix(2) {
            try WorkoutSession.start(exercise.day, context: context)
            for _ in 0..<exercise.sets {
                try WorkoutLogging.saveSet(exercise: exercise, kilograms: 50, reps: 5, rir: 2,
                    barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
            }
            try WorkoutSession.finish(exercise.day, context: context)
        }
        XCTAssertEqual(bench[2].targetWeight, 52.5)
        let edited = try XCTUnwrap(bench[0].logs.first)
        try WorkoutLogging.editSet(edited, kilograms: 50, reps: 4, rir: 2,
            barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        XCTAssertEqual(bench[1].targetWeight, 50)
        XCTAssertEqual(bench[2].targetWeight, 50)
        XCTAssertEqual(bench[2].targetNote, LiftRecommendation.Reason.confirmTopSets.guidance)
    }

    func testMissingAWeekDoesNotRestoreAHeavierExampleLoad() throws {
        let store = try container()
        let context = store.mainContext
        let program = try SeedData.startCycle(.strength, starts: .now, context: context)
        let benches = program.days.filter { $0.dayIdx == 1 && !$0.isDeload }.sorted { $0.weekIdx < $1.weekIdx }
            .compactMap { $0.exercises.first { $0.template.name == "Bench Press" } }
        let first = try XCTUnwrap(benches.first)
        try WorkoutSession.setPlannedLoad(first, kilograms: 25, context: context)
        try WorkoutSession.setPlannedLoad(benches[3], kilograms: 35, context: context)
        try WorkoutSession.start(first.day, context: context)
        for _ in 0..<first.sets {
            try WorkoutLogging.saveSet(exercise: first, kilograms: 25, reps: 4, rir: 2,
                                       barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        }
        try WorkoutSession.finish(first.day, context: context)
        try WorkoutSession.skip(benches[1].day, context: context)
        XCTAssertEqual(benches[2].targetWeight, 25)
        XCTAssertEqual(benches[3].targetWeight, 35)
    }

    func testExerciseSwapKeepsOneOffLogsSeparateAndUpdatesOnlyTheSelectedFutureSlot() throws {
        let store = try container()
        let context = store.mainContext
        let program = try SeedData.startCycle(.strength, starts: .now, context: context)
        func bench(week: Int, slot: Int) throws -> DayExercise {
            let day = try XCTUnwrap(program.days.first { $0.weekIdx == week && $0.dayIdx == slot })
            return try XCTUnwrap(day.exercises.first { $0.template.name == "Bench Press" })
        }
        let first = try bench(week: 1, slot: 1)
        let next = try bench(week: 2, slot: 1)
        let differentSlot = try bench(week: 2, slot: 4)
        let originalRest = first.restSeconds
        let oneOff = ExerciseSubstitution.Choice("Push-Up", "bodyweight")
        try ExerciseSubstitution.swap(first, to: oneOff, weight: nil, includeUpcoming: false, context: context)
        XCTAssertEqual(first.restSeconds, originalRest)
        XCTAssertEqual(first.template.name, "Push-Up")
        XCTAssertEqual(next.template.name, "Bench Press")
        try WorkoutSession.start(first.day, context: context)
        try WorkoutLogging.saveSet(exercise: first, kilograms: 0, reps: 12, rir: nil,
            barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        XCTAssertTrue(ExerciseSubstitution.choices(for: first).isEmpty)
        try WorkoutSession.finish(first.day, context: context)
        XCTAssertNil(try WorkoutLogging.previousSet(for: next, context: context))

        try ExerciseSubstitution.swap(next, to: oneOff, weight: nil, includeUpcoming: true, context: context)
        XCTAssertEqual(differentSlot.template.name, "Bench Press")
        XCTAssertEqual(program.days.first { $0.dayIdx == 1 && $0.weekIdx == 3 }?
            .exercises.first { $0.orderIdx == next.orderIdx }?.template.name, "Push-Up")
        XCTAssertEqual(try WorkoutLogging.previousSet(for: next, context: context)?.reps, 12)
        let backup = try ExportImport.validatedProgram(ExportImport.exportJSON(context: context))
        XCTAssertEqual(backup.days.first?.exercises.first?.templateName, "Push-Up")
        XCTAssertEqual(backup.days.first?.exercises.first?.logs.first?.reps, 12)
    }

    func testSchedulePreviewMatchesWriteWhileKeepingMissedAndActiveDays() throws {
        let store = try container()
        let context = store.mainContext
        let calendar = Calendar.current
        let now = calendar.startOfDay(for: .now)
        let start = try XCTUnwrap(calendar.date(byAdding: .day, value: -2, to: now))
        let program = try SeedData.startCycle(.hypertrophy, starts: start, context: context)
        let missed = try XCTUnwrap(program.days.first { $0.weekIdx == 1 && $0.dayIdx == 1 })
        let active = try XCTUnwrap(program.days.first { $0.weekIdx == 1 && $0.dayIdx == 2 })
        let activeDate = try XCTUnwrap(active.date)
        try WorkoutSession.start(active, context: context)
        let newStart = try XCTUnwrap(calendar.date(byAdding: .day, value: 3, to: start))
        let preview = try WorkoutSession.upcomingShift(program, to: newStart, now: now)
        XCTAssertFalse(preview.isEmpty)
        XCTAssertTrue(preview.allSatisfy { $0.day.date == $0.oldDate })
        try WorkoutSession.shiftUpcoming(program, to: newStart, context: context, now: now)
        XCTAssertTrue(preview.allSatisfy { $0.day.date == $0.newDate })
        XCTAssertEqual(missed.date, start)
        XCTAssertEqual(active.date, activeDate)
    }

    func testBackupRoundTripPreservesGraphAndInvalidImportPreservesData() async throws {
        let store = try container()
        let context = store.mainContext
        try await SeedData.seedIfNeeded(context: context)
        let exercise = try XCTUnwrap(context.fetch(FetchDescriptor<DayExercise>()).first)
        try WorkoutSession.start(exercise.day, context: context)
        let cardio = try XCTUnwrap(exercise.day.conditioning)
        try WorkoutSession.recordConditioning(cardio, minutes: 18, meters: 3500, context: context)
        try WorkoutLogging.saveSet(exercise: exercise, kilograms: 20, reps: 8, rir: 2,
            barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        try WorkoutSession.finish(exercise.day, context: context)
        let data = try ExportImport.exportJSON(context: context)
        XCTAssertThrowsError(try ExportImport.importJSON(Data("{}".utf8), context: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExerciseLog>()), 1)
        try ExportImport.importJSON(data, context: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Program>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<DayPlan>()), 48)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<DayExercise>()), 228)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExerciseLog>()), 1)
        let restoredDay = try XCTUnwrap(context.fetch(FetchDescriptor<DayPlan>()).first { $0.status == .finished })
        XCTAssertEqual(restoredDay.conditioning?.loggedMinutes, 18)
        XCTAssertEqual(restoredDay.conditioning?.loggedMeters, 3500)
        let restored = try ExportImport.exportJSON(context: context)
        XCTAssertEqual(try JSONSerialization.jsonObject(with: restored) as? NSDictionary,
                       try JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    func testLegacyBackupImportsAndFutureVersionDoesNotReplaceData() async throws {
        let store = try container()
        let context = store.mainContext
        try await SeedData.seedIfNeeded(context: context)
        let data = try ExportImport.exportJSON(context: context)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "formatVersion")
        try ExportImport.importJSON(JSONSerialization.data(withJSONObject: json), context: context)
        json["formatVersion"] = 999
        XCTAssertThrowsError(try ExportImport.importJSON(JSONSerialization.data(withJSONObject: json), context: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<DayPlan>()), 48)
    }

    func testSessionRulesProtectActiveAndLoggedWorkouts() async throws {
        let store = try container()
        let context = store.mainContext
        try await SeedData.seedIfNeeded(context: context)
        let days = try context.fetch(FetchDescriptor<DayPlan>(sortBy: [SortDescriptor(\.date)]))
        let first = try XCTUnwrap(days.first)
        let second = try XCTUnwrap(days.dropFirst().first)
        let date = try XCTUnwrap(first.date)
        let secondDate = try XCTUnwrap(second.date)
        XCTAssertThrowsError(try WorkoutSession.reschedule(second, to: date, context: context))
        XCTAssertEqual(second.date, secondDate)
        try WorkoutSession.start(first, context: context)
        XCTAssertThrowsError(try WorkoutSession.start(second, context: context))
        XCTAssertThrowsError(try WorkoutSession.finish(first, context: context))
        let cardio = try XCTUnwrap(first.conditioning)
        try WorkoutSession.recordConditioning(cardio, minutes: 10, meters: nil, context: context)
        XCTAssertThrowsError(try WorkoutSession.skip(first, context: context))
        try WorkoutSession.finish(first, context: context)
        XCTAssertEqual(first.status, .finished)
        try WorkoutSession.skip(second, context: context)
        XCTAssertEqual(second.status, .skipped)
    }

    func testEarlyStartAndFinishPreserveTheScheduleAndTrainingPrescription() throws {
        let store = try container()
        let context = store.mainContext
        let started = Date(timeIntervalSince1970: 1_800_000_000)
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: started))
        let program = try SeedData.startCycle(.strength, starts: tomorrow, context: context)
        let day = try XCTUnwrap(program.days.first { $0.weekIdx == 1 && $0.dayIdx == 1 })
        let lift = try XCTUnwrap(day.exercises.first { $0.orderIdx == 0 })
        let conditioning = try XCTUnwrap(day.conditioning)
        let scheduled = try XCTUnwrap(day.date)
        XCTAssertGreaterThan(scheduled, started)
        XCTAssertEqual(lift.targetWeight, 50)
        XCTAssertEqual(lift.targetRepsMin, 3)
        XCTAssertEqual(lift.targetRepsMax, 5)
        XCTAssertEqual(lift.sets, 3)

        try WorkoutSession.start(day, context: context, now: started)
        let recorded = started.addingTimeInterval(900)
        try WorkoutSession.recordConditioning(conditioning, minutes: 15, meters: 3000, context: context, now: recorded)
        let finished = started.addingTimeInterval(960)
        try WorkoutSession.finish(day, context: context, now: finished)

        XCTAssertEqual(day.date, scheduled)
        XCTAssertEqual(day.startedAt, started)
        XCTAssertEqual(day.finishedAt, finished)
        XCTAssertEqual(day.activityDate, finished)
        XCTAssertEqual(conditioning.loggedAt, recorded)
        XCTAssertEqual(lift.targetWeight, 50)
        XCTAssertEqual(lift.targetRepsMin, 3)
        XCTAssertEqual(lift.targetRepsMax, 5)
        XCTAssertEqual(lift.sets, 3)
    }

    func testFirstWeekPreviewMatchesTheSelectedTrackWithoutCreatingACycle() throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        for track in [TrainingTrack.strength, .hypertrophy] {
            let store = try container()
            let context = store.mainContext
            let preview = try SeedData.firstWeekSchedule(for: track, starting: start)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Program>()), 0)
            XCTAssertFalse(preview.isEmpty)

            let created = try SeedData.startCycle(track, starts: start, context: context)
            let firstWeek = created.days.filter { $0.weekIdx == 1 }.sorted { $0.dayIdx < $1.dayIdx }
            XCTAssertEqual(preview.map(\.dayIdx), firstWeek.map(\.dayIdx))
            XCTAssertEqual(preview.map(\.date), firstWeek.compactMap(\.date))
            XCTAssertEqual(preview.map(\.exerciseCount), firstWeek.map { $0.exercises.count })
        }
    }

    func testLateConditioningKeepsTheWorkoutFinishAndOriginalLogDates() throws {
        let store = try container()
        let context = store.mainContext
        let started = Date(timeIntervalSince1970: 1_800_000_000)
        let program = try SeedData.startCycle(.strength, starts: started, context: context)
        let day = try XCTUnwrap(program.days.first { $0.weekIdx == 1 && $0.dayIdx == 1 })
        let lift = try XCTUnwrap(day.exercises.first { $0.orderIdx == 0 })
        let conditioning = try XCTUnwrap(day.conditioning)
        let scheduled = day.date
        XCTAssertFalse(WorkoutSession.canRecordConditioning(conditioning))
        XCTAssertThrowsError(try WorkoutSession.recordConditioning(conditioning, minutes: 15, meters: nil,
                                                                    context: context, now: started))
        XCTAssertNil(conditioning.loggedAt)

        try WorkoutSession.start(day, context: context, now: started)
        _ = try WorkoutLogging.logSet(exercise: lift, kilograms: 50, reps: 3, rir: nil,
                                      barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        let finished = started.addingTimeInterval(1000)
        try WorkoutSession.finish(day, context: context, now: finished)
        let correction = finished.addingTimeInterval(86_400)
        XCTAssertTrue(WorkoutSession.canRecordConditioning(conditioning))
        try WorkoutSession.recordConditioning(conditioning, minutes: 16, meters: 3100, context: context, now: correction)
        XCTAssertEqual(conditioning.loggedAt, finished)
        XCTAssertEqual(day.date, scheduled)
        XCTAssertEqual(day.activityDate, finished)
        XCTAssertNil(day.restUntil)

        program.archivedAt = correction
        try context.save()
        XCTAssertTrue(WorkoutSession.canRecordConditioning(conditioning))
        try WorkoutSession.recordConditioning(conditioning, minutes: 17, meters: nil,
                                              context: context, now: correction.addingTimeInterval(86_400))
        XCTAssertEqual(conditioning.loggedAt, finished)
        XCTAssertEqual(conditioning.loggedMinutes, 17)
        XCTAssertNil(conditioning.loggedMeters)
        XCTAssertEqual(day.finishedAt, finished)
        XCTAssertEqual(day.loggedSets, 1)
        XCTAssertEqual(lift.logs.first?.actualWeight, 50)
    }

    func testNextPlannedExposureReportsManualSameSlotTargetWithoutRewritingIt() throws {
        let store = try container()
        let context = store.mainContext
        let program = try SeedData.startCycle(.strength, starts: .now, context: context)
        let day = try XCTUnwrap(program.days.first { $0.weekIdx == 1 && $0.dayIdx == 1 })
        let original = try XCTUnwrap(day.exercises.first { $0.orderIdx == 0 })
        let skipped = try XCTUnwrap(program.days.first { $0.weekIdx == 2 && $0.dayIdx == 1 })
        let planned = try XCTUnwrap(program.days.first { $0.weekIdx == 3 && $0.dayIdx == 1 })
        let expected = try XCTUnwrap(planned.exercises.first { $0.orderIdx == 0 })
        try WorkoutSession.start(day, context: context)
        _ = try WorkoutLogging.logSet(exercise: original, kilograms: 50, reps: 3, rir: 2,
                                      barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        try WorkoutSession.finish(day, context: context)
        try WorkoutSession.skip(skipped, context: context)
        try WorkoutSession.setPlannedLoad(expected, kilograms: 57.5, context: context)
        let scheduled = expected.day.date
        let note = expected.targetNote
        let backup = try ExportImport.exportJSON(context: context)

        XCTAssertTrue(WorkoutLogging.nextPlannedExposure(after: original) === expected)
        XCTAssertEqual(expected.targetWeight, 57.5)
        XCTAssertEqual(expected.day.date, scheduled)
        XCTAssertEqual(expected.targetNote, note)
        XCTAssertEqual(try JSONSerialization.jsonObject(with: ExportImport.exportJSON(context: context)) as? NSDictionary,
                       try JSONSerialization.jsonObject(with: backup) as? NSDictionary)
    }

    func testManualTargetSurvivesProgressionAndBackup() async throws {
        let store = try container()
        let context = store.mainContext
        try await SeedData.seedIfNeeded(context: context)
        let exercises = try context.fetch(FetchDescriptor<DayExercise>())
        let first = try XCTUnwrap(exercises.first { $0.day.weekIdx == 1 && $0.template.name == "Bench Press" })
        let next = try XCTUnwrap(exercises.first { $0.day.weekIdx == 2 && $0.template === first.template })
        try WorkoutSession.setPlannedLoad(next, kilograms: 55, context: context)
        try WorkoutSession.start(first.day, context: context)
        for _ in 0..<first.sets {
            try WorkoutLogging.saveSet(exercise: first, kilograms: 60, reps: 12, rir: nil,
                barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        }
        XCTAssertEqual(next.targetWeight, 55)
        let data = try ExportImport.exportJSON(context: context)
        try ExportImport.importJSON(data, context: context)
        let restored = try XCTUnwrap(context.fetch(FetchDescriptor<DayExercise>()).first { $0.manualTarget == true })
        XCTAssertEqual(restored.targetWeight, 55)
        XCTAssertEqual(restored.targetNote, "You set this target.")
    }

    func testEditingCompletedSetRecalculatesUnstartedTarget() async throws {
        let store = try container()
        let context = store.mainContext
        try await SeedData.seedIfNeeded(context: context)
        let exercises = try context.fetch(FetchDescriptor<DayExercise>())
        let first = try XCTUnwrap(exercises.first { $0.day.weekIdx == 1 && $0.template.name == "Bench Press" })
        let next = try XCTUnwrap(exercises.first { $0.day.weekIdx == 2 && $0.template === first.template })
        try WorkoutSession.start(first.day, context: context)
        for _ in 0..<first.sets {
            try WorkoutLogging.saveSet(exercise: first, kilograms: 60, reps: 12, rir: 2,
                barbellIncrement: 2.5, dumbbellIncrement: 2, context: context)
        }
        XCTAssertEqual(next.targetWeight, 60)
        XCTAssertEqual(next.targetNote, LiftRecommendation.Reason.confirmTopSets.guidance)
        try WorkoutSession.finish(first.day, context: context)
        let log = try XCTUnwrap(first.logs.first)
        let timestamp = log.timestamp
        try WorkoutLogging.editSet(log, kilograms: 60, reps: 8, rir: 2, barbellIncrement: 2.5,
            dumbbellIncrement: 2, context: context)
        XCTAssertEqual(next.targetWeight, 60)
        XCTAssertEqual(next.targetNote, LiftRecommendation.Reason.buildReps.guidance)
        XCTAssertEqual(log.timestamp, timestamp)
    }
}
