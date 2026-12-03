import SwiftUI

struct RestTimer: View {
    @Environment(\.coachAppearance) private var appearance
    @Environment(\.coachStyle) private var style
    @Environment(\.dynamicTypeSize) private var typeSize
    let deadline: Date
    var suggestion = false
    let onExtend: () -> Void
    let onEnd: () -> Void

    private var isNordic: Bool { appearance == .nordicClub }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let remaining = Int(ceil(max(0, deadline.timeIntervalSince(timeline.date))))
            Group {
                if remaining > 0 {
                    if typeSize.isAccessibilitySize {
                        stackedRest(remaining)
                    } else {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                countdown(remaining).fixedSize()
                                Spacer(minLength: 0)
                                actions(stacked: isNordic).fixedSize(horizontal: true, vertical: false)
                            }
                            stackedRest(remaining)
                        }
                    }
                } else {
                    Label("Rest complete", systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(style.accent)
                        .padding(.vertical, 5)
                }
            }
            .padding(.horizontal, isNordic ? 12 : 0)
            .padding(.vertical, isNordic ? 8 : 0)
            .frame(maxWidth: .infinity)
            .background(isNordic ? style.surface : Color.clear, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                if isNordic {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(style.stroke)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, typeSize.isAccessibilitySize ? 0 : 18)
            .padding(.vertical, isNordic && !typeSize.isAccessibilitySize ? 5 : 0)
            .frame(maxWidth: 656)
            .frame(maxWidth: .infinity)
            .background {
                if !typeSize.isAccessibilitySize { Color.clear.coachBar() }
            }
        }
    }

    private func stackedRest(_ remaining: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            countdown(remaining)
            actions(stacked: true)
        }
    }

    private func countdown(_ remaining: Int) -> some View {
        let time = "\(remaining / 60):\(String(format: "%02d", remaining % 60))"
        return Group {
            if isNordic {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Rest", systemImage: "timer")
                        .font(.subheadline.weight(.semibold))
                    Text(time).font(.largeTitle.bold()).monospacedDigit()
                }
                .foregroundStyle(style.text)
            } else {
                Label(time, systemImage: "timer")
                    .monospacedDigit().font(.headline)
                    .foregroundStyle(style.accent)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rest timer")
        .accessibilityValue("\(remaining) seconds remaining")
        .accessibilityIdentifier("restCountdown")
    }

    private func actions(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 5)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            restAction(suggestion ? "Suggested +30 sec" : "+30 sec", stretches: stacked, action: onExtend)
                .accessibilityLabel(suggestion ? "Suggested: add 30 seconds" : "Add 30 seconds")
            restAction("End rest", stretches: stacked, action: onEnd)
        }
    }

    private func restAction(_ title: LocalizedStringKey, stretches: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, isNordic ? 12 : 0)
                .padding(.vertical, 6)
                .frame(maxWidth: stretches ? .infinity : nil, minHeight: 48)
                .foregroundStyle(isNordic ? style.text : style.accent)
                .overlay {
                    if isNordic {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(style.muted.opacity(0.55))
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
