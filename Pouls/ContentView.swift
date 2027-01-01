import SwiftUI
import Charts
import CoreBluetooth

// MARK: - Écran principal

struct ContentView: View {
    @EnvironmentObject private var hr: HeartRateManager
    @AppStorage(Profile.birthDateKey) private var birthDate: Double = 0
    @AppStorage("customMaxHR") private var customMaxHR = 0
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("liveActivity") private var liveActivity = true

    @State private var showOnboarding = false
    @State private var showDevices = false
    @State private var showSettings = false
    @State private var confirmReset = false
    @State private var range: ChartRange = .twoMinutes

    private var age: Int { Profile.age(from: birthDate) }
    private var maxHR: Int { customMaxHR > 0 ? customMaxHR : Zone.estimatedMaxHR(age: age) }
    private var zoneIndex: Int { hr.bpm == nil ? 0 : hr.zone }
    private var zone: Zone { Zone.all[zoneIndex] }
    private var accent: Color {
        guard hr.bpm != nil else { return Color(white: 0.45) }
        return zoneIndex == 0 ? .red : zone.color
    }
    private var isConnected: Bool {
        if case .connected = hr.state { return true }
        return false
    }
    private var busy: Bool { isConnected || hr.state == .connecting }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    hero
                    ZoneGauge(current: hr.bpm == nil ? nil : zoneIndex)
                    chartCard
                    statsGrid
                    zonesCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(Color.black.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { actionBar }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { statusPill }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .accessibilityLabel(L("Réglages", "Settings"))
                }
            }
            .sheet(isPresented: $showDevices) {
                DeviceSheet().environmentObject(hr)
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet().environmentObject(hr)
            }
            .fullScreenCover(isPresented: $showOnboarding) {
                OnboardingView { date in
                    birthDate = date.timeIntervalSince1970
                    showOnboarding = false
                }
            }
            .onAppear {
                if birthDate == 0 { showOnboarding = true }
            }
            .alert(L("Connexion impossible", "Couldn't connect"),
                   isPresented: Binding(get: { hr.connectError != nil },
                                        set: { if !$0 { hr.connectError = nil } })) {
                Button("OK", role: .cancel) { hr.connectError = nil }
            } message: {
                Text(hr.connectError ?? "")
            }
            .confirmationDialog(L("Remettre la séance à zéro ?", "Reset the session?"),
                                isPresented: $confirmReset,
                                titleVisibility: .visible) {
                Button(L("Remettre à zéro", "Reset"), role: .destructive) { hr.resetSession() }
            } message: {
                Text(L("La courbe, les statistiques et le temps par zone seront effacés.", "The chart, stats and time in zones will be cleared."))
            }
        }
        .preferredColorScheme(.dark)
        .tint(.red)
        .sensoryFeedback(trigger: zoneIndex) { _, _ in
            (haptics && hr.bpm != nil) ? .impact(weight: .medium) : nil
        }
        .onChange(of: maxHR, initial: true) { hr.maxHR = maxHR }
        .onChange(of: liveActivity) { hr.setLiveActivity(enabled: liveActivity) }
        .onChange(of: keepAwake && isConnected, initial: true) { _, on in
            UIApplication.shared.isIdleTimerDisabled = on
        }
    }

    // MARK: Chiffre principal

    private var hero: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let stale = isConnected && (hr.lastUpdate.map { ctx.date.timeIntervalSince($0) > 5 } ?? true)
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(hr.bpm.map(String.init) ?? "--")
                        .font(.system(size: 120, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(hr.bpm ?? 0)))
                        .animation(.snappy, value: hr.bpm)
                        .opacity(stale ? 0.35 : 1)
                    VStack(spacing: 2) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(accent)
                            .symbolEffect(.bounce, value: hr.bpm)
                        Text("BPM")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.secondary)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                Text(subtitle(stale: stale))
                    .font(.headline)
                    .foregroundStyle((hr.bpm == nil || stale) ? Color.secondary : accent)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private func subtitle(stale: Bool) -> String {
        switch hr.state {
        case .bluetoothOff: return L("Activez le Bluetooth", "Turn on Bluetooth")
        case .unauthorized: return L("Autorisez le Bluetooth dans Réglages › Pouls", "Allow Bluetooth in Settings › Pouls")
        case .idle, .scanning: return L("Connectez votre montre ou votre capteur pour commencer", "Connect your watch or sensor to start")
        case .connecting: return L("Connexion en cours…", "Connecting…")
        case .connected:
            if stale && hr.lastUpdate != nil && hr.bpm != nil { return L("Signal perdu, rapprochez le bracelet", "Signal lost, move the band closer") }
            guard let b = hr.bpm else {
                if let since = hr.connectedAt, Date().timeIntervalSince(since) > 10 {
                    return L("Aucun pouls reçu : activez la diffusion de la fréquence cardiaque sur votre montre", "No heart rate yet: turn on heart rate broadcasting on your watch")
                }
                return L("En attente du pouls…", "Waiting for heart rate…")
            }
            let pct = Int(Double(b) / Double(maxHR) * 100)
            return L("\(zone.name) · \(pct) % FC max", "\(zone.name) · \(pct)% of max HR")
        }
    }

    // MARK: État de connexion

    private var statusPill: some View {
        let (text, color): (String, Color) = {
            switch hr.state {
            case .connected:           return (L("Connecté", "Connected"), .green)
            case .connecting:          return (L("Connexion…", "Connecting…"), .orange)
            case .scanning:            return (L("Recherche…", "Searching…"), .orange)
            case .idle:                return (L("Non connecté", "Not connected"), .gray)
            case .bluetoothOff:        return (L("Bluetooth coupé", "Bluetooth off"), .red)
            case .unauthorized:        return (L("Bluetooth refusé", "Bluetooth denied"), .red)
            }
        }()
        return HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).font(.subheadline.weight(.medium)).lineLimit(1)
        }
        .foregroundStyle(Color.secondary)
    }

    // MARK: Courbe (glisser pour changer de période)

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(range.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.secondary)
                    .contentTransition(.opacity)
                Spacer()
                Text(rangeSummary)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.secondary)
            }
            .animation(.snappy, value: range)

            TabView(selection: $range) {
                ForEach(ChartRange.allCases, id: \.self) { r in
                    rangeChart(r).tag(r)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 190)

            HStack(spacing: 6) {
                ForEach(ChartRange.allCases, id: \.self) { r in
                    Capsule()
                        .fill(r == range ? Color.primary : Color.secondary.opacity(0.4))
                        .frame(width: r == range ? 16 : 6, height: 6)
                }
            }
            .frame(maxWidth: .infinity)
            .animation(.snappy, value: range)
            .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func rangeChart(_ r: ChartRange) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let data = chartPoints(r)
            Chart(data) { p in
                if r == .twoMinutes {
                    AreaMark(x: .value("Heure", p.date),
                             yStart: .value("Bas", 40),
                             yEnd: .value("BPM", p.bpm))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(LinearGradient(colors: [accent.opacity(0.35), accent.opacity(0)],
                                                        startPoint: .top, endPoint: .bottom))
                }
                LineMark(x: .value("Heure", p.date),
                         y: .value("BPM", p.bpm),
                         series: .value("Segment", p.segment))
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: r == .twoMinutes ? 3 : 2, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(accent)
            }
            .chartXScale(domain: ctx.date.addingTimeInterval(-r.span)...ctx.date)
            .chartYScale(domain: 40...max(200, maxHR))
            .chartXAxis {
                AxisMarks(values: .stride(by: r.strideUnit, count: r.strideCount)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(Color.white.opacity(0.08))
                    AxisValueLabel(format: .dateTime.hour().minute())
                        .foregroundStyle(Color.secondary)
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: [60, 100, 140, 180]) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(Color.white.opacity(0.12))
                    AxisValueLabel()
                        .foregroundStyle(Color.secondary)
                }
            }
            .overlay {
                if data.count < 2 {
                    Text(r.emptyText)
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
            }
        }
        .padding(.horizontal, 2)
    }

    private func rawPoints(_ r: ChartRange) -> [HRPoint] {
        switch r {
        case .twoMinutes: return hr.samples.map { HRPoint(date: $0.date, bpm: $0.bpm) }
        case .hour:       return hr.hourPoints
        case .day:        return hr.dayPoints
        }
    }

    /// Coupe la courbe là où il manque des données, au lieu de relier les trous.
    private func chartPoints(_ r: ChartRange) -> [ChartPoint] {
        var segment = 0
        var last: Date?
        var out: [ChartPoint] = []
        for (i, p) in rawPoints(r).enumerated() {
            if let l = last, p.date.timeIntervalSince(l) > r.maxGap { segment += 1 }
            out.append(ChartPoint(id: i, date: p.date, bpm: p.bpm, segment: segment))
            last = p.date
        }
        return out
    }

    private var rangeSummary: String {
        let values = rawPoints(range).map(\.bpm)
        guard !values.isEmpty, let mx = values.max() else { return "" }
        let avg = Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
        return L("moy. \(avg) · max \(mx)", "avg \(avg) · max \(mx)")
    }

    // MARK: Statistiques

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)],
                  spacing: 12) {
            StatTile(label: "Minimum", value: hr.minBPM.map(String.init) ?? "--", unit: "bpm")
            StatTile(label: "Maximum", value: hr.maxBPM.map(String.init) ?? "--", unit: "bpm")
            StatTile(label: L("Moyenne", "Average"), value: hr.avgBPM.map(String.init) ?? "--", unit: "bpm")
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let end = isConnected ? ctx.date : (hr.lastUpdate ?? ctx.date)
                StatTile(label: L("Durée", "Duration"),
                         value: hr.sessionStart.map { formatDuration(end.timeIntervalSince($0)) } ?? "0:00",
                         unit: nil)
            }
        }
    }

    // MARK: Temps par zone

    private var zonesCard: some View {
        let total = max(hr.zoneSeconds.reduce(0, +), 1)
        return Card(title: L("Temps par zone", "Time in zones")) {
            VStack(spacing: 14) {
                ForEach(Array((1..<Zone.all.count).reversed()), id: \.self) { i in
                    let z = Zone.all[i]
                    let seconds = hr.zoneSeconds[i]
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(z.name).font(.subheadline.weight(.medium))
                            Text(L("\(Int((z.lower * Double(maxHR)).rounded())) bpm et +", "\(Int((z.lower * Double(maxHR)).rounded()))+ bpm"))
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                        }
                        .frame(width: 120, alignment: .leading)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.08))
                                Capsule().fill(z.color)
                                    .frame(width: g.size.width * seconds / total)
                            }
                        }
                        .frame(height: 8)
                        Text(formatDuration(seconds))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                            .frame(width: 54, alignment: .trailing)
                    }
                }
            }
            .animation(.easeOut, value: hr.zoneSeconds)
        }
    }

    // MARK: Barre d'actions

    private var actionBar: some View {
        HStack(spacing: 12) {
            Button(action: primaryAction) {
                Label(primaryTitle, systemImage: busy ? "xmark" : "dot.radiowaves.left.and.right")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(busy ? Color(white: 0.22) : .red)
            .disabled(hr.state == .bluetoothOff || hr.state == .unauthorized)

            Button { confirmReset = true } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.headline)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .tint(.white)
            .disabled(hr.sessionStart == nil)
            .accessibilityLabel(L("Remettre à zéro", "Reset"))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private var primaryTitle: String {
        if isConnected { return L("Déconnecter", "Disconnect") }
        if hr.state == .connecting { return L("Annuler", "Cancel") }
        return L("Connecter un capteur", "Connect a sensor")
    }

    private func primaryAction() {
        if busy { hr.disconnect() } else { showDevices = true }
    }
}

// MARK: - Périodes de la courbe

struct ChartPoint: Identifiable {
    let id: Int
    let date: Date
    let bpm: Int
    let segment: Int
}

enum ChartRange: Int, CaseIterable {
    case twoMinutes, hour, day

    var title: String {
        switch self {
        case .twoMinutes: return L("2 dernières minutes", "Last 2 minutes")
        case .hour:       return L("Dernière heure", "Last hour")
        case .day:        return L("Dernières 24 h", "Last 24 hours")
        }
    }
    var span: TimeInterval {
        switch self {
        case .twoMinutes: return 120
        case .hour:       return 3600
        case .day:        return 86400
        }
    }
    /// Au-delà de cet écart entre deux points, la courbe est coupée.
    var maxGap: TimeInterval {
        switch self {
        case .twoMinutes: return 10
        case .hour:       return 60
        case .day:        return 900
        }
    }
    var strideUnit: Calendar.Component {
        switch self {
        case .twoMinutes: return .minute
        case .hour:       return .minute
        case .day:        return .hour
        }
    }
    var strideCount: Int {
        switch self {
        case .twoMinutes: return 1
        case .hour:       return 15
        case .day:        return 6
        }
    }
    var emptyText: String {
        switch self {
        case .twoMinutes: return L("La courbe apparaîtra ici", "The chart will appear here")
        case .hour:       return L("La dernière heure se remplit au fil de la séance", "The last hour fills in as you train")
        case .day:        return L("L'historique se remplit quand Pouls est connecté", "History fills in while Pouls is connected")
        }
    }
}

// MARK: - Jauge des zones

struct ZoneGauge: View {
    let current: Int?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1..<Zone.all.count, id: \.self) { i in
                VStack(spacing: 6) {
                    Capsule()
                        .fill(Zone.all[i].color.opacity(current == i ? 1 : 0.22))
                        .frame(height: current == i ? 10 : 6)
                    Text("Z\(i)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(current == i ? Color.primary : Color.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 30, alignment: .top)
        .animation(.snappy, value: current)
        .accessibilityHidden(true)
    }
}

// MARK: - Composants

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.secondary)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct StatTile: View {
    let label: String
    let value: String
    let unit: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Choix du capteur

struct DeviceSheet: View {
    @EnvironmentObject private var hr: HeartRateManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(hr.found, id: \.identifier) { p in
                        Button {
                            hr.connect(p)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "heart.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.red)
                                Text(hr.displayName(p))
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    if hr.found.isEmpty {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(L("Recherche des capteurs…", "Searching for sensors…"))
                                .foregroundStyle(Color.secondary)
                        }
                    }
                } footer: {
                    Text(L("Votre montre n'apparaît pas ? Activez la diffusion de la fréquence cardiaque dessus et gardez-la près de l'iPhone.",
                           "Can't see your watch? Turn on heart rate broadcasting on it and keep it close to your iPhone."))
                }

                Section {
                    Toggle(L("Afficher tous les appareils Bluetooth", "Show all Bluetooth devices"), isOn: $hr.scanAll)
                    NavigationLink(L("Activer la diffusion sur ma montre", "Turn on broadcasting on my watch")) {
                        SensorGuideView()
                    }
                } footer: {
                    Text(L("Certaines montres n'apparaissent qu'avec « tous les appareils ». Si l'appareil choisi ne partage pas de pouls, Pouls vous le dira.",
                           "Some watches only show up with \"all devices\". If the one you pick doesn't share a heart rate, Pouls will tell you."))
                }
            }
            .navigationTitle(L("Choisir le capteur", "Choose a sensor"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Annuler", "Cancel")) { dismiss() }
                }
            }
        }
        .onAppear { hr.startScan() }
        .onChange(of: hr.scanAll) { hr.restartScan() }
        .onDisappear { hr.stopScan() }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }
}

// MARK: - Réglages

struct SettingsSheet: View {
    @EnvironmentObject private var hr: HeartRateManager
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false
    @AppStorage(Profile.birthDateKey) private var birthDate: Double = 0
    @AppStorage("customMaxHR") private var customMaxHR = 0
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("liveActivity") private var liveActivity = true

    private var age: Int { Profile.age(from: birthDate) }

    private var birthBinding: Binding<Date> {
        Binding(get: { birthDate > 0 ? Date(timeIntervalSince1970: birthDate) : Profile.defaultBirthDate },
                set: { birthDate = $0.timeIntervalSince1970 })
    }

    private var useCustom: Binding<Bool> {
        Binding(get: { customMaxHR > 0 },
                set: { customMaxHR = $0 ? Zone.estimatedMaxHR(age: age) : 0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(L("Date de naissance", "Date of birth"),
                               selection: birthBinding,
                               in: Profile.birthRange,
                               displayedComponents: .date)
                    LabeledContent(L("Âge", "Age"), value: L("\(age) ans", "\(age) years"))
                    Toggle(L("FC max personnalisée", "Custom max HR"), isOn: useCustom)
                    if customMaxHR > 0 {
                        Stepper(L("FC max : \(customMaxHR) bpm", "Max HR: \(customMaxHR) bpm"), value: $customMaxHR, in: 120...230)
                    }
                } header: {
                    Text(L("Fréquence cardiaque max", "Max heart rate"))
                } footer: {
                    Text(customMaxHR > 0
                         ? L("Les zones sont calculées à partir de la FC max que vous avez saisie.",
                             "Zones are based on the max heart rate you entered.")
                         : L("FC max estimée : \(Zone.estimatedMaxHR(age: age)) bpm (208 − 0,7 × âge, formule de Tanaka). Si vous connaissez la vôtre, saisissez-la pour des zones plus justes.",
                             "Estimated max HR: \(Zone.estimatedMaxHR(age: age)) bpm (208 − 0.7 × age, Tanaka formula). If you know yours, enter it for more accurate zones."))
                }

                Section {
                    Toggle(L("Pouls sur l'écran verrouillé", "Heart rate on Lock Screen"), isOn: $liveActivity)
                    Toggle(L("Garder l'écran allumé", "Keep screen awake"), isOn: $keepAwake)
                    Toggle(L("Vibrer au changement de zone", "Vibrate on zone change"), isOn: $haptics)
                } header: {
                    Text(L("Pendant la séance", "During the session"))
                } footer: {
                    Text(L("Le pouls s'affiche sur l'écran verrouillé et dans la Dynamic Island dès que votre montre est connectée.", "Your heart rate shows on the Lock Screen and in the Dynamic Island as soon as your watch is connected."))
                }

                Section {
                    Button(L("Effacer l'historique", "Clear history"), role: .destructive) { confirmClear = true }
                } header: {
                    Text(L("Historique", "History"))
                } footer: {
                    Text(L("Les courbes 1 h et 24 h contiennent les moments où Pouls était connecté à votre montre.", "The 1 h and 24 h charts include the times Pouls was connected to your watch."))
                }

                Section {
                    NavigationLink(L("Activer la diffusion selon ma montre", "Turn on broadcasting for my watch")) {
                        SensorGuideView()
                    }
                } header: {
                    Text(L("Montre ou capteur", "Watch or sensor"))
                } footer: {
                    Text(L("Activez la diffusion avant la séance et coupez-la après pour économiser la batterie. Pouls se reconnecte tout seul au dernier appareil utilisé.",
                           "Turn broadcasting on before your session and off afterwards to save battery. Pouls reconnects automatically to the last device used."))
                }
            }
            .navigationTitle(L("Réglages", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog(L("Effacer l'historique des 24 dernières heures ?", "Clear the last 24 hours of history?"),
                                isPresented: $confirmClear,
                                titleVisibility: .visible) {
                Button(L("Effacer", "Clear"), role: .destructive) { hr.clearHistory() }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Guide de diffusion par marque

struct SensorGuideView: View {
    private struct Brand: Identifiable {
        let id = UUID()
        let name: String
        let steps: String
        var note: String? = nil
    }

    private var brands: [Brand] {
        [
            Brand(name: "Google Fitbit Air",
                  steps: L("Dans l'app Google Health : Connexions › votre Air › Partager la fréquence cardiaque.",
                           "In the Google Health app: Connections › your Air › Share heart rate.")),
            Brand(name: "Huawei / Honor (Watch GT 5 Pro, GT 4, Watch Fit…)",
                  steps: L("Sur la montre, dans les réglages, activez la diffusion des données de fréquence cardiaque (« HR data broadcasts »). La diffusion continue pendant un entraînement.",
                           "On the watch, in settings, turn on heart rate data broadcasts (\"HR data broadcasts\"). Broadcasting keeps going during a workout."),
                  note: L("Certaines montres se déconnectent de l'app Huawei Santé pendant la diffusion : c'est normal.",
                          "Some watches disconnect from the Huawei Health app while broadcasting: that's expected.")),
            Brand(name: "Garmin",
                  steps: L("Maintenez le bouton du milieu › Capteurs et accessoires › FC au poignet › Diffuser la fréquence cardiaque (ou « Diffuser pendant l'activité »).",
                           "Hold the middle button › Sensors & Accessories › Wrist Heart Rate › Broadcast Heart Rate (or \"Broadcast During Activity\").")),
            Brand(name: L("Amazfit (Zepp OS 3 ou plus)", "Amazfit (Zepp OS 3 or later)"),
                  steps: L("Sur la montre : réglages › Diffusion de la fréquence cardiaque (« Heart Rate Push »).",
                           "On the watch: settings › Heart Rate Push.")),
            Brand(name: "Coros",
                  steps: L("Activez « HR Broadcast » pendant une activité, depuis les réglages de la montre.",
                           "Turn on \"HR Broadcast\" during an activity, from the watch settings."),
                  note: L("Indisponible si la montre est déjà reliée à un autre capteur Bluetooth.",
                          "Unavailable if the watch is already paired with another Bluetooth sensor.")),
            Brand(name: "Whoop",
                  steps: L("Dans l'app Whoop, activez la diffusion du pouls (« Broadcast Heart Rate »).",
                           "In the Whoop app, turn on \"Broadcast Heart Rate\".")),
            Brand(name: L("Ceintures et brassards cardio", "Chest straps and armbands"),
                  steps: L("Polar H10, Polar Verity Sense, Garmin HRM, Wahoo TICKR, Coros… : rien à activer, ils apparaissent directement dès qu'on les porte.",
                           "Polar H10, Polar Verity Sense, Garmin HRM, Wahoo TICKR, Coros…: nothing to turn on, they show up as soon as you wear them.")),
            Brand(name: L("Montres Polar", "Polar watches"),
                  steps: L("La diffusion existe sur certains modèles, mais elle fonctionne surtout avec les appareils Polar.",
                           "Some models can broadcast, but it mostly works with Polar devices.")),
            Brand(name: "Apple Watch / Samsung Galaxy Watch",
                  steps: L("Pas de diffusion du pouls en Bluetooth standard : il faut une app tierce qui transforme la montre en capteur cardio.",
                           "No standard Bluetooth heart rate broadcasting: you need a third-party app that turns the watch into a heart rate sensor.")),
        ]
    }

    var body: some View {
        List {
            Section {
                Text(L("Pouls fonctionne avec tout appareil qui diffuse son pouls en Bluetooth standard (profil « Heart Rate »). Sur une montre, il faut en général activer cette diffusion à la main.",
                       "Pouls works with any device that broadcasts its heart rate over standard Bluetooth (the \"Heart Rate\" profile). On a watch, you usually have to turn this on by hand."))
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
            ForEach(brands) { b in
                Section(b.name) {
                    Text(b.steps)
                    if let note = b.note {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            Section {
                Text(L("Les menus peuvent changer selon le modèle et la version du logiciel de la montre.",
                       "Menus can vary with the watch model and software version."))
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
        }
        .navigationTitle(L("Activer la diffusion", "Turn on broadcasting"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Profil

enum Profile {
    static let birthDateKey = "birthDate"

    /// Âge en années révolues, recalculé à chaque affichage (suit les anniversaires).
    static func age(from birth: Double, now: Date = Date()) -> Int {
        guard birth > 0 else { return 30 }
        let date = Date(timeIntervalSince1970: birth)
        let years = Calendar.current.dateComponents([.year], from: date, to: now).year ?? 30
        return min(max(years, 10), 110)
    }

    /// Date proposée par défaut : déduite de l'ancien réglage d'âge s'il existe, sinon 30 ans.
    static var defaultBirthDate: Date {
        let legacy = UserDefaults.standard.integer(forKey: "age")
        let years = legacy > 0 ? legacy : 30
        return Calendar.current.date(byAdding: .year, value: -years, to: Date()) ?? Date()
    }

    static var birthRange: ClosedRange<Date> {
        let cal = Calendar.current
        let earliest = cal.date(from: DateComponents(year: 1920, month: 1, day: 1)) ?? .distantPast
        let latest = cal.date(byAdding: .year, value: -10, to: Date()) ?? Date()
        return earliest...latest
    }
}

// MARK: - Premier lancement

struct OnboardingView: View {
    let onDone: (Date) -> Void
    @State private var date = Profile.defaultBirthDate

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            Image(systemName: "heart.fill")
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(.red)
                .padding(.bottom, 20)

            Text(L("Bienvenue dans Pouls", "Welcome to Pouls"))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)

            Text(L("Votre date de naissance sert à calculer votre fréquence cardiaque maximale et vos zones. Votre âge se met à jour tout seul à chaque anniversaire.", "Your date of birth is used to calculate your maximum heart rate and your zones. Your age updates automatically on each birthday."))
                .font(.body)
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .padding(.horizontal, 8)

            DatePicker(L("Date de naissance", "Date of birth"),
                       selection: $date,
                       in: Profile.birthRange,
                       displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .padding(.top, 24)

            Text(L("FC max estimée : \(Zone.estimatedMaxHR(age: Profile.age(from: date.timeIntervalSince1970))) bpm",
                   "Estimated max HR: \(Zone.estimatedMaxHR(age: Profile.age(from: date.timeIntervalSince1970))) bpm"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.secondary)
                .monospacedDigit()

            Spacer(minLength: 24)

            Button {
                onDone(date)
            } label: {
                Text(L("Continuer", "Continue"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(.red)
            .controlSize(.large)

            Text(L("Modifiable à tout moment dans les Réglages.", "You can change it anytime in Settings."))
                .font(.footnote)
                .foregroundStyle(Color.secondary)
                .padding(.top, 12)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled()
    }
}

// MARK: - Utilitaires

func formatDuration(_ s: TimeInterval) -> String {
    let t = max(0, Int(s))
    return t >= 3600
        ? String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
        : String(format: "%d:%02d", t / 60, t % 60)
}

#Preview {
    ContentView().environmentObject(HeartRateManager())
}
