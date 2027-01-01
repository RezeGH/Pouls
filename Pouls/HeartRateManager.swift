import Foundation
import CoreBluetooth
import SwiftUI

/// Un point de la courbe.
struct HRSample: Identifiable {
    let id = UUID()
    let date: Date
    let bpm: Int
}

/// Un point d'historique (moyenne sur un intervalle).
struct HRPoint: Codable, Equatable {
    let date: Date
    let bpm: Int
}

/// Se connecte à n'importe quel capteur cardio Bluetooth standard
/// (service Heart Rate 0x180D) : Fitbit Air, montres Huawei, Garmin, Amazfit, Coros,
/// Whoop en mode diffusion, ceintures cardio…
final class HeartRateManager: NSObject, ObservableObject {

    enum State: Equatable {
        case bluetoothOff
        case unauthorized
        case idle
        case scanning
        case connecting
        case connected(String)
    }

    // MARK: Données publiées
    @Published var state: State = .idle
    @Published var bpm: Int?
    @Published var lastUpdate: Date?
    /// Zone affichée, avec une marge de 3 bpm pour ne pas clignoter entre deux zones.
    @Published var zone: Int = 0
    /// Moment de la connexion, pour expliquer quand aucun pouls n'arrive.
    @Published var connectedAt: Date?
    @Published var samples: [HRSample] = []
    @Published var found: [CBPeripheral] = []
    /// Noms annoncés par les appareils (certains n'ont pas de nom système).
    @Published var advertisedNames: [UUID: String] = [:]
    /// Afficher aussi les appareils qui n'annoncent pas le service cardio.
    @Published var scanAll = false
    /// Message à afficher si l'appareil choisi ne partage pas de pouls.
    @Published var connectError: String?
    @Published var sessionStart: Date?
    @Published var minBPM: Int?
    @Published var maxBPM: Int?
    @Published var avgBPM: Int?
    @Published var zoneSeconds: [Double] = Array(repeating: 0, count: Zone.all.count)

    // MARK: Historique (gardé même app fermée)
    /// Moyennes sur 10 s, dernière heure.
    @Published var hourPoints: [HRPoint] = []
    /// Moyennes sur 5 min, dernières 24 h.
    @Published var dayPoints: [HRPoint] = []

    private struct Bucket {
        let start: Date
        var sum = 0
        var count = 0
    }
    private struct History: Codable {
        var hour: [HRPoint]
        var day: [HRPoint]
    }
    private var hourBucket: Bucket?
    private var dayBucket: Bucket?
    private let historyURL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("historique.json")

    /// FC max, mise à jour par l'interface.
    var maxHR: Int = 190 {
        didSet {
            guard maxHR != oldValue else { return }
            if let b = bpm { zone = Zone.index(for: b, maxHR: maxHR) }
        }
    }

    /// Marge pour changer de zone, en bpm.
    private let zoneMargin = 3.0
    /// Au-delà de ce silence, la séance suivante repart de zéro.
    private let sessionGap: TimeInterval = 30 * 60
    /// Valeur suspecte en attente de confirmation (saut brusque du capteur).
    private var suspect: Int?

    // MARK: Écran verrouillé
    private let live = LiveActivityController()
    private var liveEnabled: Bool {
        UserDefaults.standard.object(forKey: "liveActivity") as? Bool ?? true
    }

    // MARK: Bluetooth
    private let hrService = CBUUID(string: "180D")
    private let hrMeasurement = CBUUID(string: "2A37")
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var userDisconnected = false
    private let lastDeviceKey = "lastDeviceID"

    // MARK: Statistiques
    private var sum = 0
    private var count = 0
    private let window: TimeInterval = 120

    override init() {
        super.init()
        loadHistory()
        live.cleanupLeftovers()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    // MARK: Actions

    func startScan() {
        guard central.state == .poweredOn else { return }
        found = []
        // Déjà reliée à l'iPhone (par Google Health) : elle n'apparaît pas au scan.
        for p in central.retrieveConnectedPeripherals(withServices: [hrService]) {
            addFound(p)
        }
        // Certaines montres n'annoncent le service cardio qu'après connexion :
        // le mode « tous les appareils » les montre quand même.
        central.scanForPeripherals(withServices: scanAll ? nil : [hrService], options: nil)
        if case .connected = state { return }
        if state == .connecting { return }
        state = .scanning
    }

    func stopScan() {
        central.stopScan()
        if state == .scanning { state = .idle }
    }

    /// Relance la recherche après un changement de mode.
    func restartScan() {
        central.stopScan()
        startScan()
    }

    func displayName(_ p: CBPeripheral) -> String {
        p.name ?? advertisedNames[p.identifier] ?? L("Capteur sans nom", "Unnamed sensor")
    }

    func connect(_ p: CBPeripheral) {
        connectError = nil
        central.stopScan()
        userDisconnected = false
        peripheral = p
        p.delegate = self
        state = .connecting
        UserDefaults.standard.set(p.identifier.uuidString, forKey: lastDeviceKey)
        central.connect(p, options: nil)
    }

    func disconnect() {
        userDisconnected = true
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        bpm = nil
        suspect = nil
        connectedAt = nil
        state = .idle
        live.end()
    }

    /// Activer / désactiver l'affichage sur l'écran verrouillé.
    func setLiveActivity(enabled: Bool) {
        if !enabled {
            live.end()
        } else if let b = bpm {
            pushLive(b)
        }
    }

    /// L'app revient au premier plan : on relance l'écran verrouillé s'il a été balayé ou a expiré.
    func appBecameActive() {
        if let b = bpm, case .connected = state { pushLive(b) }
    }

    /// N'affiche l'écran verrouillé qu'une fois un vrai pouls reçu.
    private func pushLive(_ value: Int) {
        guard liveEnabled else { return }
        if !live.isAlive {
            // iOS n'autorise le lancement qu'app ouverte ; sinon on réessaiera au retour dans l'app.
            guard UIApplication.shared.applicationState != .background else { return }
            live.start()
        }
        live.update(bpm: value,
                    zone: zone,
                    percent: Int(Double(value) / Double(max(maxHR, 1)) * 100))
    }

    /// Change de zone seulement si la limite est franchie d'au moins 3 bpm.
    private func updateZone(for value: Int, firstValue: Bool) {
        let raw = Zone.index(for: value, maxHR: maxHR)
        if firstValue { zone = raw; return }
        guard raw != zone else { return }
        let v = Double(value)
        let lower = Zone.all[zone].lower * Double(maxHR)
        let upper = zone + 1 < Zone.all.count ? Zone.all[zone + 1].lower * Double(maxHR) : .infinity
        if v >= upper + zoneMargin || v < lower - zoneMargin { zone = raw }
    }

    /// Écarte les valeurs impossibles et les sauts isolés du capteur optique.
    private func filtered(_ value: Int, now: Date) -> Int? {
        guard (30...230).contains(value) else { return nil }
        if let prev = bpm, let last = lastUpdate,
           now.timeIntervalSince(last) < 5, abs(value - prev) > 25 {
            // Un vrai changement aussi brusque se confirme à la mesure suivante.
            if let s = suspect, abs(value - s) <= 10 {
                suspect = nil
                return value
            }
            suspect = value
            return nil
        }
        suspect = nil
        return value
    }

    func resetSession() {
        samples = []
        sessionStart = nil
        lastUpdate = nil
        minBPM = nil
        maxBPM = nil
        avgBPM = nil
        sum = 0
        count = 0
        zoneSeconds = Array(repeating: 0, count: Zone.all.count)
    }

    // MARK: Privé

    private func addFound(_ p: CBPeripheral) {
        if !found.contains(where: { $0.identifier == p.identifier }) {
            found.append(p)
        }
    }

    private func reconnectLast() {
        guard let idString = UserDefaults.standard.string(forKey: lastDeviceKey),
              let id = UUID(uuidString: idString),
              let p = central.retrievePeripherals(withIdentifiers: [id]).first
        else { return }
        connect(p)
    }

    private func record(_ raw: Int) {
        let now = Date()
        guard let value = filtered(raw, now: now) else { return }

        // Plus de 30 min sans pouls : c'est une nouvelle séance.
        if let last = lastUpdate, now.timeIntervalSince(last) > sessionGap { resetSession() }

        if sessionStart == nil { sessionStart = now }
        updateZone(for: value, firstValue: bpm == nil)
        if let last = lastUpdate {
            let dt = now.timeIntervalSince(last)
            // Les trous de plus de 10 s (signal perdu) ne comptent pas.
            if dt < 10 { zoneSeconds[zone] += dt }
        }
        lastUpdate = now

        bpm = value
        minBPM = min(minBPM ?? value, value)
        maxBPM = max(maxBPM ?? value, value)
        sum += value
        count += 1
        avgBPM = Int((Double(sum) / Double(count)).rounded())

        samples.append(HRSample(date: now, bpm: value))
        samples.removeAll { now.timeIntervalSince($0.date) > window }
        pushLive(value)

        var changed = false
        if let p = accumulate(value, now: now, bucket: &hourBucket, size: 10) {
            hourPoints.append(p)
            hourPoints.removeAll { now.timeIntervalSince($0.date) > 3600 }
            changed = true
        }
        if let p = accumulate(value, now: now, bucket: &dayBucket, size: 300) {
            dayPoints.append(p)
            dayPoints.removeAll { now.timeIntervalSince($0.date) > 86400 }
            changed = true
        }
        if changed { saveHistory() }
    }

    /// Ajoute une valeur à l'intervalle en cours ; renvoie la moyenne de l'intervalle qui vient de se terminer.
    private func accumulate(_ value: Int, now: Date, bucket: inout Bucket?, size: TimeInterval) -> HRPoint? {
        let start = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / size).rounded(.down) * size)
        var closed: HRPoint?
        if let b = bucket, b.start != start {
            if b.count > 0 {
                closed = HRPoint(date: b.start.addingTimeInterval(size / 2),
                                 bpm: Int((Double(b.sum) / Double(b.count)).rounded()))
            }
            bucket = nil
        }
        if bucket == nil { bucket = Bucket(start: start) }
        bucket?.sum += value
        bucket?.count += 1
        return closed
    }

    private func loadHistory() {
        guard let data = try? Data(contentsOf: historyURL),
              let h = try? JSONDecoder().decode(History.self, from: data) else { return }
        let now = Date()
        hourPoints = h.hour.filter { now.timeIntervalSince($0.date) <= 3600 }
        dayPoints = h.day.filter { now.timeIntervalSince($0.date) <= 86400 }
    }

    private func saveHistory() {
        guard let data = try? JSONEncoder().encode(History(hour: hourPoints, day: dayPoints)) else { return }
        try? FileManager.default.createDirectory(at: historyURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? data.write(to: historyURL, options: .atomic)
    }

    func clearHistory() {
        hourPoints = []
        dayPoints = []
        hourBucket = nil
        dayBucket = nil
        saveHistory()
    }

    /// Décode la mesure selon la norme Bluetooth Heart Rate.
    private func parse(_ data: Data) -> Int? {
        let bytes = [UInt8](data)
        guard bytes.count >= 2 else { return nil }
        if bytes[0] & 0x01 == 0 { return Int(bytes[1]) }
        guard bytes.count >= 3 else { return nil }
        return Int(bytes[1]) | (Int(bytes[2]) << 8)
    }
}

// MARK: - CBCentralManagerDelegate

extension HeartRateManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            state = .idle
            reconnectLast()
        case .unauthorized:
            state = .unauthorized
        default:
            bpm = nil
            state = .bluetoothOff
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        if let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String {
            advertisedNames[peripheral.identifier] = name
        }
        // En mode « tous les appareils », on ignore ceux sans nom (écouteurs, balises…).
        if scanAll && peripheral.name == nil && advertisedNames[peripheral.identifier] == nil { return }
        addFound(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        state = .connected(peripheral.name ?? advertisedNames[peripheral.identifier] ?? L("Capteur cardio", "Heart rate sensor"))
        connectedAt = Date()
        peripheral.discoverServices([hrService])
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        connectError = L("Connexion impossible. Vérifiez que l'appareil est allumé, proche, et qu'il diffuse son pouls.",
                         "Couldn't connect. Check that the device is on, nearby and broadcasting its heart rate.")
        state = .idle
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        bpm = nil
        suspect = nil
        connectedAt = nil
        if userDisconnected {
            state = .idle
        } else {
            // Coupure involontaire : iOS se reconnecte dès que le bracelet revient.
            state = .connecting
            central.connect(peripheral, options: nil)
        }
    }
}

// MARK: - CBPeripheralDelegate

extension HeartRateManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let services = peripheral.services ?? []
        guard let hr = services.first(where: { $0.uuid == hrService }) else {
            // Appareil sans service cardio (ou diffusion désactivée) : on le lâche proprement.
            connectError = L("« \(displayName(peripheral)) » ne partage pas son pouls. Activez la diffusion de la fréquence cardiaque sur l'appareil, puis réessayez.",
                             "\"\(displayName(peripheral))\" isn't sharing its heart rate. Turn on heart rate broadcasting on the device, then try again.")
            UserDefaults.standard.removeObject(forKey: lastDeviceKey)
            disconnect()
            return
        }
        peripheral.discoverCharacteristics([hrMeasurement], for: hr)
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        for c in service.characteristics ?? [] where c.uuid == hrMeasurement {
            peripheral.setNotifyValue(true, for: c)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == hrMeasurement,
              let data = characteristic.value,
              let value = parse(data),
              value > 0 else { return }
        record(value)
    }
}
