import SwiftUI

struct LiftComparisonView: View {
    @Environment(\.coachStyle) private var style
    @AppStorage("units_kg") private var unitsKg = true
    let comparison: CycleDashboardMetrics.Performance

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(comparison.name).font(.headline)
            Text(comparison.summary(useKilograms: unitsKg))
                .font(.body.weight(.semibold))
                .monospacedDigit()
            Text("\(comparison.trackTitle) · \(comparison.workoutTitle)")
                .font(.subheadline).foregroundStyle(style.muted)
            Text("\(comparison.prescribedSets) sets of \(comparison.repMinimum)–\(comparison.repMaximum) reps prescribed")
                .font(.subheadline).foregroundStyle(style.muted)
            evidence("Earlier", set: comparison.previousSet, recordedSets: comparison.previousRecordedSets,
                     partial: comparison.previousWorkoutWasPartial)
            evidence("Later", set: comparison.latestSet, recordedSets: comparison.latestRecordedSets,
                     partial: comparison.latestWorkoutWasPartial)
            Text("This compares the best matching set from each workout. Compare technique and effort before interpreting a change.")
                .font(.footnote).foregroundStyle(style.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func evidence(_ title: String, set: CycleDashboardMetrics.SetEvidence, recordedSets: Int,
                          partial: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title + " · " + set.date.formatted(date: .abbreviated, time: .omitted))
                .font(.subheadline.weight(.semibold))
            Text(LiftComparisonView.setDescription(weight: set.weight, reps: set.reps,
                                                   equipment: comparison.equipment, unitsKg: unitsKg))
                .font(.subheadline)
            Text(LiftComparisonView.effortDescription(set.rir))
                .font(.footnote).foregroundStyle(style.muted)
            Text("\(recordedSets) of \(comparison.prescribedSets) sets saved for this lift")
                .font(.footnote).foregroundStyle(style.muted)
            if partial {
                Text("Workout finished early").font(.footnote).foregroundStyle(style.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    static func setDescription(weight: Double?, reps: Int, equipment: String, unitsKg: Bool) -> String {
        let bodyweight = equipment.lowercased() == "bodyweight"
        if let weight, weight > 0 {
            let load = WeightUnit.formatted(weight, useKilograms: unitsKg)
            return "\(load)\(bodyweight ? " added" : "") × \(reps) reps"
        }
        return bodyweight ? "\(reps) reps at bodyweight" : "\(reps) reps"
    }

    static func effortDescription(_ rir: Double?) -> String {
        if let rir {
            return "\(rir.formatted()) reps in reserve"
        }
        return "Effort not recorded"
    }
}

extension CycleDashboardMetrics.Performance {
    func summary(useKilograms: Bool) -> String {
        let added = equipment.lowercased() == "bodyweight" ? " added" : ""
        switch metric {
        case .loadAtSameReps:
            let previous = WeightUnit.formatted(previousValue, useKilograms: useKilograms)
            let latest = WeightUnit.formatted(latestValue, useKilograms: useKilograms)
            return "\(previous) → \(latest)\(added) for \(latestSet.reps) reps"
        case .repsAtSameLoad:
            let load = sharedWeight.map { WeightUnit.formatted($0, useKilograms: useKilograms) + added } ?? "bodyweight"
            return "\(previousSet.reps) → \(latestSet.reps) reps at \(load)"
        }
    }
}
