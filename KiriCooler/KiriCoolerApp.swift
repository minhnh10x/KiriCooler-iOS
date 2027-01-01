import SwiftUI

@main
struct KiriCoolerApp: App {
    @AppStorage("kiri.appearance") private var appearanceRaw: String = AppAppearance.system.rawValue

    private var selectedAppearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(selectedAppearance.colorScheme)
        }
    }
}
