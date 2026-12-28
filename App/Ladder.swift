import SwiftUI

// RAKİP SATIRI (1.4): kronometrenin altında sıradaki hedef. Basamaklar küçükten büyüğe:
// son 4 haftanın ortalaması, geçen haftanın aynı günü, günlük hedef, gruptaki rakipler ve rekor.
// Satır her zaman geçilmemiş en küçük basamağı gösterir; geçince kısa bir kutlama olur.

struct Rung: Equatable {
    enum Kind {
        case average, lastWeek, goal, rival, record
    }

    /// Kutlamaların bir kez olması için: "ort", "gh", "hedef", "r:<üye>", "rekor"
    let id: String
    let kind: Kind
    /// Satırda görünen ad: ORTALAMA, GEÇEN SALI, HEDEF, ELİF, REKOR
    let name: String
    /// CHRONIE OS'taki ad: Ortalama, Geçen salı, Hedef, Elif, Rekor
    let title: String
    /// Ulaşılacak günlük toplam (saniye)
    let target: Int

    static func == (a: Rung, b: Rung) -> Bool {
        a.id == b.id && a.target == b.target
    }
}

enum Ladder {
    private static let tr = Locale(identifier: "tr_TR")

    /// Bugünün basamakları (sıralı)
    @MainActor
    static func rungs(_ s: StatsSnapshot, now: Date) -> [Rung] {
        var list: [Rung] = []
        let today = s.today
        // Ortalama: dünden geriye 28 gün, izin günleri hariç
        if let avg = s.average((1...28).map { DayKey.add(today, -$0) }), avg >= 600 {
            list.append(Rung(id: "ort", kind: .average, name: "ORTALAMA", title: "Ortalama", target: Int(avg)))
        }
        // Geçen haftanın aynı günü
        let lw = s.total(DayKey.add(today, -7))
        if lw >= 600 {
            let name = "GEÇEN " + DayFormat.weekdaysLong[DayKey.weekdayIndex(today)]
            list.append(Rung(id: "gh", kind: .lastWeek, name: name, title: OSFmt.sentence(name), target: lw))
        }
        // Günlük hedef
        if let goal = DailyGoal.target(s.data, for: today) {
            list.append(Rung(id: "hedef", kind: .goal, name: "HEDEF", title: "Hedef", target: goal))
        }
        // DÜELLO (1.4): bugünkü düello rakipleri. Düelloda yalnızca kronometre sayıldığı için bugün elle
        // eklediğin süre hedefe eklenir (satır, düelloda öne geçtiğin anı gösterir).
        let engine = StopwatchEngine.shared
        let manual = max(0, s.total(today) - (engine.stopwatchTotals(at: now)[today] ?? 0))
        var seen = Set<String>()
        for r in DuelCenter.liveRivals(engine: engine, now: now) {
            seen.insert(r.key)
            list.append(Rung(id: "d:" + r.key, kind: .rival, name: "DÜELLO: " + r.name.uppercased(with: tr),
                             title: "Düello: " + r.name, target: r.seconds + manual))
        }
        // Gruptaki rakipler (bugünkü toplamları)
        let sync = GroupSync.shared
        let dayStart = DayKey.nextDayStartMs(DayKey.add(today, -1))
        for m in s.data.groups ?? [] {
            guard let snap = sync.snapshots[m.id] else { continue }
            for member in snap.members where !member.me && !sync.blocked.contains(member.blockKey) {
                let key = member.user ?? member.id
                guard !seen.contains(key) else { continue }
                seen.insert(key)
                var t = member.payload.d[today] ?? 0
                if let start = member.liveStart(at: now) {
                    t += max(0, Int((now.ms - max(start, dayStart)) / 1000))
                }
                guard t >= 600 else { continue }
                let shown = NameFilter.shown(member.payload.n)
                list.append(Rung(id: "r:" + key, kind: .rival, name: shown.uppercased(with: tr), title: shown, target: t))
            }
        }
        // Rekor: bugünden önceki en iyi gün
        let best = s.totals.filter { $0.key != today }.map { $0.value }.max() ?? 0
        if best >= 1800 {
            list.append(Rung(id: "rekor", kind: .record, name: "REKOR", title: "Rekor", target: best))
        }
        return list.sorted { $0.target < $1.target }
    }

    /// Geçilmemiş en küçük basamak
    static func next(_ rungs: [Rung], mine: Int) -> Rung? {
        rungs.first { $0.target > mine }
    }

    /// Satırın yazısı: "SIRADAKİ: HEDEF · 1:00"
    static func line(_ r: Rung, mine: Int) -> String {
        "SIRADAKİ: \(r.name) · \(left(r.target - mine))"
    }

    /// Kalan süre: 1:05, bir saatin altında 0:12
    static func left(_ sec: Int) -> String {
        let m = max(1, Int((Double(max(0, sec)) / 60).rounded(.up)))
        return String(format: "%d:%02d", m / 60, m % 60)
    }

    static func spoken(_ r: Rung, mine: Int) -> String {
        "Sıradaki hedef \(r.name.lowercased(with: tr)), \(TimeText.spoken(max(60, r.target - mine))) kaldı"
    }

    /// Geçilen basamağın kutlama yazısı
    static func passed(_ r: Rung) -> String {
        switch r.kind {
        case .goal: return "HEDEF TAMAM!"
        case .record: return "YENİ REKOR!"
        case .average: return "ORTALAMAYI GEÇTİN!"
        case .lastWeek: return "GEÇEN HAFTAYI GEÇTİN!"
        case .rival: return "\(r.name) GERİDE KALDI!"
        }
    }

    // MARK: Kutlamalar (her basamak günde bir kez)

    private static func celebratedKey(_ day: String) -> String {
        "rakip.kutlanan." + day
    }

    static func celebrated(_ day: String) -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: celebratedKey(day)) ?? [])
    }

    static func markCelebrated(_ ids: Set<String>, day: String) {
        let d = UserDefaults.standard
        d.set(Array(ids), forKey: celebratedKey(day))
        // Eski günlerin kayıtlarını temizle
        for n in 1...7 {
            d.removeObject(forKey: celebratedKey(DayKey.add(day, -n)))
        }
    }

    /// Kilit ekranı için: sıradaki basamağın adı ve kalan süre (RAKİP SATIRI kapalıysa yok)
    @MainActor
    static func live(at date: Date) -> (name: String, left: Int)? {
        guard GoalKeys.rivalOn else { return nil }
        let engine = StopwatchEngine.shared
        let s = engine.snapshot(at: date)
        let mine = s.total(s.today)
        guard let r = next(rungs(s, now: date), mine: mine) else { return nil }
        return (AppTheme.current == .os ? r.title : r.name, r.target - mine)
    }

    /// CHRONIE OS kutlama yazısı
    static func passedOS(_ r: Rung) -> String {
        switch r.kind {
        case .goal: return "Hedef tamam!"
        case .record: return "Yeni rekor!"
        case .average: return "Ortalamayı geçtin!"
        case .lastWeek: return "Geçen haftayı geçtin!"
        case .rival: return "\(r.title) geride kaldı!"
        }
    }

    /// Yeni geçilen basamak varsa kutlama (son 15 dakikada geçildiyse; uygulama sonradan açıldıysa yalnızca işaretlenir).
    /// Kutlanacak basamağı döner; sesi çalar ve kilit ekranını yeniler.
    @MainActor
    static func celebrate(rungs: [Rung], mine: Int, day: String, rivalOn: Bool) -> Rung? {
        var done = celebrated(day)
        let fresh = rungs.filter { $0.target <= mine && !done.contains($0.id) }
        guard !fresh.isEmpty else { return nil }
        for r in fresh {
            done.insert(r.id)
        }
        markCelebrated(done, day: day)
        StopwatchEngine.shared.refreshLiveActivity()
        // REKOR'un kendi büyük penceresi var (NEW HIGH SCORE!); hedef daha büyük kutlanır
        guard let r = fresh.filter({ mine - $0.target < 900 && $0.kind != .record }).max(by: { $0.target < $1.target }),
              rivalOn || r.kind == .goal else { return nil }
        Feedback.shared.fire(r.kind == .goal ? .badge : .start)
        return r
    }
}

/// ARCADE: kronometrenin altındaki rakip satırı ve geçince kutlama
struct RivalLine: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(GoalKeys.rival) private var rivalOn = false
    let now: Date
    @State private var banner: (text: String, big: Bool, until: Date)? = nil

    var body: some View {
        let s = engine.snapshot(at: now)
        let mine = s.total(s.today)
        let rungs = Ladder.rungs(s, now: now)
        Group {
            if let b = banner, now < b.until {
                Text(verbatim: b.text)
                    .font(.pixel(b.big ? 14 : 12))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundColor(Int(now.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? Pal.yellow : Pal.red)
                    .accessibilityLabel(b.text)
            } else if rivalOn, let r = Ladder.next(rungs, mine: mine) {
                VStack(spacing: 8) {
                    Text("SIRADAKİ")
                        .font(.pixel(9))
                        .foregroundColor(Pal.grey)
                    (Text(verbatim: r.name).foregroundColor(.white)
                        + Text(verbatim: "  " + Ladder.left(r.target - mine)).foregroundColor(Pal.yellow))
                        .font(.pixel(13))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Ladder.spoken(r, mine: mine))
            } else if rivalOn, !rungs.isEmpty, mine > 0 {
                Text("BUGÜN HEPSİNİ GEÇTİN!")
                    .font(.pixel(12))
                    .foregroundColor(Pal.green)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(height: 44)
        .onChange(of: mine / 30) { _, _ in
            check(rungs: rungs, mine: mine, day: s.today)
        }
        .onAppear {
            check(rungs: rungs, mine: mine, day: s.today)
        }
    }

    private func check(rungs: [Rung], mine: Int, day: String) {
        guard let r = Ladder.celebrate(rungs: rungs, mine: mine, day: day, rivalOn: rivalOn) else { return }
        let big = r.kind == .goal
        banner = (Ladder.passed(r), big, Date().addingTimeInterval(big ? 6 : 4))
    }
}
