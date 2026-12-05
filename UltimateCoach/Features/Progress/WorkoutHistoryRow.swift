import SwiftUI

struct WorkoutHistoryRow: View {
    @Environment(\.coachStyle) private var style
    let day: DayPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(day.isDeload ? "Deload · \(day.workoutTitle)" : "Week \(day.weekIdx) · \(day.workoutTitle)")
                .font(.headline)
            Text((day.program.track?.title ?? "Original program") + " · " + day.progressStatus)
                .font(.subheadline).foregroundStyle(style.muted)
            if let date = day.lastLoggedResultDate {
                Text("Last logged " + date.formatted(date: .abbreviated, time: .omitted))
            } else if let date = day.finishedAt {
                Text("Finished " + date.formatted(date: .abbreviated, time: .omitted))
            }
            if day.loggedSets > 0 {
                Text(day.loggedSets == 1 ? "1 set saved" : "\(day.loggedSets) sets saved")
                    .font(.subheadline).foregroundStyle(style.muted)
            }
            if let minutes = day.conditioning?.loggedMinutes {
                let meters = day.conditioning?.loggedMeters.map { " · \($0.formatted()) m" } ?? ""
                Text("Conditioning · \(minutes) min" + meters)
                    .font(.subheadline).foregroundStyle(style.muted)
            }
        }
        .padding(.vertical, 5)
    }
}

extension DayPlan {
    var lastLoggedResultDate: Date? {
        [latestLoggedSet?.timestamp, conditioning?.loggedAt].compactMap { $0 }.max()
    }

    var progressActivityDate: Date? { lastLoggedResultDate ?? finishedAt }

    var progressStatus: String {
        switch status {
        case .inProgress: "In progress"
        case .finished: hasRemainingWork ? "Finished early" : "Finished"
        case .planned, .skipped: "Saved activity"
        }
    }
}
