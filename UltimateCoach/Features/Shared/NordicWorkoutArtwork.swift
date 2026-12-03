import SwiftUI

struct NordicWorkoutArtwork: View {
    @Environment(\.coachStyle) private var style
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { viewport in
            Image("NordicBoathouse")
                .resizable()
                .scaledToFill()
                .frame(width: viewport.size.width, height: viewport.size.height)
                .clipped()
        }
        .frame(height: typeSize.isAccessibilitySize ? 84 : 132)
        .overlay {
            LinearGradient(colors: [.clear, style.background.opacity(0.32)],
                           startPoint: .center, endPoint: .bottom)
        }
        .overlay(alignment: .bottomTrailing) {
            Path { blade in
                blade.move(to: CGPoint(x: 0, y: 8))
                blade.addLine(to: CGPoint(x: 11, y: 0))
                blade.addLine(to: CGPoint(x: 44, y: 0))
                blade.addLine(to: CGPoint(x: 44, y: 8))
                blade.closeSubpath()
            }
            .fill(style.accent)
            .frame(width: 44, height: 8)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
