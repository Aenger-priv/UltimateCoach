import Foundation

enum WorkoutSetReadback {
    static func format(displayWeight: Double?, reps: Int, useKilograms: Bool, bodyweight: Bool, locale: Locale) -> String {
        let repetitions = reps == 1 ? "1 rep" : "\(reps) reps"
        if bodyweight && (displayWeight == nil || displayWeight == 0) { return "Bodyweight · \(repetitions)" }
        guard let weight = displayWeight else { return "\(repetitions) · no weight recorded" }
        let amount = weight.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...3)))
        let units = useKilograms ? "kg" : "lb"
        let load = bodyweight ? "\(amount) \(units) added" : "\(amount) \(units)"
        return "\(load) × \(repetitions)"
    }
}
