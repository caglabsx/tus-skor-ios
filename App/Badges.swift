import SwiftUI

/// Rozet paralarının renkleri: yüz, gölge ve simge
enum CoinPalette {
    case y, o, c, r, v, w, g

    var colors: (face: UInt32, shade: UInt32, ink: UInt32) {
        switch self {
        case .y: return (0xffd400, 0xa88a00, 0x3a2e00)
        case .o: return (0xff8c5a, 0xb5552c, 0x3a1404)
        case .c: return (0x23d5ff, 0x0e8fae, 0x001a24)
        case .r: return (0xff3b3b, 0xa31515, 0x3a0000)
        case .v: return (0xc9b6ff, 0x6b5bb0, 0x2a1f4d)
        case .w: return (0xe8e8ff, 0x8c8ca8, 0x1a1a32)
        case .g: return (0x2bff6a, 0x15803d, 0x052e14)
        }
    }

    /// Kazanılmamış rozet
    static let off: (face: UInt32, shade: UInt32, ink: UInt32) = (0x24243c, 0x12121f, 0x3c3c5c)
}

/// Rozet parası: kronometre düğmeleriyle aynı yuvarlak piksel disk, sert gölge, ortada simge ya da sayı
struct CoinView: View {
    let glyph: String
    let palette: CoinPalette
    var on: Bool = true
    var unit: CGFloat = 2

    var body: some View {
        let c = on ? palette.colors : CoinPalette.off
        let sprite = Sprite(w: 21, h: 21, layers: [
            SpriteLayer(c.shade, CoinArt.shade),
            SpriteLayer(c.face, CoinArt.face),
            SpriteLayer(c.ink, CoinArt.glyphs[glyph] ?? CoinArt.glyphs["?"] ?? []),
        ])
        PixelArt(sprite: sprite, unit: unit)
            .accessibilityHidden(true)
    }
}

struct BadgeDef {
    let id: String
    let glyph: String
    let name: String
    let info: String
    var secret: Bool = false
}

struct BadgeGroup {
    let name: String
    let palette: CoinPalette
    let badges: [BadgeDef]
}

/// 50 rozet
enum BadgeCatalog {
    private static func b(_ id: String, _ glyph: String, _ name: String, _ info: String, secret: Bool = false) -> BadgeDef {
        BadgeDef(id: id, glyph: glyph, name: name, info: info, secret: secret)
    }

    static let hourBadges: [(String, Int)] = [("saat1", 1), ("saat10", 10), ("saat50", 50), ("saat100", 100),
                                              ("saat250", 250), ("saat500", 500), ("saat1000", 1000), ("saat2000", 2000)]
    static let dayBadges: [(String, Int)] = [("gun3", 3), ("gun5", 5), ("gun7", 7), ("gun10", 10)]
    static let weekBadges: [(String, Int)] = [("hafta20", 20), ("hafta35", 35), ("hafta50", 50)]
    static let monthBadges: [(String, Int)] = [("ay100", 100), ("ay150", 150)]
    static let streakBadges: [(String, Int)] = [("seri3", 3), ("seri7", 7), ("seri14", 14), ("seri30", 30),
                                                ("seri60", 60), ("seri100", 100), ("seri200", 200)]
    static let recordBadges: [(String, Int)] = [("rekor1", 1), ("rekor5", 5), ("rekor10", 10)]
    static let doneBadges: [(String, Int)] = [("is1", 1), ("is5", 5), ("is10", 10), ("is25", 25), ("is50", 50)]
    static let groupBadges = ["grupkatil", "gunbirinci", "haftasampiyon", "sampiyon4", "birlikte"]

    static let groups: [BadgeGroup] = [
        BadgeGroup(name: "SAAT", palette: .y, badges: [
            b("saat1", "1", "İLK SAAT", "Toplam 1 saat çalış."),
            b("saat10", "10", "10 SAAT", "Toplam 10 saat çalış."),
            b("saat50", "50", "50 SAAT", "Toplam 50 saat çalış."),
            b("saat100", "100", "100 SAAT", "Toplam 100 saat çalış."),
            b("saat250", "250", "250 SAAT", "Toplam 250 saat çalış."),
            b("saat500", "500", "500 SAAT", "Toplam 500 saat çalış."),
            b("saat1000", "1K", "1000 SAAT", "Toplam 1000 saat çalış."),
            b("saat2000", "2K", "2000 SAAT", "Toplam 2000 saat çalış."),
        ]),
        BadgeGroup(name: "GÜN", palette: .o, badges: [
            b("gun3", "3", "3 SAATLİK GÜN", "Bir günde 3 saat çalış."),
            b("gun5", "5", "5 SAATLİK GÜN", "Bir günde 5 saat çalış."),
            b("gun7", "7", "7 SAATLİK GÜN", "Bir günde 7 saat çalış."),
            b("gun10", "10", "10 SAATLİK GÜN", "Bir günde 10 saat çalış."),
        ]),
        BadgeGroup(name: "HAFTA VE AY", palette: .c, badges: [
            b("hafta20", "20", "20 SAATLİK HAFTA", "Bir haftada (pazartesiden pazara) 20 saat çalış."),
            b("hafta35", "35", "35 SAATLİK HAFTA", "Bir haftada (pazartesiden pazara) 35 saat çalış."),
            b("hafta50", "50", "50 SAATLİK HAFTA", "Bir haftada (pazartesiden pazara) 50 saat çalış."),
            b("ay100", "100", "100 SAATLİK AY", "Bir takvim ayında 100 saat çalış."),
            b("ay150", "150", "150 SAATLİK AY", "Bir takvim ayında 150 saat çalış."),
        ]),
        BadgeGroup(name: "SERİ", palette: .r, badges: [
            b("seri3", "3", "3 GÜN SERİ", "Üst üste 3 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
            b("seri7", "7", "7 GÜN SERİ", "Üst üste 7 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
            b("seri14", "14", "14 GÜN SERİ", "Üst üste 14 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
            b("seri30", "30", "30 GÜN SERİ", "Üst üste 30 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
            b("seri60", "60", "60 GÜN SERİ", "Üst üste 60 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
            b("seri100", "100", "100 GÜN SERİ", "Üst üste 100 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
            b("seri200", "200", "200 GÜN SERİ", "Üst üste 200 gün, her gün en az 1 saat çalış. İzin günleri seriyi bozmaz."),
        ]),
        BadgeGroup(name: "ALIŞKANLIK", palette: .v, badges: [
            b("erkenci", "sun", "ERKENCİ KUŞ", "Sabah 5 ile 7 arasında kronometreyi başlat."),
            b("maraton", "glass", "MARATON", "STOP'a basmadan, tek oturumda 3 saat çalış."),
            b("savasci", "sword", "HAFTA SONU SAVAŞÇISI", "Aynı hafta sonu cumartesi ve pazar 5'er saat çalış."),
            b("odak", "target", "ODAK USTASI", "Hiç mola vermeden 2 saat çalış."),
            b("dengeli", "6+1", "DENGELİ HAFTA", "Bir haftanın 6 gününde en az 1'er saat çalış, 1 gün izin yap."),
            b("donus", "back", "GERİ DÖNÜŞ", "3 gün ya da daha uzun bir aradan sonra yeniden en az 30 dakika çalış."),
            b("ilkhafta", "sprout", "İLK HAFTA", "Chronie ile ilk haftanı tamamla."),
        ]),
        BadgeGroup(name: "REKOR", palette: .y, badges: [
            b("rekor1", "trophy", "İLK REKOR", "Günlük rekorunu ilk kez kır."),
            b("rekor5", "5", "5 REKOR", "Günlük rekorunu 5 kez kır."),
            b("rekor10", "10", "10 REKOR", "Günlük rekorunu 10 kez kır."),
            b("haftarekor", "star", "HAFTA REKORU", "En iyi haftanı geç (en az 5 saatlik bir haftadan sonra)."),
        ]),
        BadgeGroup(name: "GRUP", palette: .w, badges: [
            b("grupkatil", "people", "GRUBA KATIL", "Bir çalışma grubu kur ya da birine katıl."),
            b("gunbirinci", "1", "GÜNÜN BİRİNCİSİ", "Grubunda günü birinci bitir."),
            b("haftasampiyon", "crown", "HAFTANIN ŞAMPİYONU", "Grubunda haftayı birinci bitir."),
            b("sampiyon4", "4", "4 HAFTA ŞAMPİYON", "Grubunda 4 hafta birinci ol."),
            b("birlikte", "rings", "BİRLİKTE ÇALIŞ", "Grubundan biriyle aynı anda çalış."),
        ]),
        BadgeGroup(name: "BÜYÜK İŞLER", palette: .g, badges: [
            b("is1", "flag", "İLK İŞ", "BİTİRDİKLERİM listesine ilk büyük işini ekle."),
            b("is5", "5", "5 İŞ", "BİTİRDİKLERİM listesine 5 iş ekle."),
            b("is10", "10", "10 İŞ", "BİTİRDİKLERİM listesine 10 iş ekle."),
            b("is25", "25", "25 İŞ", "BİTİRDİKLERİM listesine 25 iş ekle."),
            b("is50", "50", "50 İŞ", "BİTİRDİKLERİM listesine 50 iş ekle."),
        ]),
        BadgeGroup(name: "ÖZEL", palette: .v, badges: [
            b("izin", "cat", "İZİN DE HAK", "Bir günü izin günü olarak işaretle. Dinlenmek de çalışmanın parçası."),
            b("kayipsiz", "cal", "KAYIPSIZ AY", "Bir ayın her gününde en az 1 saat çalış. En fazla 4 izin günün olabilir."),
            b("gecekusu", "moon", "GECE KUŞU", "Gece yarısından sonra çalış.", secret: true),
            b("yilbasi", "burst", "YILBAŞI", "Yılın ilk gününde en az 1 saat çalış.", secret: true),
            b("biryil", "365", "1 YIL", "Chronie ile 1 yılını doldur.", secret: true),
        ]),
    ]
}

/// Bir rozetin durumu: kazanıldığı gün ya da ilerleme
struct BadgeStatus {
    let def: BadgeDef
    let palette: CoinPalette
    let earned: String?
    let progress: String?
    /// İlerlemenin oranı (0...1); sayıyla ölçülemeyen rozetlerde nil
    var fraction: Double? = nil

    var hidden: Bool { def.secret && earned == nil }
    var shownName: String { hidden ? "???" : def.name }
    var shownGlyph: String { hidden ? "?" : def.glyph }
}

/// Rozetlerin hepsi kayıtlardan hesaplanır; kazanılma günü, koşulun ilk sağlandığı gündür.
struct BadgeBook {
    let sections: [(group: BadgeGroup, items: [BadgeStatus])]
    let earnedCount: Int
    let totalCount: Int
    /// En son kazanılan 3 rozet
    let recent: [BadgeStatus]

    init(_ s: StatsSnapshot) {
        var earned: [String: String] = [:]
        func earn(_ id: String, _ day: String) {
            if let d = earned[id], d <= day { return }
            earned[id] = day
        }
        let today = s.today
        let todayNum = DayKey.number(today)

        // Taramanın başı: ilk kayıt ya da ilk izin günü
        var start = s.firstDay
        for k in s.izin where k < start {
            start = k
        }
        for (k, v) in s.totals where v > 0 && k < start {
            start = k
        }
        let startNum = min(DayKey.number(start), todayNum)

        var cum = 0
        var weekCum = 0
        var monthCum = 0
        var curWeek = ""
        var curMonth = ""
        var bestWeekBefore = 0
        var streak = 0
        var bestStreak = 0
        var bestDay = 0
        var records = 0
        var gap = 0
        var seenStudy = false
        var maxDay = 0
        var maxWeek = 0
        var maxMonth = 0

        for n in startNum...todayNum {
            let k = DayKey.key(number: n)
            let t = s.total(k)
            let iz = s.isIzin(k)
            let p = DayKey.parts(k)
            let wd = DayKey.weekdayIndex(k)

            // SAAT ve GÜN
            cum += t
            for (id, h) in BadgeCatalog.hourBadges where cum >= h * 3600 {
                earn(id, k)
            }
            maxDay = max(maxDay, t)
            for (id, h) in BadgeCatalog.dayBadges where t >= h * 3600 {
                earn(id, k)
            }

            // HAFTA (pazartesiden pazara) ve HAFTA REKORU
            let ws = DayKey.add(k, -wd)
            if ws != curWeek {
                bestWeekBefore = max(bestWeekBefore, weekCum)
                weekCum = 0
                curWeek = ws
            }
            weekCum += t
            maxWeek = max(maxWeek, weekCum)
            for (id, h) in BadgeCatalog.weekBadges where weekCum >= h * 3600 {
                earn(id, k)
            }
            if bestWeekBefore >= 5 * 3600 && weekCum > bestWeekBefore {
                earn("haftarekor", k)
            }

            // AY
            let mk = String(k.prefix(7))
            if mk != curMonth {
                monthCum = 0
                curMonth = mk
            }
            monthCum += t
            maxMonth = max(maxMonth, monthCum)
            for (id, h) in BadgeCatalog.monthBadges where monthCum >= h * 3600 {
                earn(id, k)
            }

            // SERİ: her gün en az 1 saat; izin günleri bozmaz, bugün henüz bitmedi
            if t >= 3600 {
                streak += 1
                bestStreak = max(bestStreak, streak)
                for (id, d) in BadgeCatalog.streakBadges where streak >= d {
                    earn(id, k)
                }
            } else if !iz && k != today {
                streak = 0
            }

            // REKOR: önceki en iyi günü geçmek (eski rekor en az 30 dakika)
            if bestDay >= 1800 && t > bestDay {
                records += 1
                for (id, c) in BadgeCatalog.recordBadges where records >= c {
                    earn(id, k)
                }
            }
            bestDay = max(bestDay, t)

            // GERİ DÖNÜŞ: en az 3 boş günden sonra en az 30 dakika
            if t >= 60 {
                if seenStudy && gap >= 3 && t >= 1800 {
                    earn("donus", k)
                }
                gap = 0
                seenStudy = true
            } else if seenStudy && k != today {
                gap += 1
            }

            if wd == 6 {
                // HAFTA SONU SAVAŞÇISI
                if t >= 5 * 3600 && s.total(DayKey.add(k, -1)) >= 5 * 3600 {
                    earn("savasci", k)
                }
                // DENGELİ HAFTA: 6 gün en az 1'er saat, 1 izin günü
                let week = StatsSnapshot.weekKeys(ws)
                let studyDays = week.filter { s.total($0) >= 3600 }.count
                let restDays = week.filter { s.isIzin($0) && s.total($0) < 3600 }.count
                if studyDays == 6 && restDays == 1 {
                    earn("dengeli", k)
                }
            }

            // KAYIPSIZ AY: ayın son günü; her gün en az 1 saat ya da izin (en fazla 4 izin)
            if p.d == DayKey.daysInMonth(y: p.y, m: p.m) {
                var ok = true
                var rest = 0
                for d in 1...p.d {
                    let dayKey = DayKey.make(p.y, p.m, d)
                    if s.total(dayKey) >= 3600 { continue }
                    if s.isIzin(dayKey) {
                        rest += 1
                        continue
                    }
                    ok = false
                    break
                }
                if ok && rest <= 4 {
                    earn("kayipsiz", k)
                }
            }

            if iz {
                earn("izin", k)
            }
            if p.m == 1 && p.d == 1 && t >= 3600 {
                earn("yilbasi", k)
            }
        }

        // İLK HAFTA ve 1 YIL
        let week1 = DayKey.add(s.firstDay, 6)
        if week1 <= today {
            earn("ilkhafta", week1)
        }
        let year1 = DayKey.add(s.firstDay, 365)
        if year1 <= today {
            earn("biryil", year1)
        }

        // Oturumlara bağlı rozetler
        let cal = DayKey.calendar
        func hour(_ ms: Double) -> Int {
            cal.component(.hour, from: Date(timeIntervalSince1970: ms / 1000))
        }
        for ss in s.stopwatchSessions {
            if let a = ss.s {
                let h = hour(a)
                if h >= 5 && h < 7 {
                    earn("erkenci", ss.day)
                }
            }
            if ss.dur >= 3 * 3600 {
                earn("maraton", ss.day)
            }
            if let a = ss.s, let e = ss.e, e > a {
                if ss.dur >= 2 * 3600 && (e - a) / 1000 - Double(ss.dur) <= 60 {
                    earn("odak", ss.day)
                }
                if hour(e - 1000) < 4 {
                    earn("gecekusu", ss.day)
                }
            }
        }
        if let run = s.data.run {
            let now = s.now.ms
            for seg in run.segs {
                guard let a = seg.first ?? nil else { continue }
                let e = (seg.count > 1 ? seg[1] : nil) ?? now
                let h = hour(a)
                if h >= 5 && h < 7 {
                    earn("erkenci", DayKey.key(ms: a))
                }
                if e - a >= 2 * 3_600_000 {
                    earn("odak", DayKey.key(ms: e))
                }
                if e > a + 1000 && hour(e - 1000) < 4 {
                    earn("gecekusu", DayKey.key(ms: e - 1000))
                }
            }
            for (k, part) in DayMath.split(run, now: now) where part.ms >= 3 * 3_600_000 {
                earn("maraton", k)
            }
        }

        // GRUP rozetleri gruplardaki sıralamadan gelir ve telefonda saklanır.
        for (id, day) in s.data.groupBadges ?? [:] {
            earn(id, day)
        }

        // BÜYÜK İŞLER
        let done = (s.data.done ?? []).sorted { $0.at < $1.at }
        for (id, c) in BadgeCatalog.doneBadges where done.count >= c {
            earn(id, DayKey.key(ms: done[c - 1].at))
        }

        // Kazanılmamış rozetler için ilerleme
        var progress: [String: String] = [:]
        for (id, _) in BadgeCatalog.hourBadges {
            progress[id] = "TOPLAMIN " + TimeText.hmShort(cum)
        }
        for (id, _) in BadgeCatalog.dayBadges {
            progress[id] = "EN İYİ GÜNÜN " + TimeText.hmShort(maxDay)
        }
        for (id, _) in BadgeCatalog.weekBadges {
            progress[id] = "EN İYİ HAFTAN " + TimeText.hmShort(maxWeek)
        }
        for (id, _) in BadgeCatalog.monthBadges {
            progress[id] = "EN İYİ AYIN " + TimeText.hmShort(maxMonth)
        }
        for (id, _) in BadgeCatalog.streakBadges {
            progress[id] = "EN UZUN SERİN \(bestStreak) GÜN"
        }
        for (id, _) in BadgeCatalog.recordBadges {
            progress[id] = "\(records) KEZ REKOR KIRDIN"
        }
        for (id, _) in BadgeCatalog.doneBadges {
            progress[id] = "\(done.count) İŞ BİTİRDİN"
        }
        progress["sampiyon4"] = "\(s.data.groupWins?.count ?? 0) HAFTA BİRİNCİ OLDUN"

        // İlerlemenin oranı (UZAY temasındaki gösterge için)
        var fraction: [String: Double] = [:]
        func part(_ have: Double, _ need: Double) -> Double {
            need > 0 ? min(1, max(0, have / need)) : 0
        }
        for (id, n) in BadgeCatalog.hourBadges {
            fraction[id] = part(Double(cum), Double(n * 3600))
        }
        for (id, n) in BadgeCatalog.dayBadges {
            fraction[id] = part(Double(maxDay), Double(n * 3600))
        }
        for (id, n) in BadgeCatalog.weekBadges {
            fraction[id] = part(Double(maxWeek), Double(n * 3600))
        }
        for (id, n) in BadgeCatalog.monthBadges {
            fraction[id] = part(Double(maxMonth), Double(n * 3600))
        }
        for (id, n) in BadgeCatalog.streakBadges {
            fraction[id] = part(Double(bestStreak), Double(n))
        }
        for (id, n) in BadgeCatalog.recordBadges {
            fraction[id] = part(Double(records), Double(n))
        }
        for (id, n) in BadgeCatalog.doneBadges {
            fraction[id] = part(Double(done.count), Double(n))
        }
        fraction["sampiyon4"] = part(Double(s.data.groupWins?.count ?? 0), 4)

        var secs: [(group: BadgeGroup, items: [BadgeStatus])] = []
        var all: [BadgeStatus] = []
        for g in BadgeCatalog.groups {
            let items = g.badges.map { d in
                BadgeStatus(def: d, palette: g.palette, earned: earned[d.id], progress: progress[d.id],
                            fraction: fraction[d.id])
            }
            secs.append((group: g, items: items))
            all += items
        }
        let got = all.filter { $0.earned != nil }
        sections = secs
        earnedCount = got.count
        totalCount = all.count
        recent = Array(got.sorted { ($0.earned ?? "") > ($1.earned ?? "") }.prefix(3))
    }
}

extension BadgeCatalog {
    /// YENİ ROZET penceresindeki metin: koşulun geçmiş zamanlı hâli ve bir kutlama
    static func wonText(_ def: BadgeDef) -> String {
        let id = def.id
        if let n = hourBadges.first(where: { $0.0 == id })?.1 {
            return "Toplam \(n) saat çalıştın. Böyle devam!"
        }
        if let n = dayBadges.first(where: { $0.0 == id })?.1 {
            return "Bir günde \(n) saat çalıştın. Böyle devam!"
        }
        if let n = weekBadges.first(where: { $0.0 == id })?.1 {
            return "Bir haftada \(n) saat çalıştın. Böyle devam!"
        }
        if let n = monthBadges.first(where: { $0.0 == id })?.1 {
            return "Bir takvim ayında \(n) saat çalıştın. Böyle devam!"
        }
        if let n = streakBadges.first(where: { $0.0 == id })?.1 {
            return "Üst üste \(n) gün, her gün en az 1 saat çalıştın. Seriyi bozma!"
        }
        switch id {
        case "erkenci": return "Sabah 5 ile 7 arasında kronometreyi başlattın. Günaydın!"
        case "maraton": return "STOP'a basmadan, tek oturumda 3 saat çalıştın. Böyle devam!"
        case "savasci": return "Aynı hafta sonu cumartesi ve pazar 5'er saat çalıştın. Böyle devam!"
        case "odak": return "Hiç mola vermeden 2 saat çalıştın. Böyle devam!"
        case "dengeli": return "Bir haftanın 6 gününde en az 1'er saat çalıştın, 1 gün dinlendin. Böyle devam!"
        case "donus": return "Bir aradan sonra yeniden çalışmaya başladın. Hoş geldin!"
        case "ilkhafta": return "Chronie ile ilk haftanı tamamladın. Böyle devam!"
        case "rekor1": return "Günlük rekorunu ilk kez kırdın. Böyle devam!"
        case "rekor5": return "Günlük rekorunu 5 kez kırdın. Böyle devam!"
        case "rekor10": return "Günlük rekorunu 10 kez kırdın. Böyle devam!"
        case "haftarekor": return "En iyi haftanı geçtin. Böyle devam!"
        case "grupkatil": return "Bir çalışma grubuna girdin. Birlikte daha güzel!"
        case "gunbirinci": return "Grubunda günü birinci bitirdin. Böyle devam!"
        case "haftasampiyon": return "Grubunda haftayı birinci bitirdin. Böyle devam!"
        case "sampiyon4": return "Grubunda 4 hafta birinci oldun. Böyle devam!"
        case "birlikte": return "Grubundan biriyle aynı anda çalıştın. Birlikte daha güzel!"
        case "is1": return "BİTİRDİKLERİM listesine ilk büyük işini ekledin. Böyle devam!"
        case "is5": return "BİTİRDİKLERİM listesine 5 iş ekledin. Böyle devam!"
        case "is10": return "BİTİRDİKLERİM listesine 10 iş ekledin. Böyle devam!"
        case "is25": return "BİTİRDİKLERİM listesine 25 iş ekledin. Böyle devam!"
        case "is50": return "BİTİRDİKLERİM listesine 50 iş ekledin. Böyle devam!"
        case "izin": return "Bir günü izin günü olarak işaretledin. Dinlenmek de çalışmanın parçası."
        case "kayipsiz": return "Bir ayın her gününde en az 1 saat çalıştın. Böyle devam!"
        case "gecekusu": return "Gece yarısından sonra çalıştın. Uykunu da ihmal etme!"
        case "yilbasi": return "Yılın ilk gününde en az 1 saat çalıştın. Mutlu yıllar!"
        case "biryil": return "Chronie ile 1 yılını doldurdun. Böyle devam!"
        default: return def.info
        }
    }
}

/// YENİ ROZET: yeni kazanılan rozetleri kazanılma sırasıyla, birer birer duyurur.
/// Bu özellik ilk kez çalıştığında o ana kadar kazanılmış rozetler duyurulmaz.
@MainActor
final class BadgeAnnouncer {
    static let shared = BadgeAnnouncer()

    private var lastData: StudyData?
    private var lastCheck = Date.distantPast
    private var pending: [BadgeStatus] = []

    /// Gösterilecek sıradaki yeni rozet; döndürülen rozet gösterilmiş sayılır.
    func next(_ engine: StopwatchEngine, now: Date) -> BadgeStatus? {
        // Kayıtlar değiştiyse ya da 30 saniye geçtiyse yeniden hesapla (zamana bağlı rozetler için)
        if engine.data != lastData || now.timeIntervalSince(lastCheck) >= 30 {
            lastCheck = now
            pending = fresh(engine, now: now)
            lastData = engine.data
        }
        guard !pending.isEmpty else { return nil }
        let badge = pending.removeFirst()
        engine.markBadgesSeen([badge.def.id])
        lastData = engine.data
        return badge
    }

    private func fresh(_ engine: StopwatchEngine, now: Date) -> [BadgeStatus] {
        let book = BadgeBook(engine.snapshot(at: now))
        let earned = book.sections.flatMap { $0.items }.filter { $0.earned != nil }
        guard let seen = engine.badgesSeen else {
            engine.markBadgesSeen(earned.map { $0.def.id })
            return []
        }
        let known = Set(seen)
        return earned
            .filter { !known.contains($0.def.id) }
            .sorted { ($0.earned ?? "") < ($1.earned ?? "") }
    }
}
