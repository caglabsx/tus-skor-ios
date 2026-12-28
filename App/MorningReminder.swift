import Combine
import SwiftUI
import UIKit
import UserNotifications

/// SABAH HATIRLATMASI: Bir gün, son 4 haftadaki günlük ortalamanın yarısından az çalışılırsa ertesi sabah
/// 09:00'da bir bildirim gelir. Bildirimler telefonda kurulur; hiçbir yere bilgi gitmez.
///
/// Uygulama açılınca, arkaya geçerken, kayıtlar değişince ve kilit ekranı düğmesine basılınca önümüzdeki
/// sabahlar yeniden kurulur:
/// - Bugün düşük kalırsa yarın 09:00 (bugünkü süreyle).
/// - Uygulama hiç açılmazsa sonraki günler sıfır sayılır: en fazla 3 sabah üst üste gelir, sonra susar.
/// - Saat 09:00'dan önceyse dünkü hatırlatma bu sabah için yeniden kurulur; bu sabah izin işaretlendiyse
///   ya da çalışmaya başlandıysa kaldırılır.
/// Gelmez: o gün izin günüyse, son 4 haftada 7 günden az kayıt varsa ya da ortalama 1 dakikadan azsa.
@MainActor
final class MorningReminder: ObservableObject {
    static let shared = MorningReminder()

    /// iPhone'un bildirim izni
    @Published private(set) var status: UNAuthorizationStatus = .notDetermined
    /// İzin durumu en az bir kez okundu mu
    @Published private(set) var known = false

    /// Hatırlatmanın saati
    static let hour = 9
    /// Uygulama açılmazsa en fazla kaç sabah üst üste gelir
    static let mornings = 3
    /// Ortalama için son 4 haftada en az bu kadar gün
    static let minDays = 7

    private enum Key {
        /// İzin penceresi (ya da iPhone'un izin sorusu) soruldu mu
        static let asked = "hatirlatma.soruldu"
    }

    /// Bildirim kimlikleri: "sabah-2026-12-20" (geleceği gün), TestFlight denemesi "sabah-test"
    private static let prefix = "sabah-"
    private static let testID = "sabah-test"

    private var hooked = false
    private var bag = Set<AnyCancellable>()
    /// İzin penceresi için son bakış (saniyede bir hesaplamasın)
    private var lastAskCheck = Date.distantPast

    /// Ayarlar'daki anahtar (iPhone'un izni ayrı)
    var enabled: Bool {
        get { UserDefaults.standard.object(forKey: SettingsKey.reminder) as? Bool ?? false }
        set {
            objectWillChange.send()
            UserDefaults.standard.set(newValue, forKey: SettingsKey.reminder)
        }
    }

    /// Ayarlar'daki anahtar açık görünsün mü: istenmiş ve iPhone'da bildirimler kapatılmamış
    var isOn: Bool {
        enabled && status != .denied
    }

    private var allowed: Bool {
        status == .authorized || status == .provisional || status == .ephemeral
    }

    // MARK: Kurulum

    /// Uygulama açılırken, GroupSync.start()'tan sonra: bildirim uygulama açıkken de görünsün; kayıtlar
    /// değişince ve kilit ekranı düğmesine basılınca hatırlatmalar yeniden kurulsun.
    func start() {
        guard !hooked else { return }
        hooked = true
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
        let engine = StopwatchEngine.shared
        // Kilit ekranı düğmesi uygulamayı arkada açar ve bunu bekler: iPhone uygulamayı uyutmadan kurulur
        let previous = engine.onStateChange
        engine.onStateChange = {
            await previous?()
            await MorningReminder.shared.refresh()
        }
        engine.$data
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { _ in
                Task { @MainActor in
                    await MorningReminder.shared.refresh()
                }
            }
            .store(in: &bag)
    }

    /// İzni okur ve hatırlatmaları yeniden kurar
    func refresh() async {
        let s = await Self.fetchStatus()
        if status != s {
            status = s
        }
        if !known {
            known = true
        }
        submit()
    }

    /// Kurulu hatırlatmaları kaldırıp yenilerini kurar. Araya başka iş girmesin diye beklemeden yapılır.
    private func submit() {
        let center = UNUserNotificationCenter.current()
        let today = DayKey.key(Date())
        center.removePendingNotificationRequests(withIdentifiers: (-1...9).map { Self.prefix + DayKey.add(today, $0) })
        center.removePendingNotificationRequests(withIdentifiers: (-1...1).map { Self.eveningPrefix + DayKey.add(today, $0) })
        guard allowed else { return }
        let engine = StopwatchEngine.shared
        let snap = engine.snapshot(at: Date())
        if enabled {
            var items = Self.plan(snap, running: engine.phase == .running, theme: AppTheme.current)
            // DÜELLO (1.4): düello sabahları aynı anahtarla gelir; o sabah hatırlatma varsa ona eklenir
            let now = Date()
            let early = Calendar.current.component(.hour, from: now) < Self.hour
            for (day, rivals) in DuelCenter.reminderDays(engine: engine, now: now) {
                guard day > today || early else { continue }
                let line = "Bugün düellon var: \(rivals). Kronometreyi başlat, geride kalma!"
                if let i = items.firstIndex(where: { $0.day == day }) {
                    items[i] = Item(day: day, title: items[i].title, body: items[i].body + "\n" + line)
                } else {
                    items.append(Item(day: day, title: "BUGÜN DÜELLO VAR!", body: line))
                }
            }
            for item in items {
                center.add(Self.request(item), withCompletionHandler: nil)
            }
        }
        if eveningEnabled, let r = Self.eveningRequest(snap, running: engine.phase == .running, theme: AppTheme.current) {
            center.add(r, withCompletionHandler: nil)
        }
    }

    // MARK: İzin

    /// İzin penceresi açılsın mı: ayar açık, iPhone henüz sormamış, pencere daha önce cevaplanmamış ve
    /// hatırlatmanın işleyeceği kadar kayıt var. EVET ya da HAYIR denince bir daha açılmaz.
    func takeAsk() -> Bool {
        guard known, enabled, status == .notDetermined, !UserDefaults.standard.bool(forKey: Key.asked) else {
            return false
        }
        let now = Date()
        guard now.timeIntervalSince(lastAskCheck) >= 60 else { return false }
        lastAskCheck = now
        return Self.baseline(StopwatchEngine.shared.snapshot(at: now)) != nil
    }

    /// İzin penceresinde HAYIR
    func decline() {
        UserDefaults.standard.set(true, forKey: Key.asked)
        enabled = false
        submit()
    }

    /// İzin penceresinde EVET ya da Ayarlar'da açarken: iPhone'un kendi izin sorusu (yalnızca bir kez çıkar)
    @discardableResult
    func requestPermission() async -> Bool {
        UserDefaults.standard.set(true, forKey: Key.asked)
        enabled = true
        let granted = await Self.askSystem()
        await refresh()
        return granted
    }

    /// Ayarlar'daki anahtara dokununca. iPhone'da bildirimler kapalıysa true döner (iPhone Ayarları penceresi).
    func toggle() async -> Bool {
        if isOn {
            enabled = false
            submit()
            return false
        }
        switch status {
        case .denied:
            enabled = true
            return true
        case .notDetermined:
            await requestPermission()
            return false
        default:
            enabled = true
            await refresh()
            return false
        }
    }

    /// Yalnızca TestFlight: 5 saniye sonra örnek hatırlatma. İzin yoksa false döner.
    func sendTest() async -> Bool {
        if status == .notDetermined {
            await requestPermission()
        }
        guard allowed else { return false }
        let s = StopwatchEngine.shared.snapshot(at: Date())
        let base = Self.baseline(s)
        // Ortalama henüz yoksa örnek sayılar: dün 1 sa 10 dk, ortalama 5 sa 20 dk
        let seconds = base == nil ? 4200 : s.total(DayKey.add(s.today, -1))
        let text = Self.texts(theme: AppTheme.current, seconds: seconds, avg: base ?? 19_200)
        let content = UNMutableNotificationContent()
        content.title = text.title
        content.body = text.body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.testID, content: content,
                                                                     trigger: trigger),
                                               withCompletionHandler: nil)
        return true
    }

    private nonisolated static func fetchStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { cont in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                cont.resume(returning: settings.authorizationStatus)
            }
        }
    }

    private nonisolated static func askSystem() async -> Bool {
        await withCheckedContinuation { cont in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                cont.resume(returning: granted)
            }
        }
    }

    // MARK: Hesap

    /// Kurulacak bir hatırlatma
    struct Item: Equatable {
        /// Bildirimin geleceği gün
        let day: String
        let title: String
        let body: String
    }

    /// Son 4 haftanın günlük ortalaması (dünden geriye 28 gün, izin günleri hariç); en az 7 gün ve
    /// 1 dakika yoksa nil
    static func baseline(_ s: StatsSnapshot) -> Double? {
        var sum = 0
        var n = 0
        var d = DayKey.add(s.today, -28)
        while d < s.today {
            if s.counted(d) {
                sum += s.total(d)
                n += 1
            }
            d = DayKey.add(d, 1)
        }
        guard n >= minDays else { return nil }
        let avg = Double(sum) / Double(n)
        return avg >= 60 ? avg : nil
    }

    /// Bu sabahki (saat 09:00'dan önceyse) ve önümüzdeki en fazla 3 sabahın hatırlatmaları
    static func plan(_ s: StatsSnapshot, running: Bool, theme: AppTheme) -> [Item] {
        guard let avg = baseline(s) else { return [] }
        let limit = avg / 2
        let today = s.today
        var out: [Item] = []
        // Dün düşük kaldıysa bu sabah: bu sabah izin işaretlenmediyse ve çalışmaya başlanmadıysa
        let yesterday = DayKey.add(today, -1)
        let early = Calendar.current.component(.hour, from: s.now) < hour
        if early && !running && s.total(today) == 0 && !s.isIzin(today) && s.counted(yesterday)
            && Double(s.total(yesterday)) < limit {
            let t = texts(theme: theme, seconds: s.total(yesterday), avg: avg)
            out.append(Item(day: today, title: t.title, body: t.body))
        }
        // Bugün ve uygulama açılmazsa sonraki iki gün (sıfır sayılır)
        for k in 0..<mornings {
            let day = DayKey.add(today, k)
            let seconds = k == 0 ? s.total(today) : 0
            if k == 0 && (s.isIzin(today) || Double(seconds) >= limit) {
                continue
            }
            let t = texts(theme: theme, seconds: seconds, avg: avg)
            out.append(Item(day: DayKey.add(day, 1), title: t.title, body: t.body))
        }
        return out
    }

    /// Temaya göre başlık ve yazı: "Dün 1 sa 10 dk çalıştın, ortalaman 5 sa 20 dk. Bugün toparlayalım mı?"
    static func texts(theme: AppTheme, seconds: Int, avg: Double) -> (title: String, body: String) {
        let done = OSDuration.text(seconds)
        let usual = OSDuration.text(Int(avg))
        let none = seconds < 60
        switch theme {
        case .uzay:
            let first = none ? "Dün motorlar hiç çalışmadı" : "Dün \(done) yol aldın"
            return ("KOKPİTTEN MESAJ", "\(first), günlük ortalaman \(usual). Motorları ısıtalım mı?")
        case .os:
            let first = none ? "Dün hiç çalışmadın" : "Dün \(done) çalıştın"
            return ("Sabah hatırlatması", "\(first), günlük ortalaman \(usual). Bugün telafi edelim mi?")
        case .arcade:
            let first = none ? "Dün hiç çalışmadın" : "Dün \(done) çalıştın"
            return ("YENİ GÜN, YENİ SKOR", "\(first), ortalaman \(usual). Bugün toparlayalım mı?")
        }
    }

    private static func request(_ item: Item) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        let p = DayKey.parts(item.day)
        var when = DateComponents()
        when.year = p.y
        when.month = p.m
        when.day = p.d
        when.hour = hour
        when.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
        return UNNotificationRequest(identifier: prefix + item.day, content: content, trigger: trigger)
    }

    /// iPhone Ayarları'nda Chronie'nin bildirim sayfası
    static var settingsURL: URL? {
        URL(string: UIApplication.openNotificationSettingsURLString)
    }
}

/// Uygulama açıkken gelen bildirim de ekranın üstünde görünsün (TestFlight denemesi ve sabah açıkken)
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}


// MARK: AKŞAM HATIRLATMASI (1.4)

/// Günlük hedefe ulaşılmadıysa akşam 21:00'de kalan süre. Başta kapalı; GÜNLÜK HEDEF kutusundan açılır.
extension MorningReminder {
    static let eveningHour = 21
    fileprivate static let eveningPrefix = "hedef-"

    var eveningEnabled: Bool {
        get { UserDefaults.standard.object(forKey: GoalKeys.evening) as? Bool ?? false }
        set {
            objectWillChange.send()
            UserDefaults.standard.set(newValue, forKey: GoalKeys.evening)
        }
    }

    /// Ayarlar'daki anahtar açık görünsün mü
    var eveningOn: Bool {
        eveningEnabled && status != .denied
    }

    /// Anahtara dokununca. iPhone'da bildirimler kapalıysa true döner (iPhone Ayarları penceresi).
    func toggleEvening() async -> Bool {
        if eveningOn {
            eveningEnabled = false
            submit()
            return false
        }
        switch status {
        case .denied:
            eveningEnabled = true
            return true
        case .notDetermined:
            eveningEnabled = true
            _ = await Self.askSystem()
            await refresh()
            return false
        default:
            eveningEnabled = true
            await refresh()
            return false
        }
    }

    /// Bugün 21:00'de gelecek hatırlatma; hedef yoksa, izin günüyse, saat geçtiyse ya da o saate kadar
    /// hedefe ulaşılacaksa yok
    static func eveningRequest(_ s: StatsSnapshot, running: Bool, theme: AppTheme) -> UNNotificationRequest? {
        guard let goal = DailyGoal.target(s.data, for: s.today) else { return nil }
        let p = DayKey.parts(s.today)
        var c = DateComponents()
        c.year = p.y
        c.month = p.m
        c.day = p.d
        c.hour = eveningHour
        c.minute = 0
        guard let fire = DayKey.calendar.date(from: c), fire > s.now else { return nil }
        let mine = s.total(s.today) + (running ? Int(fire.timeIntervalSince(s.now)) : 0)
        guard mine < goal else { return nil }
        let left = OSDuration.text(goal - mine)
        let content = UNMutableNotificationContent()
        switch theme {
        case .uzay:
            content.title = "KOKPİTTEN MESAJ"
            content.body = "Günlük hedefe \(left) kaldı. Son bir sefer?"
        case .os:
            content.title = "Akşam hatırlatması"
            content.body = "Günlük hedefine \(left) kaldı. Son bir oturum?"
        case .arcade:
            content.title = "HEDEF SENİ BEKLİYOR"
            content.body = "Günlük hedefine \(left) kaldı. Son bir oturum?"
        }
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: false)
        return UNNotificationRequest(identifier: eveningPrefix + s.today, content: content, trigger: trigger)
    }
}
