import SwiftUI
import SwiftData
import Charts

struct ExerciseTrendScreen: View {
    @Environment(\.coachStyle) private var style
    @AppStorage("units_kg") private var unitsKg = true
    @State private var metric: ExerciseTrendMetric
    @State private var selectedDate: Date?
    @State private var showsRawTrends = false
    let group: ExerciseTrendGroup

    init(group: ExerciseTrendGroup) {
        self.group = group
        _metric = State(initialValue: group.initialMetric)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(group.id.name).font(.title.bold()).accessibilityAddTraits(.isHeader)
                comparisonCard
                rawTrends
                Text("Saved sets").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                ForEach(group.sessions) { session in
                    sessionCard(session)
                }
            }
            .coachPage()
        }
        .coachBackground()
        .navigationTitle("Exercise trend")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var rawTrends: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                showsRawTrends.toggle()
            } label: {
                HStack(spacing: 12) {
                    Text("Raw logged trends").font(.headline)
                    Spacer(minLength: 0)
                    Image(systemName: showsRawTrends ? "chevron.up" : "chevron.down")
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(style.accent)
            .accessibilityValue(showsRawTrends ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("rawTrendDisclosure")
            if showsRawTrends { trendContent.padding(.top, 12) }
        }
        .coachCard()
    }

    private var comparisonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Latest comparable sets").font(.headline).accessibilityAddTraits(.isHeader)
            if let comparison = group.latestComparison {
                LiftComparisonView(comparison: comparison)
            } else {
                Text("Finish two sessions in the same cycle, workout slot, and prescription with a matching load or rep count. Deloads are excluded.")
                    .font(.subheadline).foregroundStyle(style.muted)
            }
        }
        .coachCard()
    }

    private var trendContent: some View {
        let points = group.points(for: metric)
        return VStack(alignment: .leading, spacing: 12) {
            Menu {
                Picker("Trend metric", selection: $metric) {
                    ForEach(group.metrics) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
            } label: {
                Label(metric.title, systemImage: "chevron.up.chevron.down")
                    .font(.headline)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityLabel("Trend metric")
            .accessibilityValue(metric.title)
            .accessibilityIdentifier("exerciseTrendMetric")
            .onChange(of: metric) { selectedDate = nil }

            Text(metric.description).font(.subheadline).foregroundStyle(style.muted)
            Text("Raw points can mix workout slots, tracks, effort, and incomplete workouts.")
                .font(.footnote).foregroundStyle(style.muted)
            if let point = nearestPoint(in: points) ?? points.last {
                pointSummary(point, isSelected: selectedDate != nil)
            }
            if points.count >= 2 {
                trendChart(points)
                Text("Select a point to review its set.").font(.footnote).foregroundStyle(style.muted)
            }
            if points.count == 1 {
                Text("Log another qualifying workout to see a trend.")
                    .font(.subheadline).foregroundStyle(style.muted)
            } else if points.isEmpty {
                Text("No qualifying sets yet.").font(.subheadline).foregroundStyle(style.muted)
            }
            Text("Charts exclude deload workouts. You can review those sets below.")
                .font(.footnote).foregroundStyle(style.muted)
        }
    }

    private func pointSummary(_ point: ExerciseTrendGroup.Point, isSelected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(isSelected ? "Selected" : "Latest") · \(display(point.value))").font(.headline)
                .accessibilityIdentifier("latestTrendValue")
            Text(point.date.formatted(date: .abbreviated, time: .omitted) + " · " + point.session.sessionSubtitle)
            Text(setSummary(point.log))
            Text(LiftComparisonView.effortDescription(point.log.rir))
        }
        .font(.subheadline).foregroundStyle(style.muted)
    }

    private func nearestPoint(in points: [ExerciseTrendGroup.Point]) -> ExerciseTrendGroup.Point? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    private func trendChart(_ points: [ExerciseTrendGroup.Point]) -> some View {
        let unit = metric.isWeight ? (unitsKg ? "kg" : "lb") : "reps"
        let selected = nearestPoint(in: points)?.id
        return Chart(points) { point in
            PointMark(x: .value("Workout date", point.date),
                      y: .value(metric.title, plottedValue(point.value)))
                .foregroundStyle(style.accent)
                .symbolSize(point.id == selected ? 100 : 48)
                .accessibilityLabel(point.date.formatted(date: .abbreviated, time: .omitted) + " · "
                                    + point.session.sessionSubtitle)
                .accessibilityValue(display(point.value) + " · " + setSummary(point.log) + " · "
                                    + LiftComparisonView.effortDescription(point.log.rir))
        }
        .chartXSelection(value: $selectedDate)
        .chartXScale(domain: dateDomain(points))
        .chartYScale(domain: valueDomain(points))
        .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) }
        .chartYAxisLabel(unit, position: .topLeading)
        .accessibilityLabel(metric.title)
        .accessibilityIdentifier("rawTrendChart")
        .frame(height: 205)
    }

    private func dateDomain(_ points: [ExerciseTrendGroup.Point]) -> ClosedRange<Date> {
        guard let first = points.first?.date, let last = points.last?.date else { return .distantPast ... .now }
        let padding = max(3600, last.timeIntervalSince(first) * 0.04)
        return first.addingTimeInterval(-padding) ... last.addingTimeInterval(padding)
    }

    private func valueDomain(_ points: [ExerciseTrendGroup.Point]) -> ClosedRange<Double> {
        let values = points.map { plottedValue($0.value) }
        let high = values.max() ?? 1
        let low = values.min() ?? 0
        let padding = max(metric.isWeight ? 2 : 1, (high - low) * 0.2, high * 0.08)
        return max(0, low - padding) ... (high + padding)
    }

    private func sessionCard(_ session: ExerciseTrendGroup.Session) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if let date = session.lastSetAt {
                Text(date.formatted(date: .abbreviated, time: .omitted)).font(.headline)
            }
            Text(session.sessionSubtitle).font(.subheadline).foregroundStyle(style.muted)
            ForEach(session.exercises) { exercise in
                ForEach(exercise.logs.sorted { $0.setIdx < $1.setIdx }) { log in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Set \(log.setIdx) · " + setSummary(log))
                        if let reserve = log.rir {
                            Text("\(reserve.formatted()) reps in reserve").font(.footnote)
                        }
                    }
                    .foregroundStyle(style.muted)
                }
            }
        }
        .coachCard()
    }

    private func setSummary(_ log: ExerciseLog) -> String {
        LiftComparisonView.setDescription(weight: log.actualWeight, reps: log.reps,
                                          equipment: group.id.equipment, unitsKg: unitsKg)
    }

    private func display(_ value: Double) -> String {
        metric.isWeight ? WeightUnit.formatted(value, useKilograms: unitsKg) : "\(Int(value)) reps"
    }

    private func plottedValue(_ value: Double) -> Double {
        metric.isWeight ? WeightUnit.display(value, useKilograms: unitsKg) : value
    }
}

private extension ExerciseTrendGroup.Session {
    var sessionSubtitle: String {
        let track = day.program.track?.title ?? "Original program"
        let deload = day.isDeload ? " · Deload" : ""
        return "\(track) · \(day.workoutTitle)\(deload) · \(day.progressStatus)"
    }
}
