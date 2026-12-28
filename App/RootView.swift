import Combine
import SwiftUI
import UIKit

enum AppTab: Int, CaseIterable, Identifiable {
    case saat, takvim, grup, analiz, rekor

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .saat: return "SAAT"
        case .takvim: return "TAKVİM"
        case .grup: return "GRUP"
        case .analiz: return "ANALİZ"
        case .rekor: return "REKOR"
        }
    }

    var icon: Sprite {
        switch self {
        case .saat: return .icClock
        case .takvim: return .icCal
        case .grup: return .icGrup
        case .analiz: return .icBars
        case .rekor: return .icTrophy
        }
    }
}

struct RootView: View {
    @State private var tab: AppTab = .saat
    @State private var month = MonthRef.of(DayKey.key(Date()))
    @State private var day: DayRoute?
    @State private var settingsOpen = false
    @State private var rekorPage: RekorPage?
    @State private var weekPage: String?
    /// Dükkânda açık bölüm (ortam sesleri, profil simgeleri...)
    @State private var shopCategory = "profil"
    @State private var dialog: AppDialog?
    /// HAFTANIN SONUÇLARI (her grup için geçen hafta bir kez, ekranı kaplar)
    @State private var weekResult: GroupWeekRef?
    /// DÜELLO sonucu (ARCADE)
    @State private var duelResult: String?
    /// AYLIK ÖZET: ayın ilk açılışında geçen ay (bir kez, ekranı kaplar); ANALİZ'den açılan ay
    @State private var monthResult: String?
    @State private var monthPage: String?
    /// İLK AÇILIŞ TANITIMI
    @State private var onboarding = Onboarding.pending
    @State private var keyboardUp = false
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.arcade.rawValue
    /// CHRONIE OS: GRUP AYARLARI penceresi açık mı
    @State private var groupSettings = false
    /// CHRONIE OS: GEÇMİŞ HAFTALAR ve seçili hafta (pencerenin başlığı ve ×)
    @State private var groupHistory = false
    @State private var groupHistoryWeek: String?
    /// CHRONIE OS açılış ekranı gösterildi mi. Yalnızca bir kez gösterilir: Chronie OS ilk açıldığında.
    @State private var booted: Bool

    /// CHRONIE OS açılış ekranı bu telefonda gösterildi
    static let osBootSeenKey = "os.acilisGoruldu"

    init() {
        _booted = State(initialValue: AppTheme.current != .os || UserDefaults.standard.bool(forKey: Self.osBootSeenKey))
    }

    private var theme: AppTheme {
        AppTheme.effective(themeRaw)
    }

    var body: some View {
        Group {
            switch theme {
            case .os: osBody
            case .uzay: uzayBody
            case .arcade: arcadeBody
            }
        }
        .overlay {
            // ARCADE'de ekranı kaplar; CHRONIE OS'ta masaüstünde pencere, UZAY'da monitörde açılır
            if let ref = weekResult, theme == .arcade {
                GroupWeekResultOverlay(ref: ref, onClose: closeWeekResult)
                    .transition(.opacity)
                    .id(ref.id)
            }
        }
        .overlay {
            // DÜELLO (1.4, ARCADE): ertesi gün açılışta sonuç
            if let id = duelResult, theme == .arcade {
                DuelResultOverlay(logID: id, onClose: closeDuelResult)
                    .transition(.opacity)
                    .id(id)
            }
        }
        .overlay {
            if let m = monthResult, theme == .arcade {
                MonthResultOverlay(month: m, onClose: closeMonthResult)
                    .transition(.opacity)
                    .id(m)
            }
        }
        .overlay {
            if onboarding {
                OnboardingView {
                    withAnimation(.easeOut(duration: 0.2)) {
                        onboarding = false
                    }
                }
                .transition(.opacity)
            }
        }
        .preferredColorScheme(theme == .os ? .light : .dark)
        .onChange(of: themeRaw) { _, _ in
            // Kilit ekranı ve Dynamic Island da hemen yeni temaya geçsin
            LiveTheme.set(theme.rawValue)
            WidgetPublisher.publish()
            StopwatchEngine.shared.refreshLiveActivity()
            // Sabah hatırlatmasının yazısı temaya göre
            Task { @MainActor in
                await MorningReminder.shared.refresh()
            }
            // CHRONIE OS ilk kez seçilince açılış ekranı bir kez gösterilir
            if theme == .os && !UserDefaults.standard.bool(forKey: Self.osBootSeenKey) {
                booted = false
            }
            // UZAY ilk kez seçilince kalkış gösterisi ana ekranda oynar
            if theme == .uzay && !UserDefaults.standard.bool(forKey: UzayKeys.introDone) {
                selectTab(.saat)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
        .onReceive(GroupSync.shared.$pendingInvite) { invite in
            // Davet bağlantısıyla açıldı: GRUP sekmesi ve KATIL penceresi
            guard let invite = invite else { return }
            GroupSync.shared.pendingInvite = nil
            selectTab(.grup)
            if !invite.member {
                showDialog(.groupJoin(invite.key))
            }
        }
        .onReceive(GroupSync.shared.$notice) { notice in
            guard let notice = notice else { return }
            GroupSync.shared.notice = nil
            showDialog(.notice(notice.title, notice.text))
        }
        .task { @MainActor in
            // CONTINUE? ve NEW HIGH SCORE! denetimi (uygulama açıkken saniyede bir)
            while !Task.isCancelled {
                checkPopups()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    /// ARCADE: siyah ekran, yıldızlar, alttaki sekme çubuğu ve tarama çizgileri
    private var arcadeBody: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if tab == .saat && !settingsOpen {
                StarField()
            }
            VStack(spacing: 18) {
                screen
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if !keyboardUp {
                    // Yazı yazarken klavyenin üstünde durmasın
                    NavBar(tab: tab, onSelect: selectTab)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            if let current = dialog {
                DialogLayer(dismissible: current.dismissible, onClose: closeDialog) {
                    dialogView(current)
                }
                .id(current.id)
            }
            ScanLines()
                .fill(Color.white.opacity(0.035))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    /// UZAY: kokpit, yeşil monitörlü ekranlar ve yolculuk haritası. Pencereler monitörün dışında, ekranın ortasında açılır.
    private var uzayBody: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let ref = weekResult {
                UzayMonitorScreen(tab: .grup, onSelect: { t in
                    closeWeekResult()
                    selectTab(t)
                }) {
                    UzayGroupWeekView(ref: ref, back: "KAPAT", onBack: closeWeekResult, onClose: closeWeekResult)
                }
                .id(ref.id)
            } else if let m = monthResult {
                UzayMonitorScreen(tab: .analiz, onSelect: { t in
                    closeMonthResult()
                    selectTab(t)
                }) {
                    UzayMonthView(month: m, back: "KAPAT", onBack: closeMonthResult, onClose: closeMonthResult)
                }
                .id(m)
            } else {
                uzayScreen
            }
            if let current = dialog {
                uzayDialogLayer(current)
                    .id(current.id)
            }
        }
    }

    @ViewBuilder
    private var uzayScreen: some View {
        switch tab {
        case .saat:
            if settingsOpen {
                UzayMonitorScreen(tab: .saat, onSelect: selectTab) {
                    UzaySettingsView(onBack: { settingsOpen = false }, onDialog: showDialog)
                }
            } else {
                UzayMainScreen(onTab: selectTab, onSettings: { settingsOpen = true }, onMap: openMap)
            }
        case .takvim:
            UzayMonitorScreen(tab: .takvim, onSelect: selectTab) {
                NavLayer(uzay: day != nil, onBack: closeDay) {
                    UzayCalendarView(month: $month) { key in
                        day = DayRoute(key: key, from: .takvim)
                    }
                } top: {
                    if let route = day {
                        UzayDayView(route: route, onBack: closeDay, onDialog: showDialog)
                            .id(route.key)
                    }
                }
            }
        case .rekor:
            UzayMonitorScreen(tab: .rekor, onSelect: selectTab) {
                let inShop = rekorPage == .shopThemes || rekorPage == .shopItems
                NavLayer(uzay: day != nil || rekorPage != nil, swipe: day != nil || !inShop, onBack: {
                    if day != nil {
                        closeDay()
                    } else {
                        rekorPage = nil
                    }
                }) {
                    UzayRecordsView(onOpenDay: { key in
                        day = DayRoute(key: key, from: .rekor)
                    }, onPage: { rekorPage = $0 })
                } top: {
                    if let route = day {
                        UzayDayView(route: route, onBack: closeDay, onDialog: showDialog)
                            .id(route.key)
                    } else {
                        uzayRekorPage
                    }
                }
            }
        case .grup:
            UzayMonitorScreen(tab: .grup, onSelect: selectTab) {
                UzayGroupTab(settings: $groupSettings, onDialog: showDialog)
            }
        case .analiz:
            UzayMonitorScreen(tab: .analiz, onSelect: selectTab) {
                NavLayer(uzay: monthPage != nil || weekPage != nil, onBack: { monthPage = nil; weekPage = nil }) {
                    UzayAnalysisView(onWeek: { weekPage = $0 }, onMonth: { monthPage = $0 })
                } top: {
                    if let m = monthPage {
                        UzayMonthView(month: m, back: "TELEMETRİ", onBack: { monthPage = nil })
                            .id(m)
                    } else if let ws = weekPage {
                        UzayWeeklyView(weekStart: ws, onBack: { weekPage = nil }, onDialog: showDialog)
                            .id(ws)
                    }
                }
            }
        }
    }

    /// UZAY: REKOR'un alt sayfaları (REKOR sayfası arkada)
    @ViewBuilder
    private var uzayRekorPage: some View {
        if rekorPage == .harita {
            UzayMapView(onBack: { rekorPage = nil }, onTestJump: { selectTab(.saat) })
        } else if rekorPage == .badges {
            UzayBadgesView(onBack: { rekorPage = nil }, onBadge: { showDialog(.badge($0)) })
        } else if rekorPage == .done {
            UzayDoneView(onBack: { rekorPage = nil }, onDialog: showDialog)
        } else if rekorPage != nil {
            NavLayer(uzay: rekorPage == .shopThemes || rekorPage == .shopItems, onBack: { rekorPage = .shop }) {
                UzayShopView(onBack: { rekorPage = nil }, onThemes: { rekorPage = .shopThemes },
                             onCategory: openShopCategory, onDialog: showDialog)
            } top: {
                if rekorPage == .shopThemes {
                    UzayShopThemesView(onBack: { rekorPage = .shop }, onDialog: showDialog)
                } else {
                    UzayShopItemsView(category: shopCategory, onBack: { rekorPage = .shop }, onDialog: showDialog)
                        .id(shopCategory)
                }
            }
        }
    }

    /// UZAY pencereleri (silme ve gruptan çıkma gibi onaylarda kırmızı çerçeve)
    private func uzayDialogLayer(_ d: AppDialog) -> some View {
        UzayDialogLayer(dismissible: d.dismissible, danger: d.uzayDanger, onClose: closeDialog) {
            uzayDialogView(d)
        }
    }

    @ViewBuilder
    private func uzayDialogView(_ d: AppDialog) -> some View {
        switch d {
        case .edit(let s):
            UzayDurationDialog(mode: .edit(s), onClose: closeDialog)
        case .add(let key):
            UzayDurationDialog(mode: .add(key), onClose: closeDialog)
        case .delete(let s):
            UzayDeleteDialog(session: s, onClose: closeDialog)
        case .addDone:
            UzayAddDoneDialog(onClose: closeDialog)
        case .deleteDone(let item):
            UzayDeleteDoneDialog(item: item, onClose: closeDialog)
        case .badge(let badge):
            UzayBadgeDialog(badge: badge, onClose: closeDialog)
        case .newBadge(let badge):
            UzayNewBadgeDialog(badge: badge, onBadges: openBadges, onClose: closeDialog)
        case .resetAll:
            UzayResetDialog(onClose: closeDialog, onDialog: showDialog)
        case .restore(let data):
            UzayRestoreDialog(data: data, onClose: closeDialog)
        case .examDate:
            UzayExamDateDialog(onClose: closeDialog)
        case .osWallpaper:
            OSWallpaperDialog(onClose: closeDialog)
        case .notice(let title, let text):
            UzayNoticeDialog(title: title, text: text, onClose: closeDialog)
        case .highScore(let day, let previous):
            UzayHighScoreDialog(day: day, previous: previous, onClose: closeDialog)
        case .continueRun(let due):
            UzayContinueDialog(due: due, onClose: closeDialog)
        case .groupCreate:
            UzayGroupCreateDialog(onClose: closeDialog, onDialog: showDialog)
        case .groupJoin(let key):
            UzayGroupJoinDialog(key: key, onClose: closeDialog, onDialog: showDialog)
        case .icloud:
            UzayNoticeDialog(title: "iCLOUD GEREKLİ", text: GroupError.noAccount.message, onClose: closeDialog)
        case .groupEdit(let g, let f):
            UzayGroupEditDialog(groupID: g, field: f, onClose: closeDialog, onDialog: showDialog)
        case .groupConfirm(let c):
            UzayGroupConfirmDialog(kind: c, onClose: closeDialog, onDialog: showDialog)
        case .groupMember(let g, let m):
            UzayGroupMemberDialog(groupID: g, memberID: m, onClose: closeDialog, onDialog: showDialog)
        case .buy(let item):
            UzayBuyDialog(itemID: item, onClose: closeDialog)
        case .themeLocked(let item):
            UzayThemeLockedDialog(itemID: item, onShop: openShopThemes, onClose: closeDialog)
        case .reminderAsk:
            UzayReminderAskDialog(onClose: closeDialog)
        case .reminderBlocked:
            UzayReminderBlockedDialog(onClose: closeDialog)
        case .course(let id):
            UzayCourseDialog(courseID: id, onClose: closeDialog, onDialog: showDialog)
        case .addCourse:
            UzayAddCourseDialog(onClose: closeDialog)
        case .groupGoal(let g):
            UzayGroupGoalDialog(groupID: g, onClose: closeDialog)
        }
    }

    /// CHRONIE OS: krem masaüstü, pencereler ve alttaki görev çubuğu.
    /// Saat dışındaki ekranlar şimdilik ARCADE görünümünde, bir pencerenin içinde durur.
    private var osBody: some View {
        ZStack {
            OSWallpaper()
            VStack(spacing: 8) {
                osScreen
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
                if !keyboardUp {
                    OSTaskbar(tab: tab, settingsOpen: settingsOpen, onSelect: selectTab, onSettings: toggleSettings)
                }
            }
            if let current = dialog {
                OSDialogLayer(dismissible: current.dismissible, onClose: closeDialog) {
                    osDialogView(current)
                }
                .id(current.id)
            }
            if let ref = weekResult {
                OSGroupWeekResultOverlay(ref: ref, onClose: closeWeekResult)
                    .id(ref.id)
                    .zIndex(5)
            } else if let m = monthResult {
                OSMonthResultOverlay(month: m, onClose: closeMonthResult)
                    .id(m)
                    .zIndex(5)
            }
            if !booted {
                OSBootScreen {
                    UserDefaults.standard.set(true, forKey: Self.osBootSeenKey)
                    withAnimation(.easeOut(duration: 0.15)) {
                        booted = true
                    }
                }
                .transition(.opacity)
                .zIndex(10)
            }
        }
    }

    /// CHRONIE OS: her sekme kendi penceresinde; alt sayfalar başlığı değişen ayrı pencerelerdir.
    /// Pencerenin × düğmesi bir üst sayfaya, en üstteyse ana ekrana döner.
    @ViewBuilder
    private var osScreen: some View {
        switch tab {
        case .saat:
            osNav(open: settingsOpen, onBack: { settingsOpen = false }) {
                OSStopwatchWindow(onOpen: openShortcut, onDialog: showDialog)
            } top: {
                OSWindow(title: "AYARLAR", icon: .osLogo, onClose: { settingsOpen = false }) {
                    OSSettingsView(onDialog: showDialog)
                }
            }
        case .takvim:
            osNav(open: day != nil, onBack: closeDay) {
                OSWindow(title: "TAKVİM", icon: .osCal, onClose: { selectTab(.saat) }) {
                    OSCalendarView(month: $month) { key in
                        day = DayRoute(key: key, from: .takvim)
                    }
                }
            } top: {
                if let route = day {
                    OSWindow(title: DayFormat.long(route.key), icon: .osCal, onClose: closeDay) {
                        OSDayView(route: route, onDialog: showDialog)
                            .id(route.key)
                    }
                }
            }
        case .analiz:
            osNav(open: monthPage != nil || weekPage != nil, onBack: { monthPage = nil; weekPage = nil }) {
                OSWindow(title: "ANALİZ", icon: .osChart, onClose: { selectTab(.saat) }) {
                    OSAnalysisView(onWeek: { weekPage = $0 }, onMonth: { monthPage = $0 })
                }
            } top: {
                if let m = monthPage {
                    OSWindow(title: MonthSummary.title(m), icon: .osChart, onClose: { monthPage = nil }) {
                        OSMonthSummaryView(month: m)
                            .id(m)
                    }
                } else if let ws = weekPage {
                    OSWindow(title: DayFormat.weekRange(ws), icon: .osChart, onClose: { weekPage = nil }) {
                        OSWeekView(weekStart: ws, onDialog: showDialog)
                    }
                }
            }
        case .rekor:
            let inShop = rekorPage == .shopThemes || rekorPage == .shopItems
            osNav(open: day != nil || rekorPage != nil, swipe: day != nil || !inShop, onBack: {
                if day != nil {
                    closeDay()
                } else {
                    rekorPage = nil
                }
            }) {
                OSWindow(title: "REKOR", icon: .osTrophy, onClose: { selectTab(.saat) }) {
                    OSRecordsView(onOpenDay: { key in
                        day = DayRoute(key: key, from: .rekor)
                    }, onPage: { rekorPage = $0 })
                }
            } top: {
                if let route = day {
                    OSWindow(title: DayFormat.long(route.key), icon: .osCal, onClose: closeDay) {
                        OSDayView(route: route, onDialog: showDialog)
                            .id(route.key)
                    }
                } else if rekorPage == .badges {
                    OSWindow(title: "ROZETLER", icon: .osTrophy, onClose: { rekorPage = nil }) {
                        OSBadgesView(onBadge: { showDialog(.badge($0)) })
                    }
                } else if rekorPage == .done {
                    OSWindow(title: "BİTİRDİKLERİM", icon: .osTrophy, onClose: { rekorPage = nil }) {
                        OSDoneView(onDialog: showDialog)
                    }
                } else if rekorPage != nil {
                    osNav(open: inShop, onBack: { rekorPage = .shop }) {
                        OSWindow(title: "DÜKKAN", icon: .osBag, onClose: { rekorPage = nil }) {
                            OSShopView(onThemes: { rekorPage = .shopThemes }, onCategory: openShopCategory,
                                       onDialog: showDialog)
                        }
                    } top: {
                        if rekorPage == .shopThemes {
                            OSWindow(title: "TEMALAR", icon: .osBag, onClose: { rekorPage = .shop }) {
                                OSShopThemesView(onDialog: showDialog)
                            }
                        } else {
                            OSWindow(title: ShopCatalog.category(shopCategory)?.name ?? "DÜKKAN", icon: .osBag,
                                     onClose: { rekorPage = .shop }) {
                                OSShopItemsView(category: shopCategory, onDialog: showDialog)
                                    .id(shopCategory)
                            }
                        }
                    }
                }
            }
        case .grup:
            OSWindow(title: groupWindowTitle, icon: .osGrup, onClose: closeGroupWindow) {
                OSGroupTab(settings: $groupSettings, history: $groupHistory, historyWeek: $groupHistoryWeek,
                           onDialog: showDialog)
            }
        }
    }

    private var groupWindowTitle: String {
        if groupSettings {
            return "GRUP AYARLARI"
        }
        if groupHistoryWeek != nil {
            return "HAFTALIK RAPOR"
        }
        return groupHistory ? "GEÇMİŞ HAFTALAR" : "GRUP"
    }

    private func closeGroupWindow() {
        if groupSettings {
            groupSettings = false
        } else if groupHistoryWeek != nil {
            groupHistoryWeek = nil
        } else if groupHistory {
            groupHistory = false
        } else {
            selectTab(.saat)
        }
    }

    @ViewBuilder
    private func osDialogView(_ d: AppDialog) -> some View {
        switch d {
        case .edit(let s):
            OSDurationDialog(mode: .edit(s), onClose: closeDialog)
        case .add(let key):
            OSDurationDialog(mode: .add(key), onClose: closeDialog)
        case .delete(let s):
            OSDeleteDialog(session: s, onClose: closeDialog)
        case .addDone:
            OSAddDoneDialog(onClose: closeDialog)
        case .deleteDone(let item):
            OSDeleteDoneDialog(item: item, onClose: closeDialog)
        case .badge(let badge):
            OSBadgeDialog(badge: badge, onClose: closeDialog)
        case .newBadge(let badge):
            OSNewBadgeDialog(badge: badge, onBadges: openBadges, onClose: closeDialog)
        case .resetAll:
            OSResetDialog(onClose: closeDialog, onDialog: showDialog)
        case .restore(let data):
            OSRestoreDialog(data: data, onClose: closeDialog)
        case .examDate:
            OSExamDateDialog(onClose: closeDialog)
        case .osWallpaper:
            OSWallpaperDialog(onClose: closeDialog)
        case .notice(let title, let text):
            OSNoticeDialog(title: title, text: text, onClose: closeDialog)
        case .highScore(let day, let previous):
            OSHighScoreDialog(day: day, previous: previous, onClose: closeDialog)
        case .continueRun(let due):
            OSContinueDialog(due: due, onClose: closeDialog)
        case .groupCreate:
            OSGroupCreateDialog(onClose: closeDialog, onDialog: showDialog)
        case .groupJoin(let key):
            OSGroupJoinDialog(key: key, onClose: closeDialog, onDialog: showDialog)
        case .icloud:
            OSNoticeDialog(title: "iCLOUD GEREKLİ", text: GroupError.noAccount.message, onClose: closeDialog)
        case .groupEdit(let g, let f):
            OSGroupEditDialog(groupID: g, field: f, onClose: closeDialog, onDialog: showDialog)
        case .groupConfirm(let c):
            OSGroupConfirmDialog(kind: c, onClose: closeDialog, onDialog: showDialog)
        case .groupMember(let g, let m):
            OSGroupMemberDialog(groupID: g, memberID: m, onClose: closeDialog, onDialog: showDialog)
        case .buy(let item):
            OSBuyDialog(itemID: item, onClose: closeDialog)
        case .themeLocked(let item):
            OSNoticeDialog(title: "KİLİTLİ TEMA",
                           text: "\(ShopCatalog.theme(shopID: item)?.osName ?? "Bu") temasını Rekor > Dükkân'dan alabilirsin.",
                           onClose: closeDialog)
        case .reminderAsk:
            OSReminderAskDialog(onClose: closeDialog)
        case .reminderBlocked:
            OSReminderBlockedDialog(onClose: closeDialog)
        case .course(let id):
            OSCourseDialog(courseID: id, onClose: closeDialog, onDialog: showDialog)
        case .addCourse:
            OSAddCourseDialog(onClose: closeDialog)
        case .groupGoal(let g):
            OSGroupGoalDialog(groupID: g, onClose: closeDialog)
        }
    }

    /// Görev çubuğundaki Chronie logosu: Ayarlar'ı açar, açıksa kapatır.
    private func toggleSettings() {
        if tab == .saat && settingsOpen {
            settingsOpen = false
        } else {
            selectTab(.saat)
            settingsOpen = true
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch tab {
        case .saat:
            NavLayer(open: settingsOpen, onBack: { settingsOpen = false }) {
                StopwatchScreen(onOpen: openShortcut, onSettings: { settingsOpen = true })
            } top: {
                SettingsScreen(onBack: { settingsOpen = false }, onDialog: showDialog)
            }
        case .takvim:
            NavLayer(open: day != nil, onBack: closeDay) {
                CalendarScreen(month: $month) { key in
                    day = DayRoute(key: key, from: .takvim)
                }
            } top: {
                if let route = day {
                    DayScreen(route: route, onBack: closeDay, onDialog: showDialog)
                        .id(route.key)
                }
            }
        case .analiz:
            NavLayer(open: monthPage != nil || weekPage != nil,
                     onBack: { monthPage = nil; weekPage = nil }) {
                AnalysisScreen(onWeek: { weekPage = $0 }, onMonth: { monthPage = $0 })
            } top: {
                if let m = monthPage {
                    MonthSummaryScreen(month: m, onBack: { monthPage = nil })
                } else if let ws = weekPage {
                    WeeklyScreen(weekStart: ws, onBack: { weekPage = nil }, onDialog: showDialog)
                }
            }
        case .rekor:
            let inShop = rekorPage == .shopThemes || rekorPage == .shopItems
            NavLayer(open: day != nil || rekorPage != nil, swipe: day != nil || !inShop, onBack: {
                if day != nil {
                    closeDay()
                } else {
                    rekorPage = nil
                }
            }) {
                RecordsScreen(onOpenDay: { key in
                    day = DayRoute(key: key, from: .rekor)
                }, onPage: { rekorPage = $0 })
            } top: {
                if let route = day {
                    DayScreen(route: route, onBack: closeDay, onDialog: showDialog)
                        .id(route.key)
                } else if rekorPage == .badges {
                    BadgesScreen(onBack: { rekorPage = nil }, onBadge: { showDialog(.badge($0)) })
                } else if rekorPage == .done {
                    DoneScreen(onBack: { rekorPage = nil }, onDialog: showDialog)
                } else if rekorPage != nil {
                    NavLayer(open: inShop, onBack: { rekorPage = .shop }) {
                        ShopScreen(onBack: { rekorPage = nil }, onThemes: { rekorPage = .shopThemes },
                                   onCategory: openShopCategory, onDialog: showDialog)
                    } top: {
                        if rekorPage == .shopThemes {
                            ShopThemesScreen(onBack: { rekorPage = .shop }, onDialog: showDialog)
                        } else {
                            ShopItemsScreen(category: shopCategory, onBack: { rekorPage = .shop }, onDialog: showDialog)
                                .id(shopCategory)
                        }
                    }
                }
            }
        case .grup:
            GroupTab(onDialog: showDialog, onStopwatch: { selectTab(.saat) })
        }
    }

    @ViewBuilder
    private func dialogView(_ d: AppDialog) -> some View {
        switch d {
        case .edit(let s):
            DurationDialog(mode: .edit(s), onClose: closeDialog)
        case .add(let key):
            DurationDialog(mode: .add(key), onClose: closeDialog)
        case .delete(let s):
            DeleteDialog(session: s, onClose: closeDialog)
        case .addDone:
            AddDoneDialog(onClose: closeDialog)
        case .deleteDone(let item):
            DeleteDoneDialog(item: item, onClose: closeDialog)
        case .badge(let badge):
            BadgeDialog(badge: badge, onClose: closeDialog)
        case .newBadge(let badge):
            NewBadgeDialog(badge: badge, onBadges: openBadges, onClose: closeDialog)
        case .resetAll:
            ResetDialog(onClose: closeDialog, onDialog: showDialog)
        case .restore(let data):
            RestoreDialog(data: data, onClose: closeDialog)
        case .examDate:
            ExamDateDialog(onClose: closeDialog)
        case .osWallpaper:
            OSWallpaperDialog(onClose: closeDialog)
        case .notice(let title, let text):
            NoticeDialog(title: title, text: text, onClose: closeDialog)
        case .highScore(let day, let previous):
            HighScoreDialog(day: day, previous: previous, onClose: closeDialog)
        case .continueRun(let due):
            ContinueDialog(due: due, onClose: closeDialog)
        case .groupCreate:
            GroupCreateDialog(onClose: closeDialog, onDialog: showDialog)
        case .groupJoin(let key):
            GroupJoinDialog(key: key, onClose: closeDialog, onDialog: showDialog)
        case .icloud:
            ICloudDialog(onClose: closeDialog)
        case .groupEdit(let g, let f):
            GroupEditDialog(groupID: g, field: f, onClose: closeDialog, onDialog: showDialog)
        case .groupConfirm(let c):
            GroupConfirmDialog(kind: c, onClose: closeDialog, onDialog: showDialog)
        case .groupMember(let g, let m):
            GroupMemberDialog(groupID: g, memberID: m, onClose: closeDialog, onDialog: showDialog)
        case .buy(let item):
            BuyDialog(itemID: item, onClose: closeDialog)
        case .themeLocked(let item):
            ThemeLockedDialog(itemID: item, onShop: openShopThemes, onClose: closeDialog)
        case .reminderAsk:
            ReminderAskDialog(onClose: closeDialog)
        case .reminderBlocked:
            ReminderBlockedDialog(onClose: closeDialog)
        case .course(let id):
            CourseDialog(courseID: id, onClose: closeDialog, onDialog: showDialog)
        case .addCourse:
            AddCourseDialog(onClose: closeDialog)
        case .groupGoal(let g):
            GroupGoalDialog(groupID: g, onClose: closeDialog)
        }
    }

    /// Alttaki sekme düğmeleri: sekmenin ana sayfasına döner.
    private func selectTab(_ item: AppTab) {
        hideKeyboard()
        dialog = nil
        day = nil
        settingsOpen = false
        groupSettings = false
        groupHistory = false
        groupHistoryWeek = nil
        rekorPage = nil
        weekPage = nil
        monthPage = nil
        if item == .takvim {
            month = MonthRef.of(DayKey.key(Date()))
        }
        tab = item
    }

    /// Kronometre ekranındaki kısayollar: BUGÜN bugünün sayfasını açar.
    private func openShortcut(_ target: AppTab) {
        day = nil
        rekorPage = nil
        if target == .takvim {
            let today = DayKey.key(Date())
            month = MonthRef.of(today)
            day = DayRoute(key: today, from: .saat)
        }
        tab = target
    }

    private func closeDay() {
        hideKeyboard()
        guard let route = day else { return }
        day = nil
        if route.from == .saat {
            tab = .saat
        } else if route.from == .takvim {
            month = MonthRef.of(route.key)
        }
    }

    /// AYLIK ÖZET kapanınca o ay için bir daha gösterilmez
    private func closeMonthResult() {
        if let m = monthResult {
            MonthResults.markShown(m)
        }
        monthResult = nil
    }

    /// CHRONIE OS: alt pencere üstte, ana pencere arkada (kaydırarak geri)
    private func osNav<B: View, T: View>(open: Bool, swipe: Bool = true, onBack: @escaping () -> Void,
                                         @ViewBuilder base: () -> B, @ViewBuilder top: () -> T) -> some View {
        NavLayer(open: open, swipe: swipe, inset: 8, backdrop: AnyView(Color.clear), style: .window, onBack: onBack,
                 base: base, top: top)
    }

    private func closeDuelResult() {
        if let id = duelResult {
            StopwatchEngine.shared.markDuelSeen(id)
        }
        duelResult = nil
    }

    /// HAFTANIN SONUÇLARI kapanınca bu hafta bu grup için bir daha gösterilmez
    private func closeWeekResult() {
        if let ref = weekResult {
            GroupResults.markShown(ref)
        }
        weekResult = nil
    }

    private func showDialog(_ d: AppDialog) {
        hideKeyboard()
        dialog = d
    }

    private func closeDialog() {
        dialog = nil
    }

    /// YENİ ROZET penceresindeki ROZETLER: Rekor sekmesindeki rozetler sayfası
    private func openBadges() {
        selectTab(.rekor)
        rekorPage = .badges
    }

    /// UZAY ana ekranındaki sol gösterge: yolculuk haritası (REKOR sekmesinde)
    private func openMap() {
        selectTab(.rekor)
        rekorPage = .harita
    }

    /// Dükkânın bir bölümü
    private func openShopCategory(_ id: String) {
        shopCategory = id
        rekorPage = .shopItems
    }

    /// KİLİTLİ TEMA penceresindeki DÜKKANA GİT: dükkânın temalar sayfası
    private func openShopThemes() {
        selectTab(.rekor)
        rekorPage = .shopThemes
    }

    /// Kronometre 4 saattir durmadan çalışıyorsa CONTINUE?, bugün rekor kırıldıysa NEW HIGH SCORE!,
    /// yeni bir rozet kazanıldıysa YENİ ROZET (pencereler üst üste binmez, sırayla gelir).
    private func checkPopups() {
        // Puan eksiye düşüp geri kilitlenen tema seçiliyse ARCADE'e dön
        if let current = AppTheme(rawValue: themeRaw), !current.unlocked {
            themeRaw = AppTheme.arcade.rawValue
        }
        guard dialog == nil, weekResult == nil, monthResult == nil, duelResult == nil, !onboarding else { return }
        let engine = StopwatchEngine.shared
        let now = Date()
        if let due = engine.continueDue(at: now) {
            showDialog(.continueRun(due))
            Feedback.shared.fire(.continueAsk)
            return
        }
        if let hs = engine.pendingHighScore(at: now) {
            engine.markHighScoreShown(hs.day)
            showDialog(.highScore(day: hs.day, previous: hs.previous))
            Feedback.shared.fire(.highScore)
            return
        }
        // Yazı yazılırken araya girmesin
        guard !keyboardUp else { return }
        if let note = UpdateNotes.takePending() {
            showDialog(.notice(note.title, note.text))
            return
        }
        if let gift = BadgeAnnouncer.shared.takeGift() {
            showDialog(.notice("ROZET PUANI", ShopText.badgeGift(count: gift.count, points: gift.points)))
            Feedback.shared.fire(.badge)
            return
        }
        let gone = engine.takeRefunded()
        if !gone.isEmpty {
            showDialog(.notice("PUAN İADESİ", ShopText.refunded(gone)))
            Feedback.shared.notify(.success)
            return
        }
        let lost = engine.takeRelocked()
        if !lost.isEmpty {
            showDialog(.notice("PUAN EKSİYE DÜŞTÜ", ShopText.relocked(lost)))
            Feedback.shared.notify(.warning)
            return
        }
        // HAFTANIN SONUÇLARI: geçen hafta biten grup yarışı (her grup için bir kez)
        if let ref = GroupResults.pending(engine, now: now) {
            hideKeyboard()
            weekResult = ref
            if let w = engine.groupWeek(ref.gid, ref.ws),
               GroupWeekBoard(week: w, engine: engine, blocked: GroupSync.shared.blocked).iWon {
                Feedback.shared.fire(.highScore)
            } else {
                Feedback.shared.fire(.badge)
            }
            return
        }
        // DÜELLO (1.4, ARCADE): biten düellonun sonucu (bir kez)
        if theme == .arcade, let id = DuelCenter.pendingResult(engine: engine, now: now) {
            hideKeyboard()
            duelResult = id
            if engine.data.duelLog?.first(where: { $0.id == id })?.r == "w" {
                Feedback.shared.fire(.highScore)
            } else {
                Feedback.shared.fire(.badge)
            }
            return
        }
        // AYLIK ÖZET: ayın ilk açılışında geçen ay
        if let m = MonthResults.pending(engine, now: now) {
            hideKeyboard()
            monthResult = m
            Feedback.shared.fire(.badge)
            return
        }
        // SABAH HATIRLATMASI: en az bir haftalık kayıt olunca bir kez sorulur
        if MorningReminder.shared.takeAsk() {
            showDialog(.reminderAsk)
            return
        }
        if let badge = BadgeAnnouncer.shared.next(engine, now: now) {
            showDialog(.newBadge(badge))
            Feedback.shared.fire(.badge)
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

struct NavBar: View {
    let tab: AppTab
    let onSelect: (AppTab) -> Void
    /// DÜELLO (1.4): cevap bekleyen davet ya da görülmemiş sonuç varsa GRUP'ta kırmızı nokta
    @ObservedObject private var groups = GroupSync.shared
    @ObservedObject private var engine = StopwatchEngine.shared

    var body: some View {
        let dot = DuelCenter.inbox(gid: nil, engine: engine, now: Date()) > 0
        VStack(spacing: 0) {
            Rectangle()
                .fill(Pal.red)
                .frame(height: 3)
            HStack(spacing: 4) {
                ForEach(AppTab.allCases) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        VStack(spacing: 9) {
                            PixelArt(sprite: item.icon, unit: 3, tint: item == tab ? Pal.yellow : Pal.grey)
                                .overlay(alignment: .topTrailing) {
                                    if item == .grup && dot {
                                        Rectangle()
                                            .fill(Pal.red)
                                            .frame(width: 8, height: 8)
                                            .offset(x: 8, y: -5)
                                    }
                                }
                            Text(item.label)
                                .font(.pixel(8))
                                .foregroundColor(item == tab ? Pal.yellow : Pal.grey)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item == .grup && dot ? "GRUP, yeni düello" : item.label)
                    .accessibilityAddTraits(item == tab ? AccessibilityTraits.isSelected : [])
                }
            }
            .padding(.top, 12)
        }
    }
}

/// Yazının arkasında sert piksel gölge (web sürümündeki text-shadow).
struct ShadowText: View {
    let text: String
    let size: CGFloat
    let color: Color
    let shadow: Color
    let offset: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(text).font(.pixel(size)).foregroundColor(shadow).offset(x: offset, y: offset)
            Text(text).font(.pixel(size)).foregroundColor(color)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// Kronometre ekranındaki yıldızlar (tasarımdaki 393x852 ekrana göre konumlar).
struct StarField: View {
    private static let stars: [(CGFloat, CGFloat, CGFloat, UInt32)] = [
        (28, 118, 3, 0xffffff), (96, 176, 2, 0x8c8ca8), (346, 140, 3, 0xffd400), (300, 236, 2, 0xffffff),
        (46, 300, 2, 0x23d5ff), (352, 446, 3, 0xffffff), (24, 452, 2, 0x8c8ca8), (332, 508, 2, 0xff3b3b),
        (74, 548, 3, 0xffffff), (262, 560, 2, 0x8c8ca8), (200, 128, 2, 0xffffff), (160, 500, 2, 0x23d5ff),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<Self.stars.count, id: \.self) { i in
                let s = Self.stars[i]
                Rectangle()
                    .fill(Color(rgb: s.3))
                    .frame(width: s.2, height: s.2)
                    .position(x: s.0 / 393 * geo.size.width + s.2 / 2,
                              y: s.1 / 852 * geo.size.height + s.2 / 2)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
