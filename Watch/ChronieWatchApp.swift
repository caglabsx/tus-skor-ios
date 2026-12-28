import SwiftUI

/// CHRONIE (Apple Watch, 1.4): yalnızca kronometrenin süresi ve ekranı kaplayan START / PAUSE tuşu.
/// Kayıtlar telefonda durur; saat tuşa basılınca telefona haber verir (WatchConnectivity), süreyi telefondan alır.
@main
struct ChronieWatchApp: App {
    @StateObject private var link = WatchLink.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WatchHome()
            }
            .environmentObject(link)
            .onChange(of: scenePhase) { _, phase in
                // Saat her açıldığında telefondan güncel durum istenir
                if phase == .active {
                    link.ask()
                }
            }
        }
    }
}
