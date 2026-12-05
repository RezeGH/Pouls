import SwiftUI

@main
struct PoulsApp: App {
    @StateObject private var hr = HeartRateManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(hr)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { hr.appBecameActive() }
        }
    }
}
