import WidgetKit
import SwiftUI
import ActivityKit

@main
struct PoulsWidgetBundle: WidgetBundle {
    var body: some Widget {
        PoulsLiveActivity()
    }
}

struct PoulsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PoulsAttributes.self) { context in
            LockScreenView(state: context.state, stale: context.isStale)
                .activityBackgroundTint(Color.black.opacity(0.8))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let s = context.state
            let color = Zone.accent(for: s.zone)
            let waiting = s.bpm == 0
            let stale = context.isStale
            return DynamicIsland {
                // Côtés : zones étroites, seulement de courts libellés.
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(color)
                        Text(stale ? L("Signal perdu", "Signal lost")
                                   : (waiting ? L("En attente", "Waiting") : Zone.all[s.zone].name))
                            .foregroundStyle(stale ? Color.secondary : color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.leading, 6)
                    .padding(.top, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(waiting || stale ? "" : L("\(s.percent) % FC max", "\(s.percent)% max HR"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.trailing, 6)
                        .padding(.top, 4)
                }
                // Bas : toute la largeur, le gros chiffre a la place d'y tenir.
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(alignment: .center, spacing: 16) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(waiting ? "--" : "\(s.bpm)")
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .fixedSize()
                                .contentTransition(.numericText(value: Double(s.bpm)))
                            Text("BPM")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                        .opacity(stale ? 0.5 : 1)
                        ZoneBar(current: (stale || waiting) ? nil : s.zone)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(color)
            } compactTrailing: {
                Text(waiting ? "--" : "\(s.bpm)")
                    .font(.system(.body, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(stale ? Color.secondary : color)
                    .contentTransition(.numericText(value: Double(s.bpm)))
            } minimal: {
                Text(waiting ? "--" : "\(s.bpm)")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(stale ? Color.secondary : color)
            }
            .keylineTint(color)
        }
    }
}

// MARK: - Écran verrouillé

struct LockScreenView: View {
    let state: PoulsAttributes.ContentState
    let stale: Bool

    private var color: Color { Zone.accent(for: state.zone) }
    private var waiting: Bool { state.bpm == 0 }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "heart.fill")
                    .font(.title2)
                    .foregroundStyle(color)
                Text(waiting ? "--" : "\(state.bpm)")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(state.bpm)))
                Text("BPM")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .opacity(stale ? 0.5 : 1)

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 6) {
                Text(stale ? L("Signal perdu", "Signal lost") : (waiting ? L("En attente du pouls", "Waiting for heart rate") : Zone.all[state.zone].name))
                    .font(.headline)
                    .foregroundStyle(stale ? Color.secondary : color)
                    .lineLimit(1)
                if !stale && !waiting {
                    Text(L("\(state.percent) % FC max", "\(state.percent)% max HR"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ZoneBar(current: (stale || waiting) ? nil : state.zone)
                    .frame(width: 120)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .foregroundStyle(.white)
    }
}

// MARK: - Barre des zones

struct ZoneBar: View {
    let current: Int?

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1..<Zone.all.count, id: \.self) { i in
                Capsule()
                    .fill(Zone.all[i].color.opacity(current == i ? 1 : 0.25))
                    .frame(height: current == i ? 8 : 5)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 8)
    }
}
