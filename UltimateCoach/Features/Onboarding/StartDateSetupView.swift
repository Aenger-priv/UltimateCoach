import SwiftUI
import SwiftData

struct StartDateSetupView: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let previous: Program?
    @State private var selectedTrack: TrainingTrack
    @State private var selectedDate: Date
    @State private var changeDate = false
    @State private var errorMessage: String?

    init(previous: Program? = nil) {
        self.previous = previous
        let recommended = (previous?.track ?? .hypertrophy).alternate
        _selectedTrack = State(initialValue: previous == nil ? .hypertrophy : recommended)
        _selectedDate = State(initialValue: max(Date(), Self.earliestStart(after: previous)))
    }

    private var minimumDate: Date {
        Self.earliestStart(after: previous)
    }

    private var startDate: Date { changeDate ? selectedDate : max(Date(), minimumDate) }

    private static func earliestStart(after previous: Program?) -> Date {
        guard let previous else { return .distantPast }
        if let archivedAt = previous.archivedAt { return Calendar.current.startOfDay(for: archivedAt) }
        return previous.nextStartDate()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Image(systemName: "dumbbell.fill")
                        .font(.largeTitle.weight(.semibold)).foregroundStyle(style.accent)
                        .accessibilityHidden(true)
                    Text(previous == nil ? "Choose your training track" : "Choose your next track")
                        .font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text("12 training weeks · 4 sessions per week · 1 lighter week")
                        .font(.subheadline).foregroundStyle(style.muted)
                    if let previous {
                        Text(previous.isArchived
                             ? "Your new cycle starts at Week 1. Earlier workouts stay in Progress."
                             : "The usual next track is \((previous.track ?? .hypertrophy).alternate.title). You can choose either.")
                            .foregroundStyle(style.muted)
                    }
                    ForEach(TrainingTrack.allCases) { track in
                        trackCard(track)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Pick a different start date", isOn: $changeDate)
                            .fixedSize(horizontal: false, vertical: true)
                        if changeDate {
                            DatePicker("Start date", selection: $selectedDate, in: minimumDate..., displayedComponents: .date)
                        } else {
                            Text("Starts \(startDate.formatted(date: .complete, time: .omitted))")
                                .font(.subheadline.weight(.semibold))
                        }
                        if let schedule = try? SeedData.firstWeekSchedule(for: selectedTrack, starting: startDate) {
                            DisclosureGroup("First week schedule") {
                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(schedule) { session in
                                        Text("\(session.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())) · \(session.exerciseCount) lifting exercises")
                                            .font(.subheadline)
                                            .foregroundStyle(style.muted)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .padding(.top, 8)
                            }
                        }
                        Text("Open your first workout to review and adjust the suggested starting loads.")
                            .font(.subheadline).foregroundStyle(style.muted)
                    }
                    .coachCard()
                    Button("Start \(selectedTrack.title) cycle",
                           systemImage: "arrow.right") { createCycle() }
                        .buttonStyle(CoachActionStyle())
                        .accessibilityHint("Starts \(startDate.formatted(date: .complete, time: .omitted))")
                        .accessibilityIdentifier("createCycle")
                    if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
                }
                .coachPage()
            }
            .coachBackground()
            .toolbar {
                if previous != nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
        }
    }

    private func trackCard(_ track: TrainingTrack) -> some View {
        let selected = track == selectedTrack
        return Button {
            selectedTrack = track
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(track.title).font(.headline)
                    Text(track.summary).font(.subheadline).foregroundStyle(style.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? style.accent : style.muted)
                    .accessibilityHidden(true)
            }
            .coachCard()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(track.title)
        .accessibilityHint(track.summary)
        .accessibilityIdentifier("track_\(track.rawValue)")
    }

    private func createCycle() {
        errorMessage = nil
        do {
            try SeedData.startCycle(selectedTrack, starts: startDate, context: context)
            if previous != nil { dismiss() }
        } catch { errorMessage = error.localizedDescription }
    }
}
