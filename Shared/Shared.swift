import SwiftUI
import ActivityKit

// Partagé entre l'app et l'extension de l'écran verrouillé.

/// Langue de l'interface : français si l'iPhone est en français, anglais sinon.
let isFrench = Locale.preferredLanguages.first?.hasPrefix("fr") ?? false

/// Texte bilingue : `L("Bonjour", "Hello")`.
func L(_ fr: String, _ en: String) -> String { isFrench ? fr : en }

/// Zones cardio, en fraction de la FC max.
struct Zone {
    let name: String
    let lower: Double
    let color: Color

    static let all: [Zone] = [
        Zone(name: L("Repos", "Rest"),          lower: 0.0, color: .gray),
        Zone(name: L("Échauffement", "Warm-up"),   lower: 0.5, color: .blue),
        Zone(name: L("Brûle-graisses", "Fat burn"), lower: 0.6, color: .green),
        Zone(name: "Cardio",         lower: 0.7, color: .yellow),
        Zone(name: "Intense",        lower: 0.8, color: .orange),
        Zone(name: L("Maximum", "Max"),        lower: 0.9, color: .red)
    ]

    static func index(for bpm: Int, maxHR: Int) -> Int {
        let ratio = Double(bpm) / Double(max(maxHR, 1))
        var result = 0
        for (i, z) in all.enumerated() where ratio >= z.lower { result = i }
        return result
    }

    /// FC max estimée (Tanaka, 2001) : 208 − 0,7 × âge.
    static func estimatedMaxHR(age: Int) -> Int {
        Int((208 - 0.7 * Double(age)).rounded())
    }

    /// Couleur d'accent : rouge Pouls au repos, couleur de la zone sinon.
    static func accent(for index: Int) -> Color {
        index == 0 ? .red : all[index].color
    }
}

/// Données de l'Activité en direct (écran verrouillé + Dynamic Island).
struct PoulsAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var bpm: Int
        var zone: Int
        var percent: Int
    }
}
