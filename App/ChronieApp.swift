import SwiftUI

@main
struct ChronieApp: App {
    @StateObject private var engine = StopwatchEngine.shared
    @StateObject private var groups = GroupSync.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Sabah hatırlatması (1.4): yeni kurulumda kapalı, eskiden kurulmuşta açık kalır
        UpdateNotes.keepReminderForExisting(engine: StopwatchEngine.shared)
        // Kronometre değişince süreni gruplara yazar (kilit ekranından başlatıp durdurunca da)
        GroupSync.shared.start()
        // Sabah hatırlatması: kayıtlar değişince yeniden kurulur (GroupSync'ten sonra)
        MorningReminder.shared.start()
        // Apple Watch (1.4): saatteki START / PAUSE tuşu ve saate giden süre
        WatchBridge.shared.start()
        // Puan ve dükkân: 1.2 ilk açıldığında puanlar başlar, CHRONIE OS dükkâna geçer (bilgi penceresi bir kez)
        let started = StopwatchEngine.shared.prepareShop()
        // ÇIKIŞ ÖNCESİ KAYITLAR (1.4) silindiyse rozet puanları hemen düzeltilir
        if StopwatchEngine.shared.cutPending {
            let book = BadgeBook(StopwatchEngine.shared.snapshot(at: Date()))
            let ids = Set(book.sections.flatMap { $0.items }.filter { $0.earned != nil }.map { $0.def.id })
            StopwatchEngine.shared.settleCut(earned: ids, total: BadgeCatalog.points)
        }
        Onboarding.prepare(engine: StopwatchEngine.shared)
        UpdateNotes.prepare(engine: StopwatchEngine.shared, shopStarted: started)
        // 1.3: fiyatı düşen ürünlerin farkı iade edilir
        StopwatchEngine.shared.reprice { ShopItems.item($0)?.price }
        StopwatchEngine.shared.liveRung = { Ladder.live(at: $0) }
        // Ana ekran widget'ı: kayıtlar her değişince özet yeniden yazılır
        StopwatchEngine.shared.widgetFeed = { WidgetPublisher.feed(at: $0) }
        EarnedTitles.refresh()
        // Kilit ekranı hangi temada çizilsin (uygulama arkada açıldığında da geçerli)
        LiveTheme.set(AppTheme.current.rawValue)
        WidgetPublisher.publish()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(engine)
                .environmentObject(groups)
                .onOpenURL { url in
                    groups.handle(url)
                }
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    if let url = activity.webpageURL {
                        groups.handle(url)
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        engine.appBecameActive()
                        WidgetPublisher.publish()
                        Task { @MainActor in
                            await groups.pushMine()
                            await groups.refreshAll()
                        }
                        // Bildirim izni iPhone Ayarları'nda değişmiş olabilir; günler de değişmiş olabilir
                        Task { @MainActor in
                            await MorningReminder.shared.refresh()
                        }
                        // Geri kilitlenen uygulama simgesi klasiğe döner
                        ShopEffects.check()
                    } else if newPhase == .background {
                        engine.appWentToBackground()
                        // Hedef, sınav tarihi ya da tema değiştiyse widget da güncellensin
                        WidgetPublisher.publish()
                        Task { @MainActor in
                            await groups.pushMine()
                        }
                        Task { @MainActor in
                            await MorningReminder.shared.refresh()
                        }
                    }
                }
        }
    }
}
