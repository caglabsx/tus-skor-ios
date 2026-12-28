import ActivityKit
import Foundation
import SwiftUI

enum TimerPhase {
    case idle, running, paused
}

/// Kronometrenin beyni: başlat, duraklat, bitir; kayıtları saklar ve kilit ekranını günceller.
/// Kilit ekranındaki düğme de (ToggleTimerIntent) uygulamanın içinde bu nesneyi kullanır.
@MainActor
final class StopwatchEngine: ObservableObject {
    static let shared = StopwatchEngine()

    /// Bundan kısa kayıtlar yanlışlıkla basılmış sayılır (web sürümündeki gibi).
    static let minSessionSeconds = 10

    @Published private(set) var data: StudyData

    /// Uygulamanın kurduğu iş: kronometre durumu değişince gruplara hemen haber verir.
    /// Kilit ekranı düğmesi bunu bekler ki iPhone uygulamayı uyutmadan haber gitsin (widget'ta boş kalır).
    var onStateChange: (() async -> Void)?

    /// RAKİP SATIRI (1.4): kilit ekranındaki sıradaki hedef (uygulama kurar; widget'ta boş kalır)
    var liveRung: (@MainActor (Date) -> (name: String, left: Int)?)?

    /// ANA EKRAN WİDGET'I (1.4): widget'a bırakılan özet (uygulama kurar; widget'ta boş kalır).
    /// Kayıtlar her değiştiğinde yeniden yazılır.
    var widgetFeed: (@MainActor (Date) -> WidgetFeed?)?

    /// Puan eksiye düştüğü için geri kilitlenenler: uygulama bir pencereyle söyler (takeRelocked)
    private(set) var relocked: [ShopPurchase] = []

    /// Dükkândan kalktığı için puanı iade edilenler: uygulama bir pencereyle söyler (takeRefunded)
    private(set) var refunded: [ShopPurchase] = []

    /// ÇIKIŞ ÖNCESİ KAYITLAR silindi; rozet puanları uygulama rozetleri hesaplayınca düzeltilecek (settleCut)
    private(set) var cutPending = false

    /// Kayıt dosyasını en son okuduğumuz ya da yazdığımız an: başka bir süreç yazdıysa farklı olur
    private var diskStamp: Date?

    /// Uygulama açıkken kilit ekranını dakikada bir uygulamadaki duruma eşitleyen iş
    private var liveWatch: Task<Void, Never>?

    private init() {
        var loaded = StudyStore.load()
        if ReleaseCut.cut(&loaded) {
            StudyStore.save(loaded)
            cutPending = true
        }
        data = loaded
        diskStamp = StudyStore.stamp()
    }

    /// Kayıt başka bir süreçte (widget ya da kilit ekranı düğmesi) değiştiyse yeniden okunur.
    @discardableResult
    func reloadIfChangedOnDisk() -> Bool {
        guard let stamp = StudyStore.stamp(), stamp != diskStamp else { return false }
        var fresh = StudyStore.load()
        _ = ReleaseCut.cut(&fresh)
        diskStamp = stamp
        guard fresh != data else { return false }
        data = fresh
        return true
    }

    // MARK: Durum

    var phase: TimerPhase {
        guard let run = data.run, !run.segs.isEmpty else { return .idle }
        return run.isRunning ? .running : .paused
    }

    func activeSeconds(at date: Date) -> Int {
        Int((data.run?.activeMs(now: date.ms) ?? 0) / 1000)
    }

    func dayTotals(at date: Date) -> [String: Int] {
        var totals: [String: Int] = [:]
        for s in data.sessions {
            totals[s.day, default: 0] += s.dur
        }
        for (k, p) in DayMath.split(data.run, now: date.ms) {
            totals[k, default: 0] += Int(p.ms / 1000)
        }
        return totals
    }

    func todayTotal(at date: Date) -> Int {
        dayTotals(at: date)[DayKey.key(date)] ?? 0
    }

    /// Widget özeti için: günün anahtarı, biten süre, süren bölümün o güne düşen başlangıcı, molada mı
    func widgetBasics(at date: Date) -> (day: String, done: Int, since: Date?, paused: Bool) {
        let day = DayKey.key(date)
        let total = todayTotal(at: date)
        guard let run = data.run, run.isRunning, let last = run.segs.last, let begin = last.first ?? nil else {
            return (day, total, nil, phase == .paused)
        }
        let startMs = max(begin, WidgetFeed.dayStart(day).ms)
        let since = Date(timeIntervalSince1970: startMs / 1000)
        let live = max(0, Int(date.timeIntervalSince(since)))
        return (day, max(0, total - live), since, false)
    }

    func hiScore(at date: Date) -> Int {
        dayTotals(at: date).values.max() ?? 0
    }

    // MARK: Takvim ve gün sayfası

    /// İstatistikler kurulum gününden değil, en az 1 dakika kayıt girilen ilk günden başlar (web sürümündeki gibi).
    func firstDay(at date: Date) -> String {
        var totals: [String: Int] = [:]
        for s in data.sessions {
            totals[s.day, default: 0] += s.dur
        }
        var first: String?
        for (k, v) in totals where v >= 60 {
            if let f = first, f <= k { continue }
            first = k
        }
        if let run = data.run, let seg = run.segs.first, let start = seg.first ?? nil {
            let k0 = DayKey.key(ms: start)
            if first == nil || k0 < (first ?? k0) {
                first = k0
            }
        }
        return first ?? DayKey.key(date)
    }

    /// Ortalama: ilk günden dünkü güne kadar, izin günleri hariç (saniye).
    func average(of keys: [String], totals: [String: Int], firstDay: String, today: String) -> Double? {
        var sum = 0
        var n = 0
        for k in keys where k >= firstDay && k < today && !isIzin(k) {
            sum += totals[k] ?? 0
            n += 1
        }
        return n > 0 ? Double(sum) / Double(n) : nil
    }

    func sessions(on key: String) -> [StudySession] {
        data.sessions
            .filter { $0.day == key }
            .sorted { ($0.s ?? $0.at) < ($1.s ?? $1.at) }
    }

    /// Süren kronometrenin o güne düşen parçası
    func livePart(on key: String, at date: Date) -> DayPart? {
        DayMath.split(data.run, now: date.ms)[key]
    }

    func isIzin(_ key: String) -> Bool {
        data.days[key]?.izin == true
    }

    func note(_ key: String) -> String {
        data.days[key]?.note ?? ""
    }

    func setIzin(_ key: String, _ on: Bool) {
        guard ReleaseCut.allows(key) else { return }
        var info = data.days[key] ?? DayInfo()
        info.izin = on ? true : nil
        storeDay(key, info)
    }

    func setNote(_ key: String, _ text: String) {
        guard ReleaseCut.allows(key) else { return }
        var info = data.days[key] ?? DayInfo()
        let t = String(text.prefix(2000))
        info.note = t.isEmpty ? nil : t
        storeDay(key, info)
    }

    func addManual(day: String, seconds: Int) {
        guard seconds > 0, ReleaseCut.allows(day) else { return }
        data.sessions.append(StudySession(id: Self.uid(), day: day, s: nil, e: nil, dur: seconds, k: "man", at: Date().ms))
        persist()
    }

    func setDuration(id: String, seconds: Int) {
        guard seconds > 0, let i = data.sessions.firstIndex(where: { $0.id == id }) else { return }
        data.sessions[i].dur = seconds
        persist()
        checkShop()
    }

    func deleteSession(id: String) {
        data.sessions.removeAll { $0.id == id }
        persist()
        checkShop()
    }

    // MARK: Bitirdiklerim

    /// Eklenme sırasıyla (1. en eski)
    var doneItems: [DoneItem] {
        (data.done ?? []).sorted { $0.at < $1.at }
    }

    func addDone(_ title: String) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        var list = data.done ?? []
        list.append(DoneItem(id: Self.uid(), t: String(t.prefix(80)), at: Date().ms))
        data.done = list
        persist()
    }

    /// 1.4 özellikleri (günlük hedef, dersler) için kayıtları değiştirir ve saklar
    func update(_ change: (inout StudyData) -> Void) {
        change(&data)
        persist()
    }

    func deleteDone(id: String) {
        data.done = (data.done ?? []).filter { $0.id != id }
        persist()
    }

    // MARK: GRUP

    var groups: [GroupMembership] {
        data.groups ?? []
    }

    func addGroup(_ g: GroupMembership) {
        var list = groups.filter { $0.id != g.id }
        list.append(g)
        data.groups = list
        persist()
    }

    func removeGroup(_ id: String) {
        data.groups = groups.filter { $0.id != id }
        persist()
    }

    func updateGroup(_ id: String, _ change: (inout GroupMembership) -> Void) {
        var list = groups
        guard let i = list.firstIndex(where: { $0.id == id }) else { return }
        var g = list[i]
        change(&g)
        guard g != list[i] else { return }
        list[i] = g
        data.groups = list
        persist()
    }

    /// Grup rozeti: ilk kazanıldığı gün saklanır.
    func recordGroupBadge(_ id: String, day: String) {
        var b = data.groupBadges ?? [:]
        if let d = b[id], d <= day { return }
        b[id] = day
        data.groupBadges = b
        persist()
    }

    /// Grupta birinci olunan hafta; toplam birincilik sayısını döndürür.
    func recordGroupWin(_ key: String) -> Int {
        var wins = Set(data.groupWins ?? [])
        if !wins.contains(key) {
            wins.insert(key)
            data.groupWins = wins.sorted()
            persist()
        }
        return wins.count
    }

    // MARK: PROFİL (1.4)

    /// PROFİL VİTRİNİ: seçilen rozetler
    func setShowcase(_ ids: [String]) {
        let list = Array(ids.prefix(3))
        guard data.showcase != list else { return }
        data.showcase = list
        persist()
    }

    /// GÜNÜN ŞAMPİYONU: bir grubun günlerinin birincileri (nil: o gün birinci yok)
    func mergeGroupDays(_ gid: String, _ days: [String: String?]) {
        var all = data.groupDays ?? [:]
        let before = all
        for (k, v) in days {
            let key = "\(gid)|\(k)"
            if let v {
                all[key] = v
            } else {
                all.removeValue(forKey: key)
            }
        }
        guard all != before else { return }
        data.groupDays = all.isEmpty ? nil : all
        persist()
    }

    // MARK: DÜELLO (1.4)

    /// Yalnızca kronometreyle çalışılan süreler gün gün (elle eklenenler hariç), süren bölüm dahil
    func stopwatchTotals(at date: Date) -> [String: Int] {
        var totals: [String: Int] = [:]
        for s in data.sessions where s.k != "man" {
            totals[s.day, default: 0] += s.dur
        }
        for (k, p) in DayMath.split(data.run, now: date.ms) {
            totals[k, default: 0] += Int(p.ms / 1000)
        }
        return totals
    }

    /// DÜELLO (1.4): kronometreyle çalışılan süre ve günü bitmeden (ertesi sabah 04:00'ten önce) elle eklenen süre.
    /// Gün bittikten sonra o güne eklenen süre takvimde görünür ama düelloyu değiştirmez.
    func duelTotals(at date: Date) -> [String: Int] {
        var totals = stopwatchTotals(at: date)
        for s in data.sessions where s.k == "man" && Self.inTime(s) {
            totals[s.day, default: 0] += s.dur
        }
        return totals
    }

    /// Elle eklenen kayıt, gününün bitişinden önce mi eklendi
    static func inTime(_ s: StudySession) -> Bool {
        s.at < DayKey.nextDayStartMs(s.day)
    }

    func addDuel(_ d: Duel) {
        var list = data.duels ?? []
        guard !list.contains(where: { $0.id == d.id }) else { return }
        list.append(d)
        data.duels = list
        persist()
    }

    func cancelDuel(_ id: String) {
        guard var list = data.duels, let i = list.firstIndex(where: { $0.id == id }) else { return }
        list[i].x = true
        data.duels = list
        persist()
    }

    /// Davete cevap: true kabul, false ret, nil cevap yok
    func answerDuel(_ gid: String, _ id: String, _ yes: Bool?) {
        var all = data.duelAnswers ?? [:]
        let key = "\(gid)|\(id)"
        if let yes {
            all[key] = yes ? "y" : "n"
        } else {
            all.removeValue(forKey: key)
        }
        guard all != (data.duelAnswers ?? [:]) else { return }
        data.duelAnswers = all.isEmpty ? nil : all
        persist()
    }

    func duelAnswer(_ gid: String, _ id: String) -> String? {
        data.duelAnswers?["\(gid)|\(id)"]
    }

    /// Biten düelloyu arşive yazar (bir kez); yazıldıysa true
    @discardableResult
    func logDuel(_ log: DuelLog) -> Bool {
        var list = data.duelLog ?? []
        guard !list.contains(where: { $0.id == log.id }) else { return false }
        list.append(log)
        data.duelLog = list
        persist()
        return true
    }

    func markDuelSeen(_ id: String) {
        var seen = data.duelSeen ?? []
        guard !seen.contains(id) else { return }
        seen.append(id)
        data.duelSeen = seen
        persist()
    }

    /// Eski düellolar silinir (arşivdeki sonuçlar kalır)
    func pruneDuels(today: String) {
        let oldest = DayKey.add(today, -(DuelRules.keepDays + 5))
        let keep = (data.duels ?? []).filter { $0.day >= oldest }
        guard keep.count != (data.duels ?? []).count else { return }
        data.duels = keep.isEmpty ? nil : keep
        persist()
    }

    // MARK: GRUP TAKVİMİ

    /// Grubun arşivdeki haftaları, yeniden eskiye
    /// Biten haftalar, yeniden eskiye. Çıkıştan (12 Aralık 2026) önceki günleri içeren hafta hiç gösterilmez.
    func groupWeeks(_ gid: String) -> [GroupWeek] {
        let first = ReleaseCut.firstWeek
        return (data.groupWeeks ?? []).filter { $0.g == gid && $0.w >= first }.sorted { $0.w > $1.w }
    }

    func groupWeek(_ gid: String, _ ws: String) -> GroupWeek? {
        data.groupWeeks?.first { $0.g == gid && $0.w == ws }
    }

    /// Biten bir haftayı arşive yazar. Hafta zaten varsa herkesin süresi büyük olanla güncellenir (geç gelen
    /// kayıtlar); artık grupta olmayanlar listede kalır. Değişiklik yoksa dosyaya yazılmaz.
    func mergeGroupWeek(_ w: GroupWeek) {
        var list = data.groupWeeks ?? []
        var merged = w
        if let i = list.firstIndex(where: { $0.g == w.g && $0.w == w.w }) {
            let old = list[i]
            var rows = w.rows
            for o in old.rows {
                if let j = rows.firstIndex(where: { $0.id == o.id }) {
                    rows[j].s = max(rows[j].s, o.s)
                } else {
                    rows.append(o)
                }
            }
            merged.rows = rows.sorted { $0.id < $1.id }
            merged.h = w.h ?? old.h
            guard merged != old else { return }
            list[i] = merged
        } else {
            guard w.rows.contains(where: { $0.s >= 60 }) else { return }
            merged.rows = w.rows.sorted { $0.id < $1.id }
            list.append(merged)
        }
        data.groupWeeks = list
        persist()
    }

    // MARK: SAVE POINT

    func markBackup() {
        data.lastBackup = Date().ms
        persist()
    }

    /// Yedekten yükle: telefondaki kayıtların yerine geçer (öncekiler ayrı bir dosyada saklanır).
    func replaceData(_ new: StudyData) {
        StudyStore.saveCopy(data, name: "chronie-data-before-restore.json")
        data = Self.restored(new, current: data)
        // Yedekte çıkıştan önceki kayıtlar varsa alınmaz
        if ReleaseCut.cut(&data) {
            cutPending = true
        }
        persist()
        checkShop()
        autoCommitIfNeeded()
        if phase == .idle {
            endLiveActivities()
        } else {
            syncLiveActivity(startIfNeeded: true)
        }
    }

    // MARK: SIFIRLA

    /// TÜM KAYITLARI SİL: çalışma kayıtları, notlar, izin günleri, BİTİRDİKLERİM, rozetler ve süren
    /// kronometre silinir. Grup üyelikleri ve son yedeğin tarihi kalır (ses ayarları zaten ayrı tutulur).
    /// Dükkândan alınanlar ve kronometreyle kazanılan puan kalır; elle eklenen sürelerin puanı gider.
    func resetAll() {
        data = Self.resetData(data, now: Date().ms)
        persist()
        endLiveActivities()
        checkShop()
    }

    static func resetData(_ old: StudyData, now: Double) -> StudyData {
        var fresh = StudyData()
        fresh.groups = old.groups
        fresh.groupWeeks = old.groupWeeks
        fresh.lastBackup = old.lastBackup
        // Günlük hedef bir ayar: silinmez
        fresh.goals = old.goals
        fresh.shop = ShopMath.afterReset(old, now: now)
        return fresh
    }

    /// Yedekten yüklenen kayıtlar. Yedek 1.2'den önceyse puanların başlangıcı ve alınanlar telefondakinden gelir.
    static func restored(_ new: StudyData, current: StudyData) -> StudyData {
        var d = new
        if d.shop == nil {
            d.shop = current.shop
        }
        return d
    }

    // MARK: Puan ve dükkân

    /// Uygulama açılırken. Puanlar bu açılışta ilk kez başladıysa (1.2'ye geçiş ya da yeni kurulum) true.
    /// Puan eksiye düşmüşse (ör. TestFlight test puanı App Store sürümünde sayılmaz) en son alınanlar kilitlenir.
    @discardableResult
    func prepareShop() -> Bool {
        var started = false
        if data.shop == nil {
            data.shop = ShopState(start: Date().ms)
            started = true
            persist()
        }
        // 1.3: günlük saat çarpanı bu günden itibaren
        if var shop = data.shop, shop.m == nil {
            shop.m = DayKey.key(Date())
            data.shop = shop
            persist()
        }
        checkShop()
        ShopMirror.store(data.shop)
        return started
    }

    func owns(_ id: String) -> Bool {
        (data.shop?.owned ?? []).contains { $0.id == id }
    }

    /// Kazanılan puan (harcananlar düşülmeden)
    func shopPoints(at date: Date) -> Int {
        ShopMath.points(data, now: date.ms, countTest: BuildKind.isTestFlight)
    }

    /// Harcanabilecek puan
    func shopBalance(at date: Date) -> Int {
        max(0, shopPoints(at: date) - ShopMath.spent(data))
    }

    /// Bu hafta kazanılan puan
    func shopWeekGain(at date: Date) -> Int {
        ShopMath.weekPoints(data, now: date.ms)
    }

    /// Satın al: puan yetiyorsa ve daha önce alınmadıysa
    @discardableResult
    func buy(_ id: String, price: Int) -> Bool {
        guard var shop = data.shop, !owns(id), shopBalance(at: Date()) >= price else { return false }
        var owned = shop.owned ?? []
        owned.append(ShopPurchase(id: id, p: price, at: Date().ms))
        shop.owned = owned
        data.shop = shop
        persist()
        return true
    }

    /// TestFlight: +100 test puanı
    func addTestPoints(_ n: Int) {
        guard var shop = data.shop else { return }
        shop.test = (shop.test ?? 0) + n
        data.shop = shop
        persist()
    }

    /// Bir değişiklik yapılırsa hangi alınanlar geri kilitlenir (değişiklik yapılmaz; uyarı yazısı için)
    func shopPreview(_ change: (inout StudyData) -> Void) -> [ShopPurchase] {
        var copy = data
        change(&copy)
        return ShopMath.relock(&copy, now: Date().ms, countTest: BuildKind.isTestFlight)
    }

    /// SIFIRLA'da gidecek puan (elle eklenen sürelerden) ve geri kilitlenecekler
    func resetPreview() -> (lost: Int, relock: [ShopPurchase]) {
        let now = Date().ms
        let after = Self.resetData(data, now: now)
        let lost = max(0, ShopMath.points(data, now: now, countTest: false) - ShopMath.points(after, now: now, countTest: false))
        return (lost, shopPreview { $0 = Self.resetData($0, now: now) })
    }

    /// Geri kilitlenenleri bir kez verir
    func takeRelocked() -> [ShopPurchase] {
        let list = relocked
        if !list.isEmpty {
            relocked = []
        }
        return list
    }

    /// İade edilenleri bir kez verir
    func takeRefunded() -> [ShopPurchase] {
        let list = refunded
        if !list.isEmpty {
            refunded = []
        }
        return list
    }

    /// Dükkândan kalkan ürünlerin puanını iade et; puan eksiye düştüyse en son alınanları geri kilitle
    private func checkShop() {
        var copy = data
        let gone = ShopMath.retire(&copy)
        let lost = ShopMath.relock(&copy, now: Date().ms, countTest: BuildKind.isTestFlight)
        guard !gone.isEmpty || !lost.isEmpty else { return }
        data = copy
        refunded.append(contentsOf: gone)
        relocked.append(contentsOf: lost)
        persist()
    }

    // MARK: NEW HIGH SCORE ve CONTINUE?

    /// Web sürümündeki gibi: 30 dakikadan kısa eski rekorlar için gösterilmez.
    static let highScoreMin = 1800
    /// Kronometre 4 saat hiç durmadan çalışırsa CONTINUE? sorulur.
    static let continueAfterMs: Double = 4 * 3_600_000

    /// Kronometre açıkken bugün önceki en iyi günü geçtiyse (günde bir kez): gün ve eski rekor
    func pendingHighScore(at date: Date) -> (day: String, previous: Int)? {
        guard phase != .idle else { return nil }
        let today = DayKey.key(date)
        guard data.hsShown != today else { return nil }
        let totals = dayTotals(at: date)
        var previous = 0
        for (k, v) in totals where k != today {
            previous = max(previous, v)
        }
        guard previous >= Self.highScoreMin, (totals[today] ?? 0) > previous else { return nil }
        return (today, previous)
    }

    func markHighScoreShown(_ day: String) {
        data.hsShown = day
        persist()
    }

    // MARK: YENİ ROZET

    /// Penceresi gösterilmiş rozetler; nil ise bu özellik henüz hiç çalışmadı.
    var badgesSeen: [String]? { data.badgesSeen }

    func markBadgesSeen(_ ids: [String]) {
        var all = Set(data.badgesSeen ?? [])
        all.formUnion(ids)
        let list = all.sorted()
        guard list != data.badgesSeen else { return }
        data.badgesSeen = list
        persist()
    }

    /// CONTINUE? sorusunun anı (milisaniye): son başlatmadan ya da son "DEVAM"dan 4 saat sonra
    func continueDue(at date: Date) -> Double? {
        guard let run = data.run, run.isRunning, let last = run.segs.last, let start = last.first ?? nil else {
            return nil
        }
        let due = max(start, run.chk ?? 0) + Self.continueAfterMs
        return date.ms >= due ? due : nil
    }

    /// DEVAM: 4 saatlik süre yeniden başlar.
    func continueYes() {
        guard var run = data.run else { return }
        run.chk = Date().ms
        data.run = run
        // HÂLÂ BURADAYIM rozeti
        recordGroupBadge("devam", day: DayKey.key(Date()))
        persist()
    }

    /// Fiyatı düşen ürünlerin farkını iade et (dükkân açılırken). İade "PUAN İADESİ" penceresinde söylenir.
    func reprice(_ price: (String) -> Int?) {
        var copy = data
        let back = ShopMath.reprice(&copy, price: price)
        guard back > 0 else { return }
        data = copy
        refunded.append(ShopPurchase(id: "fiyat", p: back, at: Date().ms))
        persist()
    }

    /// Rozet puanı: puanı verilmemiş yeni rozetleri ekler, toplamı yazar. Rozet puanı ilk kez hesaplanıyorsa
    /// (1.3'e geçiş) verilen toplamı döndürür; pencereyle söylenir.
    @discardableResult
    func syncBadgePoints(ids: Set<String>, total: ([String]) -> Int) -> Int? {
        guard var shop = data.shop else { return nil }
        let first = shop.bd == nil
        var have = Set(shop.bd ?? [])
        let before = have.count
        have.formUnion(ids)
        guard first || have.count != before else { return nil }
        let list = have.sorted()
        shop.bd = list
        shop.b = total(list)
        data.shop = shop
        persist()
        return first ? (shop.b ?? 0) : nil
    }

    /// ÇIKIŞ ÖNCESİ KAYITLAR silindiyse (bir kez): o kayıtlarla kazanılıp artık kazanılmamış rozetlerin puanı geri
    /// alınır; YENİ ROZET penceresi de unutulur (yeniden kazanılırsa yine söylenir). Puan eksiye düştüyse en son
    /// alınanlar kilitlenir.
    func settleCut(earned ids: Set<String>, total: ([String]) -> Int) {
        guard cutPending else { return }
        cutPending = false
        var changed = false
        if var shop = data.shop, let bd = shop.bd {
            let keep = bd.filter { ids.contains($0) }
            if keep.count != bd.count {
                shop.bd = keep
                shop.b = total(keep)
                data.shop = shop
                changed = true
            }
        }
        if let seen = data.badgesSeen {
            let keep = seen.filter { ids.contains($0) }
            if keep.count != seen.count {
                data.badgesSeen = keep
                changed = true
            }
        }
        if changed {
            persist()
        }
        checkShop()
    }

    /// Rozet puanı toplamı
    var badgePoints: Int {
        data.shop?.b ?? 0
    }

    /// MOLA VER ya da cevap yok: kronometre sorunun sorulduğu anda molaya alınır.
    func pauseAt(_ ms: Double) {
        guard var run = data.run, run.isRunning, !run.segs.isEmpty else { return }
        let i = run.segs.count - 1
        let begin: Double = (run.segs[i].first ?? nil) ?? ms
        run.segs[i] = [begin, max(begin, min(ms, Date().ms))]
        data.run = run
        persist()
        checkShop()
        syncLiveActivity(startIfNeeded: false)
    }

    private func storeDay(_ key: String, _ info: DayInfo) {
        if info.note == nil && info.izin != true && info.st == nil && (info.mc ?? 0) == 0 {
            data.days[key] = nil
        } else {
            data.days[key] = info
        }
        persist()
    }

    // MARK: Düğmeler

    func start() {
        startCore()
        syncLiveActivity(startIfNeeded: true)
    }

    func pause() {
        pauseCore()
        syncLiveActivity(startIfNeeded: false)
    }

    func stop() {
        guard let run = data.run else { return }
        commit(run, now: Date().ms)
        data.run = nil
        persist()
        checkShop()
        endLiveActivities()
    }

    /// Kilit ekranı / Dynamic Island / ana ekran widget'ı düğmesi: istenen duruma geç (true: çalış, false: mola).
    /// Widget'tan kronometre hiç başlamamışken de başlatılabilir; o zaman kilit ekranı da gelir.
    func setRunningFromIntent(_ running: Bool) async {
        // Önce en güncel kayıt: düğme uygulamadan ayrı bir süreçte çalışıyor olabilir
        reloadIfChangedOnDisk()
        let wasIdle = phase == .idle
        if running, phase != .running {
            startCore()
        } else if !running, phase == .running {
            pauseCore()
        }
        if phase == .idle {
            for activity in Activity<ChronieAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return
        }
        if wasIdle {
            syncLiveActivity(startIfNeeded: true)
        } else {
            let content = makeContent(at: Date())
            for activity in Activity<ChronieAttributes>.activities {
                await activity.update(content)
            }
        }
        await onStateChange?()
    }

    /// Tema değişince kilit ekranı ve Dynamic Island hemen yeni görünüme geçsin.
    func refreshLiveActivity() {
        syncLiveActivity(startIfNeeded: false)
    }

    /// KİLİT EKRANINDA GÖSTER değişti: kapatınca hemen kaybolur, açınca kronometre çalışıyorsa hemen gelir.
    func liveActivitySettingChanged() {
        syncLiveActivity(startIfNeeded: true)
    }

    /// Uygulama öne geldiğinde: kayıt başka yerde değiştiyse yeniden oku, dünden kalan molayı kaydet,
    /// kilit ekranını uygulamadaki duruma eşitle (esas olan uygulamadaki süre). Açık kaldıkça dakikada bir yeniden bakılır.
    func appBecameActive() {
        reloadIfChangedOnDisk()
        autoCommitIfNeeded()
        checkShop()
        syncLiveActivity(startIfNeeded: true)
        startLiveWatch()
    }

    /// Uygulama arka plana geçince dakikalık bakış durur
    func appWentToBackground() {
        liveWatch?.cancel()
        liveWatch = nil
    }

    private func startLiveWatch() {
        guard liveWatch == nil else { return }
        liveWatch = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                guard !Task.isCancelled, let self else { return }
                self.reloadIfChangedOnDisk()
                self.reconcileLiveActivity()
            }
        }
    }

    /// Kilit ekranındaki durum uygulamadakinden farklıysa (çalışıyor / mola, süre) düzeltilir; fazladan kalan kopya kapanır.
    private func reconcileLiveActivity() {
        if phase == .idle || !LiveActivitySetting.enabled {
            endLiveActivities()
            return
        }
        let list = Activity<ChronieAttributes>.activities
        guard let first = list.first else {
            syncLiveActivity(startIfNeeded: true)
            return
        }
        for extra in list.dropFirst() {
            Task { await extra.end(nil, dismissalPolicy: .immediate) }
        }
        let want = contentState(at: Date())
        let have = first.content.state
        let wrong = have.running != want.running
            || (want.running && abs(have.timerStart.timeIntervalSince(want.timerStart)) > 2)
            || (!want.running && abs(have.elapsed - want.elapsed) > 2)
            || have.theme != want.theme
        if wrong {
            let content = makeContent(at: Date())
            Task { await first.update(content) }
        }
    }

    // MARK: İç işler

    private func startCore() {
        autoCommitIfNeeded()
        let now = Date().ms
        if var run = data.run {
            if run.isRunning { return }
            if let end = run.lastEnd {
                recordBreak(from: end, to: now)
            }
            run.segs.append([now, nil])
            run.chk = now
            data.run = run
        } else {
            data.run = RunState(segs: [[now, nil]], chk: now)
        }
        persist()
    }

    private func pauseCore() {
        guard var run = data.run, run.isRunning, !run.segs.isEmpty else { return }
        let now = Date().ms
        let i = run.segs.count - 1
        let begin: Double = (run.segs[i].first ?? nil) ?? now
        run.segs[i] = [begin, now]
        data.run = run
        persist()
    }

    /// MOLA SAYACI: biten mola (DEVAM'a basınca) molanın başladığı güne yazılır. 30 saniyeden kısası sayılmaz.
    private func recordBreak(from start: Double, to end: Double) {
        let seconds = Int((end - start) / 1000)
        guard seconds >= 30 else { return }
        let key = DayKey.key(ms: start)
        var info = data.days[key] ?? DayInfo()
        info.mc = (info.mc ?? 0) + 1
        info.mt = (info.mt ?? 0) + seconds
        if seconds < 15 * 60 {
            info.mk = (info.mk ?? 0) + 1
        }
        data.days[key] = info
    }

    /// Molanın şu ana kadarki süresi (saniye); molada değilse nil
    func breakSeconds(at date: Date) -> Int? {
        guard let run = data.run, !run.isRunning, let end = run.lastEnd else { return nil }
        return max(0, Int((date.ms - end) / 1000))
    }

    /// Günün molaları: sayı ve toplam süre (saniye). Bugün süren mola da eklenir.
    func breaks(_ key: String, at date: Date) -> (count: Int, seconds: Int) {
        let info = data.days[key]
        var count = info?.mc ?? 0
        var seconds = info?.mt ?? 0
        if let run = data.run, !run.isRunning, let end = run.lastEnd, DayKey.key(ms: end) == key {
            let now = Int((date.ms - end) / 1000)
            if now >= 30 {
                count += 1
                seconds += now
            }
        }
        return (count, seconds)
    }

    /// Molada bırakılan kronometre ertesi güne kaldıysa otomatik kaydedilir.
    private func autoCommitIfNeeded() {
        guard let run = data.run, !run.isRunning, let end = run.lastEnd else { return }
        if DayKey.key(ms: end) != DayKey.key(Date()) {
            commit(run, now: Date().ms)
            data.run = nil
            persist()
            endLiveActivities()
        }
    }

    private func commit(_ run: RunState, now: Double) {
        let parts = DayMath.split(run, now: now)
        for (k, p) in parts.sorted(by: { $0.key < $1.key }) {
            let dur = Int(p.ms / 1000)
            if dur >= Self.minSessionSeconds {
                data.sessions.append(StudySession(id: Self.uid(), day: k, s: p.s, e: p.e, dur: dur, k: "sw", at: now))
            }
        }
    }

    private func persist() {
        StudyStore.save(data)
        diskStamp = StudyStore.stamp()
        ShopMirror.store(data.shop)
        if let feed = widgetFeed?(Date()) {
            WidgetFeed.save(feed)
        }
    }

    private static func uid() -> String {
        let t = String(Int64(Date().timeIntervalSince1970 * 1000), radix: 36)
        let chars = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        let r = String((0..<5).map { _ in chars.randomElement() ?? "x" })
        return t + r
    }

    // MARK: Kilit ekranı ve Dynamic Island

    private func contentState(at date: Date) -> ChronieAttributes.ContentState {
        let active = (data.run?.activeMs(now: date.ms) ?? 0) / 1000
        let theme = LiveTheme.current
        var state = ChronieAttributes.ContentState(running: phase == .running,
                                                   timerStart: date.addingTimeInterval(-active),
                                                   elapsed: Int(active),
                                                   theme: theme)
        if theme != "uzay", let r = liveRung?(date) {
            // ARCADE ve CHRONIE OS: rakip satırı (kilit ekranı bununla kendi kendine geri sayar)
            state.target = r.name
            state.remaining = r.left
        }
        if theme == "uzay" {
            // UZAY: REKOR ve sıradaki durağa kalan süre (kilit ekranı bununla kendi kendine geri sayar)
            state.record = hiScore(at: date)
            let journey = UzayJourney.seconds(data, now: date.ms)
            if let rem = UzayJourney.remaining(journey) {
                let next = min(UzayJourney.position(journey).index + 1, UzayJourney.last)
                state.target = UzayJourney.stops[next].dative
                state.remaining = rem
            }
        }
        return state
    }

    /// Çalışırken, toplam süre 10 saate vardığı an "eskimiş" sayılır; Dynamic Island o an
    /// küçük rakamlara geçer ki "10:00" sığsın (uygulama o anda çalışmıyor olsa bile).
    private func makeContent(at date: Date) -> ActivityContent<ChronieAttributes.ContentState> {
        let state = contentState(at: date)
        var stale: Date? = nil
        if state.running && state.elapsed < 36_000 {
            stale = state.timerStart.addingTimeInterval(36_000)
        }
        return ActivityContent(state: state, staleDate: stale)
    }

    private func syncLiveActivity(startIfNeeded: Bool) {
        if phase == .idle || !LiveActivitySetting.enabled {
            endLiveActivities()
            return
        }
        let content = makeContent(at: Date())
        let current = Activity<ChronieAttributes>.activities
        if current.isEmpty {
            guard startIfNeeded, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            do {
                _ = try Activity<ChronieAttributes>.request(attributes: ChronieAttributes(player: "PLAYER 1"),
                                                            content: content,
                                                            pushType: nil)
            } catch {
                print("Chronie: canlı etkinlik başlatılamadı: \(error)")
            }
        } else {
            for activity in current.prefix(1) {
                Task { await activity.update(content) }
            }
            // Birden fazla kalmışsa yalnızca biri kalsın
            for extra in current.dropFirst() {
                Task { await extra.end(nil, dismissalPolicy: .immediate) }
            }
        }
    }

    private func endLiveActivities() {
        for activity in Activity<ChronieAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
