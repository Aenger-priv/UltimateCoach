import SwiftUI

enum CoachAppearance: String, CaseIterable, Identifiable {
    static let storageKey = "coach_appearance"

    case classic
    case nordicClub

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .classic: "Classic"
        case .nordicClub: "Nordic Club"
        }
    }

    var style: CoachStyle {
        switch self {
        case .classic: .classic
        case .nordicClub: .nordicClub
        }
    }
}

extension EnvironmentValues {
    @Entry var coachAppearance: CoachAppearance = .classic

    var coachStyle: CoachStyle { coachAppearance.style }
}
