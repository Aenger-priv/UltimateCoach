import SwiftUI

struct CoachStyle {
    let background: Color
    let surface: Color
    let accent: Color
    let ink: Color
    let text: Color
    let muted: Color
    let stroke: Color

    static let classic = CoachStyle(
        background: Color(red: 0.055, green: 0.064, blue: 0.071),
        surface: Color(red: 0.103, green: 0.117, blue: 0.126),
        accent: Color(red: 0.77, green: 0.97, blue: 0.39),
        ink: Color(red: 0.09, green: 0.13, blue: 0.05),
        text: .primary,
        muted: Color(red: 0.68, green: 0.73, blue: 0.75),
        stroke: Color.white.opacity(0.10)
    )

    static let nordicClub = CoachStyle(
        background: Color(red: 14 / 255, green: 23 / 255, blue: 31 / 255),
        surface: Color(red: 24 / 255, green: 41 / 255, blue: 53 / 255),
        accent: Color(red: 255 / 255, green: 125 / 255, blue: 112 / 255),
        ink: Color(red: 23 / 255, green: 15 / 255, blue: 16 / 255),
        text: Color(red: 246 / 255, green: 237 / 255, blue: 224 / 255),
        muted: Color(red: 181 / 255, green: 193 / 255, blue: 197 / 255),
        stroke: Color(red: 151 / 255, green: 174 / 255, blue: 193 / 255).opacity(0.26)
    )
}

struct CoachCard: ViewModifier {
    @Environment(\.coachStyle) private var style
    var showsArtwork = false

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if showsArtwork { NordicWorkoutArtwork() }
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
        }
        .background(style.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20).strokeBorder(style.stroke)
                .allowsHitTesting(false)
        }
    }
}

struct CoachActionStyle: ButtonStyle {
    var primary = true
    @Environment(\.coachStyle) private var style
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(primary ? style.ink : style.text)
            .background(primary ? style.accent : Color.white.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 14))
            .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.48)
            .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct CoachBackground: ViewModifier {
    @Environment(\.coachStyle) private var style

    func body(content: Content) -> some View {
        content.background(style.background.ignoresSafeArea())
    }
}

private struct CoachBar: ViewModifier {
    @Environment(\.coachAppearance) private var appearance

    func body(content: Content) -> some View {
        let background = appearance == .nordicClub ? AnyShapeStyle(appearance.style.background) : AnyShapeStyle(.bar)
        content.background(background)
    }
}

extension View {
    func coachCard(showsArtwork: Bool = false) -> some View {
        modifier(CoachCard(showsArtwork: showsArtwork))
    }

    func coachBar() -> some View { modifier(CoachBar()) }

    func coachPage() -> some View {
        self.frame(maxWidth: 620)
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
    }

    func coachBackground() -> some View {
        modifier(CoachBackground())
    }
}
