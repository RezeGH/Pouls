import Foundation
import ActivityKit

/// Affiche le pouls sur l'écran verrouillé et dans la Dynamic Island.
final class LiveActivityController {
    private var activity: Activity<PoulsAttributes>?
    private var lastState: PoulsAttributes.ContentState?
    private var lastSent: Date = .distantPast

    /// Ferme une activité restée ouverte après un arrêt brutal de l'app.
    func cleanupLeftovers() {
        for a in Activity<PoulsAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Vrai si le bloc est encore affiché (pas balayé ni expiré).
    var isAlive: Bool {
        guard let a = activity else { return false }
        switch a.activityState {
        case .active, .stale: return true
        default: return false
        }
    }

    /// À appeler quand l'app est au premier plan (exigence d'iOS).
    func start() {
        if isAlive { return }
        activity = nil
        lastState = nil
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        cleanupLeftovers()
        let initial = PoulsAttributes.ContentState(bpm: 0, zone: 0, percent: 0)
        do {
            activity = try Activity.request(
                attributes: PoulsAttributes(),
                content: ActivityContent(state: initial, staleDate: Date().addingTimeInterval(30)),
                pushType: nil
            )
        } catch {
            activity = nil
        }
    }

    func update(bpm: Int, zone: Int, percent: Int) {
        // Bloc balayé par l'utilisateur ou expiré : on l'oublie, il sera relancé au premier plan.
        guard isAlive, let activity else {
            self.activity = nil
            lastState = nil
            return
        }
        let state = PoulsAttributes.ContentState(bpm: bpm, zone: zone, percent: percent)
        let now = Date()
        let elapsed = now.timeIntervalSince(lastSent)
        let zoneChanged = lastState?.zone != zone
        let valueChanged = state != lastState
        // Changement de zone : tout de suite. Nouvelle valeur : au plus une fois par seconde.
        // Valeur identique : renvoyée toutes les 5 s, sinon l'écran verrouillé croirait le signal perdu.
        guard zoneChanged || (valueChanged && elapsed >= 1) || elapsed >= 5 else { return }
        lastState = state
        lastSent = now
        // Sans nouvelle valeur pendant 15 s, l'écran verrouillé affiche « Signal perdu ».
        let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(15))
        Task { await activity.update(content) }
    }

    func end() {
        guard let a = activity else { return }
        activity = nil
        lastState = nil
        Task { await a.end(nil, dismissalPolicy: .immediate) }
    }
}
