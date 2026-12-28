import SwiftUI

// KAZANILAN UNVANLAR (1.4): REKORTMEN, 1000 SAAT KULÜBÜ, HEDEF MAKİNESİ, TAKIM KAPTANI, TUR USTASI, ELMAS
// ve 16 tane daha (süre, düzen, grup, düello; bkz. more).
// Kazanılanlar telefonda bir listede tutulur (seçim kontrolü her yerden okunabilsin diye) ve uygulama açılınca,
// unvan sayfası açılınca ve gruplara yazmadan önce yeniden hesaplanır.

enum EarnedTitles {
    private static let cacheKey = "unvan.kazanilan"

    static func isEarnedKey(_ key: String?) -> Bool {
        key?.hasPrefix("k-") ?? false
    }

    /// Son hesaplanan kazanılmış unvanlar
    static var cached: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: cacheKey) ?? [])
    }

    /// Koşulları yeniden hesaplar ve saklar
    @MainActor
    @discardableResult
    static func refresh() -> Set<String> {
        let engine = StopwatchEngine.shared
        let s = engine.snapshot(at: Date())
        var got = Set<String>()
        if (s.totals.values.max() ?? 0) >= 10 * 3600 {
            got.insert("k-rekortmen")
        }
        if s.totals.values.reduce(0, +) >= 1000 * 3600 {
            got.insert("k-bin-saat")
        }
        if DailyGoal.summary(s)?.badgeHitDays[30] != nil {
            got.insert("k-hedef-makinesi")
        }
        if TeamGoal.achievedWeeks(s.data).count >= 5 {
            got.insert("k-takim-kaptani")
        }
        if CourseBook.courses(s.data).count >= 2 && CourseBook.fullRounds(s.data) >= 1 {
            got.insert("k-tur-ustasi")
        }
        let book = BadgeBook(s)
        if book.sections.flatMap({ $0.items }).contains(where: { $0.earned != nil && $0.def.tier == .elmas }) {
            got.insert("k-elmas")
        }
        got.formUnion(more(s, engine: engine, book: book, before: cached))
        UserDefaults.standard.set(Array(got).sorted(), forKey: cacheKey)
        return got
    }

    /// 1.4 (2. parti): süre, düzen, grup ve düello unvanları
    @MainActor
    private static func more(_ s: StatsSnapshot, engine: StopwatchEngine, book: BadgeBook, before: Set<String>) -> Set<String> {
        var got = Set<String>()
        let hour = 3600
        let all = s.totals.values.reduce(0, +)
        if all >= 50 * hour { got.insert("k-caylak") }
        if all >= 250 * hour { got.insert("k-250-saat") }
        if all >= 500 * hour { got.insert("k-500-saat") }
        if (s.totals.values.max() ?? 0) >= 12 * hour { got.insert("k-efsane") }

        var weeks: [String: Int] = [:]
        var months: [String: Int] = [:]
        for (k, v) in s.totals where v > 0 {
            weeks[DayKey.weekStart(k), default: 0] += v
            months[String(k.prefix(7)), default: 0] += v
        }
        if (weeks.values.max() ?? 0) >= 50 * hour { got.insert("k-hafta-canavari") }
        if (months.values.max() ?? 0) >= 200 * hour { got.insert("k-ayin-oyuncusu") }

        // Hafta sonu: cumartesi ve pazar ikisinde de 4 saat
        let weekends = weeks.keys.filter { ws in
            s.total(DayKey.add(ws, 5)) >= 4 * hour && s.total(DayKey.add(ws, 6)) >= 4 * hour
        }.count
        if weekends >= 8 { got.insert("k-hafta-sonu") }

        // 30 gün üst üste en az 3 saat (bugün henüz 3 saat değilse seri bozulmuş sayılmaz)
        if s.firstDay <= s.today {
            var run = 0
            var best = 0
            for n in DayKey.number(s.firstDay)...DayKey.number(s.today) {
                let k = DayKey.key(number: n)
                if s.total(k) >= 3 * hour {
                    run += 1
                    best = max(best, run)
                } else if k != s.today {
                    run = 0
                }
            }
            if best >= 30 { got.insert("k-demir-irade") }
        }

        if DailyGoal.summary(s)?.badgeHitDays[60] != nil { got.insert("k-altin-seri") }

        // Kronometre oturumları: sabah erken başlangıç, gece yarısından sonra, molasız 3 saat
        let cal = DayKey.calendar
        var dawn = Set<String>()
        var night: [String: Int] = [:]
        var oneBreath = false
        for x in s.stopwatchSessions {
            guard let a = x.s, let b = x.e, b > a else { continue }
            let start = Date(timeIntervalSince1970: a / 1000)
            let h = cal.component(.hour, from: start)
            // Gün 04:00'te başlar: gece yarısından sürüp gelen kronometre 04:00'te "başlamış" sayılmasın
            let dayStart = DayKey.nextDayStartMs(DayKey.add(x.day, -1))
            if h >= 4 && h < 7 && a > dayStart + 1000 {
                dawn.insert(x.day)
            }
            // 00:00 ile 04:00 arası: o gecenin penceresiyle çakışan süre (molalar hariç tutulamadığı için süreyle sınırlı)
            for d in Set([cal.startOfDay(for: start), cal.startOfDay(for: Date(timeIntervalSince1970: b / 1000))]) {
                let w0 = d.timeIntervalSince1970 * 1000
                let w1 = w0 + 4 * 3600 * 1000
                let overlap = Int((min(b, w1) - max(a, w0)) / 1000)
                if overlap > 0 {
                    night[x.day, default: 0] += min(overlap, x.dur)
                }
            }
            // Baştan sona molasız: oturumun süresi, başı ile sonu arasındaki zamanla neredeyse aynı
            if x.dur >= 3 * hour && Int((b - a) / 1000) - x.dur <= 120 {
                oneBreath = true
            }
        }
        if let segs = s.data.run?.segs {
            for seg in segs {
                guard let a = seg.first ?? nil else { continue }
                let b = (seg.count > 1 ? seg[1] : nil) ?? s.now.ms
                if b - a >= Double(3 * hour) * 1000 {
                    oneBreath = true
                }
            }
        }
        if dawn.count >= 20 { got.insert("k-safak-bekcisi") }
        if night.values.filter({ $0 >= 1800 }).count >= 20 { got.insert("k-ay-isigi") }
        if oneBreath { got.insert("k-tek-nefes") }

        // Grup: haftanın birincisi (tek başına, en az 1 dakika) ve günün birincisi
        var weekWins = 0
        for m in engine.groups {
            for w in engine.groupWeeks(m.id) {
                let top = w.rows.filter { $0.s >= 60 }.sorted { $0.s > $1.s }
                guard let first = top.first, top.count < 2 || top[1].s < first.s else { continue }
                if first.me == true {
                    weekWins += 1
                }
            }
        }
        if weekWins >= 3 { got.insert("k-sampiyon") }
        let snaps = GroupSync.shared.snapshots
        var dayWins = 0
        var known = false
        for m in engine.groups {
            guard let me = snaps[m.id]?.members.first(where: { $0.me }) else { continue }
            known = true
            let prefix = "\(m.id)|"
            dayWins += (engine.data.groupDays ?? [:]).filter { $0.key.hasPrefix(prefix) && $0.value == me.blockKey }.count
        }
        // Gruplar henüz yüklenmediyse önceki hesap geçerli kalır
        if dayWins >= 10 || (!known && before.contains("k-gunun-yildizi")) { got.insert("k-gunun-yildizi") }

        if DuelCenter.wins(engine: engine) >= 10 { got.insert("k-duello-krali") }
        if book.earnedCount >= 25 { got.insert("k-koleksiyoncu") }
        return got
    }
}

/// ARCADE: dükkândaki UNVANLAR sayfasının altında KAZANILAN UNVANLAR
struct EarnedTitlesBox: View {
    let onChange: () -> Void
    @State var earned: Set<String> = EarnedTitles.cached

    var body: some View {
        let selected = ShopChoice.currentKey("unvan")
        VStack(spacing: 10) {
            VStack(spacing: 6) {
                ShadowText(text: "KAZANILAN UNVANLAR", size: 12, color: Pal.yellow, shadow: Pal.red, offset: 2)
                Text("SATIN ALINMAZ · BAŞARIYLA AÇILIR")
                    .font(.pixel(7))
                    .foregroundColor(Pal.cyan)
            }
            .padding(.top, 10)
            ForEach(ShopItems.earnedTitles, id: \.key) { t in
                let on = earned.contains(t.key)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        if on {
                            TitleTag(key: t.key)
                        } else {
                            HStack(spacing: 6) {
                                PixelArt(sprite: Sprite.shopArcade["lock"] ?? .chevron, unit: 1, tint: Pal.grey)
                                Text(verbatim: t.name)
                                    .font(.pixel(8))
                                    .foregroundColor(Pal.grey)
                            }
                        }
                        Text(verbatim: t.info)
                            .font(.custom("VT323-Regular", fixedSize: 19))
                            .foregroundColor(Color(rgb: 0xb8b8d0))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if selected == t.key {
                        Text("SEÇİLİ")
                            .font(.pixel(8))
                            .foregroundColor(Pal.green)
                    } else if on {
                        Button("KULLAN") {
                            UserDefaults.standard.set("unvan." + t.key, forKey: ShopChoice.key("unvan"))
                            Feedback.shared.tap()
                            Task { @MainActor in
                                await GroupSync.shared.pushMine()
                            }
                            onChange()
                        }
                        .buttonStyle(PillButtonStyle(kind: .primary))
                        .fixedSize()
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10),
                          line: selected == t.key ? Pal.yellow : Pal.boxLine)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(t.osName). \(on ? "Kazanıldı" : "Kilitli"). \(t.info)")
            }
        }
        .onAppear {
            earned = EarnedTitles.refresh()
        }
    }
}
