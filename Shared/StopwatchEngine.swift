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

    private init() {
        data = StudyStore.load()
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
        var info = data.days[key] ?? DayInfo()
        info.izin = on ? true : nil
        storeDay(key, info)
    }

    func setNote(_ key: String, _ text: String) {
        var info = data.days[key] ?? DayInfo()
        let t = String(text.prefix(2000))
        info.note = t.isEmpty ? nil : t
        storeDay(key, info)
    }

    func addManual(day: String, seconds: Int) {
        guard seconds > 0 else { return }
        data.sessions.append(StudySession(id: Self.uid(), day: day, s: nil, e: nil, dur: seconds, k: "man", at: Date().ms))
        persist()
    }

    func setDuration(id: String, seconds: Int) {
        guard seconds > 0, let i = data.sessions.firstIndex(where: { $0.id == id }) else { return }
        data.sessions[i].dur = seconds
        persist()
    }

    func deleteSession(id: String) {
        data.sessions.removeAll { $0.id == id }
        persist()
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

    // MARK: SAVE POINT

    func markBackup() {
        data.lastBackup = Date().ms
        persist()
    }

    /// Yedekten yükle: telefondaki kayıtların yerine geçer (öncekiler ayrı bir dosyada saklanır).
    func replaceData(_ new: StudyData) {
        StudyStore.saveCopy(data, name: "chronie-data-before-restore.json")
        data = new
        persist()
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
    func resetAll() {
        var fresh = StudyData()
        fresh.groups = data.groups
        fresh.lastBackup = data.lastBackup
        data = fresh
        persist()
        endLiveActivities()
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
        persist()
    }

    /// MOLA VER ya da cevap yok: kronometre sorunun sorulduğu anda molaya alınır.
    func pauseAt(_ ms: Double) {
        guard var run = data.run, run.isRunning, !run.segs.isEmpty else { return }
        let i = run.segs.count - 1
        let begin: Double = (run.segs[i].first ?? nil) ?? ms
        run.segs[i] = [begin, max(begin, min(ms, Date().ms))]
        data.run = run
        persist()
        syncLiveActivity(startIfNeeded: false)
    }

    private func storeDay(_ key: String, _ info: DayInfo) {
        if info.note == nil && info.izin != true {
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
        endLiveActivities()
    }

    /// Kilit ekranı / Dynamic Island düğmesi: istenen duruma geç (true: çalış, false: mola).
    func setRunningFromIntent(_ running: Bool) async {
        if running, phase == .paused {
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
        let content = makeContent(at: Date())
        for activity in Activity<ChronieAttributes>.activities {
            await activity.update(content)
        }
        await onStateChange?()
    }

    /// Tema değişince kilit ekranı ve Dynamic Island hemen yeni görünüme geçsin.
    func refreshLiveActivity() {
        syncLiveActivity(startIfNeeded: false)
    }

    /// Uygulama öne geldiğinde: dünden kalan molayı kaydet, kilit ekranını tazele.
    func appBecameActive() {
        autoCommitIfNeeded()
        syncLiveActivity(startIfNeeded: true)
    }

    // MARK: İç işler

    private func startCore() {
        autoCommitIfNeeded()
        let now = Date().ms
        if var run = data.run {
            if run.isRunning { return }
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
        return ChronieAttributes.ContentState(running: phase == .running,
                                              timerStart: date.addingTimeInterval(-active),
                                              elapsed: Int(active),
                                              theme: LiveTheme.current)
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
        if phase == .idle {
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
            for activity in current {
                Task { await activity.update(content) }
            }
        }
    }

    private func endLiveActivities() {
        for activity in Activity<ChronieAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
