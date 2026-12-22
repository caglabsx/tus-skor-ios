import SwiftUI

// AYLIK ÖZET ve YILLIK ISI HARİTASI (1.3).
// Aylık özet ayın ilk açılışında bir önceki ay için bir kez tam ekran açılır; ANALİZ'den bütün aylar açılabilir.
// Isı haritası ANALİZ sekmesinde: yılın her günü bir kare, renkler takvimdekiyle aynı.

/// Bir ayın özeti
struct MonthSummary {
    /// "2026-12"
    let month: String
    let total: Int
    /// En az 1 dakika çalışılan günler
    let studyDays: Int
    let izinDays: Int
    /// Çalışılan günlerin ortalaması
    let avg: Int?
    /// Önceki ayın toplamı (kayıt varsa)
    let previous: Int?
    let bestDay: (key: String, seconds: Int)?
    /// Pazartesisi bu ayda olan haftaların en iyisi
    let bestWeek: (ws: String, seconds: Int)?
    /// Ay içindeki en uzun seri (her gün en az 1 saat; izin bozmaz)
    let streak: Int
    let badges: [BadgeStatus]
    /// Gruplarda birinci olunan haftalar (pazartesisi bu ayda)
    let wins: Int

    @MainActor
    init(month: String, snap s: StatsSnapshot, book: BadgeBook) {
        self.month = month
        let keys = MonthSummary.keys(month, upTo: s.today)
        var total = 0
        var days = 0
        var izin = 0
        var best: (key: String, seconds: Int)?
        var run = 0
        var longest = 0
        for k in keys {
            let t = s.total(k)
            total += t
            if t >= 60 {
                days += 1
            }
            if s.isIzin(k) && t < 60 {
                izin += 1
            }
            if t >= 60, t > (best?.seconds ?? 0) {
                best = (k, t)
            }
            if t >= 3600 {
                run += 1
                longest = max(longest, run)
            } else if !s.isIzin(k) && k != s.today {
                run = 0
            }
        }
        self.total = total
        studyDays = days
        izinDays = izin
        avg = days > 0 ? total / days : nil
        bestDay = best
        streak = longest
        let prevKeys = MonthSummary.keys(MonthSummary.add(month, -1), upTo: s.today)
        let prev = prevKeys.reduce(0) { $0 + s.total($1) }
        previous = prev > 0 ? prev : nil
        var bw: (ws: String, seconds: Int)?
        for k in keys where DayKey.weekdayIndex(k) == 0 {
            let t = s.weekTotal(k)
            if t >= 60, t > (bw?.seconds ?? 0) {
                bw = (k, t)
            }
        }
        bestWeek = bw
        badges = book.sections.flatMap { $0.items }
            .filter { ($0.earned ?? "").hasPrefix(month) }
            .sorted { ($0.earned ?? "") < ($1.earned ?? "") }
        var w = 0
        for week in s.data.groupWeeks ?? [] where week.w.hasPrefix(month) {
            let top = week.rows.map { $0.s }.max() ?? 0
            if let mine = week.rows.first(where: { $0.me == true }), mine.s >= 60, mine.s == top {
                w += 1
            }
        }
        wins = w
    }

    /// Ayın günleri (bugünden sonrası hariç)
    static func keys(_ month: String, upTo today: String) -> [String] {
        let p = DayKey.parts(month + "-01")
        let n = DayKey.daysInMonth(y: p.y, m: p.m)
        return (1...n).map { DayKey.make(p.y, p.m, $0) }.filter { $0 <= today }
    }

    /// "2026-12" + 1 = "2027-01"
    static func add(_ month: String, _ n: Int) -> String {
        let p = DayKey.parts(month + "-01")
        var y = p.y
        var m = p.m + n
        while m > 12 {
            m -= 12
            y += 1
        }
        while m < 1 {
            m += 12
            y -= 1
        }
        return String(format: "%04d-%02d", y, m)
    }

    static func title(_ month: String) -> String {
        let p = DayKey.parts(month + "-01")
        return "\(DayFormat.months[p.m - 1]) \(p.y)"
    }

    /// İlk kayıttan bu aya kadar bütün aylar, yeniden eskiye
    static func months(_ s: StatsSnapshot) -> [String] {
        let first = String(min(s.firstDay, s.today).prefix(7))
        var list: [String] = []
        var m = String(s.today.prefix(7))
        while m >= first && list.count < 240 {
            list.append(m)
            m = add(m, -1)
        }
        return list
    }
}

/// Ayın ilk açılışında bir önceki ayın özeti (bir kez)
@MainActor
enum MonthResults {
    private static let key = "ozet.gosterildi"

    static func pending(_ engine: StopwatchEngine, now: Date) -> String? {
        let last = MonthSummary.add(String(DayKey.key(now).prefix(7)), -1)
        let seen = UserDefaults.standard.string(forKey: key) ?? ""
        guard seen < last else { return nil }
        let s = engine.snapshot(at: now)
        let total = MonthSummary.keys(last, upTo: s.today).reduce(0) { $0 + s.total($1) }
        guard total >= 60 else {
            UserDefaults.standard.set(last, forKey: key)
            return nil
        }
        return last
    }

    static func markShown(_ month: String) {
        let seen = UserDefaults.standard.string(forKey: key) ?? ""
        if month > seen {
            UserDefaults.standard.set(month, forKey: key)
        }
    }
}

/// Isı haritasının bir yılı: pazartesiden başlayan sütunlar
struct HeatYear {
    let year: Int
    /// Sütunlar (haftalar); her sütunda pazartesiden pazara 7 gün (yıl dışındakiler nil)
    let columns: [[String?]]
    let total: Int
    let studyDays: Int

    init(year: Int, snap s: StatsSnapshot) {
        self.year = year
        let first = DayKey.make(year, 1, 1)
        let last = DayKey.make(year, 12, 31)
        var cols: [[String?]] = []
        var ws = DayKey.add(first, -DayKey.weekdayIndex(first))
        var total = 0
        var days = 0
        while ws <= last {
            var col: [String?] = []
            for i in 0..<7 {
                let k = DayKey.add(ws, i)
                if k >= first && k <= last {
                    col.append(k)
                    if k <= s.today {
                        total += s.total(k)
                        if s.total(k) >= 60 {
                            days += 1
                        }
                    }
                } else {
                    col.append(nil)
                }
            }
            cols.append(col)
            ws = DayKey.add(ws, 7)
        }
        columns = cols
        self.total = total
        studyDays = days
    }
}

// MARK: ARCADE

/// ANALİZ: AYLIK ÖZET kutusu (aylar listesi)
struct MonthListBox: View {
    let snap: StatsSnapshot
    let onMonth: (String) -> Void

    var body: some View {
        let months = MonthSummary.months(snap)
        VStack(spacing: 0) {
            BoxTitle(text: "AYLIK ÖZET")
                .padding(.bottom, 6)
            ForEach(months.prefix(12), id: \.self) { m in
                let total = MonthSummary.keys(m, upTo: snap.today).reduce(0) { $0 + snap.total($1) }
                Button {
                    onMonth(m)
                } label: {
                    HStack {
                        Text(verbatim: MonthSummary.title(m) + (m == String(snap.today.prefix(7)) ? " · BU AY" : ""))
                            .foregroundColor(.white)
                        Spacer()
                        Text(verbatim: TimeText.hmShort(total))
                            .foregroundColor(Pal.yellow)
                        PixelArt(sprite: .chevron, unit: 2, tint: Pal.grey)
                    }
                    .font(.pixel(9))
                    .frame(height: 40)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(MonthSummary.title(m)), \(TimeText.spoken(total)). Özeti aç")
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 6, trailing: 14))
    }
}

/// Isı haritasının renkleri: 0 boş, 1 (<3 sa) ... 5 (10+ sa)
enum HeatRamp {
    static func level(_ seconds: Int) -> Int {
        if seconds < 60 { return 0 }
        let m = seconds / 60
        if m < 180 { return 1 }
        if m < 300 { return 2 }
        if m < 420 { return 3 }
        if m < 600 { return 4 }
        return 5
    }

    /// ARCADE: açık sarıdan koyu sarıya, turuncuya ve kırmızıya
    static let arcade: [Color] = [Color(rgb: 0x24243c), Color(rgb: 0xfff0a0), Color(rgb: 0xffd23c),
                                  Color(rgb: 0xffa02a), Color(rgb: 0xff6a1e), Color(rgb: 0xe0201a)]
    /// CHRONIE OS: takvimdeki gibi açık maviden laciverte
    static let os: [Color] = [Color(rgb: 0xe9e2d0), Color(rgb: 0xd6e0ee), Color(rgb: 0xb2c6e2),
                              Color(rgb: 0x7e9fd0), Color(rgb: 0x4a72b0), OSPal.navy]
    /// UZAY: koyu yeşilden parlak yeşile
    static let uzay: [Color] = [Color(rgb: 0x0c2a14), UzayPal.fill1, UzayPal.fill2, UzayPal.fill3, UzayPal.fill4, UzayPal.bright]
}

/// Yılın günleri kare kare (dokunulmaz, yalnızca görsel)
struct HeatGrid: View {
    let heat: HeatYear
    let snap: StatsSnapshot
    /// 0...5 seviyelerinin renkleri
    let ramp: [Color]
    let izin: Color
    /// Yılın henüz gelmemiş günleri
    let future: Color
    /// Bugünün çerçevesi
    let mark: Color

    var body: some View {
        let cols = heat.columns.count
        let colors: [[Color?]] = heat.columns.map { col in
            col.map { key -> Color? in
                guard let k = key else { return nil }
                if k > snap.today { return future }
                let t = snap.total(k)
                if t < 60 && snap.isIzin(k) { return izin }
                return ramp[HeatRamp.level(t)]
            }
        }
        let todayAt = Self.find(snap.today, in: heat.columns)
        let mark = self.mark
        Canvas { ctx, size in
            let step = size.width / CGFloat(max(cols, 1))
            let gap = max(1, (step * 0.16).rounded())
            let cell = step - gap
            for c in 0..<colors.count {
                for r in 0..<7 {
                    guard let color = colors[c][r] else { continue }
                    let rect = CGRect(x: CGFloat(c) * step, y: CGFloat(r) * step, width: cell, height: cell)
                    ctx.fill(Path(rect), with: .color(color))
                }
            }
            if let t = todayAt {
                let rect = CGRect(x: CGFloat(t.0) * step, y: CGFloat(t.1) * step, width: cell, height: cell)
                ctx.stroke(Path(rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(mark), lineWidth: 1)
            }
        }
        .aspectRatio(CGFloat(max(cols, 1)) / 7, contentMode: .fit)

        .accessibilityElement()
        .accessibilityLabel("\(heat.year) yılının haritası: \(heat.studyDays) gün çalıştın, toplam \(TimeText.spoken(heat.total))")
    }
}

extension HeatGrid {
    /// Bir günün sütunu ve satırı
    static func find(_ key: String, in columns: [[String?]]) -> (Int, Int)? {
        for c in 0..<columns.count {
            for r in 0..<columns[c].count where columns[c][r] == key {
                return (c, r)
            }
        }
        return nil
    }
}

/// Yıl seçimi: en eski kayıt yılından bu yıla
struct HeatYearRange {
    let first: Int
    let last: Int

    init(_ snap: StatsSnapshot) {
        last = DayKey.parts(snap.today).y
        first = DayKey.parts(min(snap.firstDay, snap.today)).y
    }

    func clamp(_ y: Int?) -> Int {
        min(last, max(first, y ?? last))
    }
}

/// ANALİZ: YILLIK HARİTA kutusu
struct HeatMapBox: View {
    let snap: StatsSnapshot
    @State var year: Int? = nil

    var body: some View {
        let range = HeatYearRange(snap)
        let y = range.clamp(year)
        let heat = HeatYear(year: y, snap: snap)
        VStack(spacing: 10) {
            HStack {
                BoxTitle(text: "YILLIK HARİTA")
                Spacer()
                Button {
                    year = range.clamp(y - 1)
                } label: {
                    PixelArt(sprite: .icBack, unit: 2, tint: y > range.first ? .white : Pal.boxLine)
                        .frame(width: 32, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(y <= range.first)
                .accessibilityLabel("Önceki yıl")
                Text(verbatim: "\(y)")
                    .font(.pixel(9))
                    .foregroundColor(Pal.yellow)
                Button {
                    year = range.clamp(y + 1)
                } label: {
                    PixelArt(sprite: .icFwd, unit: 2, tint: y < range.last ? .white : Pal.boxLine)
                        .frame(width: 32, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(y >= range.last)
                .accessibilityLabel("Sonraki yıl")
            }
            HeatGrid(heat: heat, snap: snap, ramp: HeatRamp.arcade, izin: Pal.lav,
                     future: Color(rgb: 0x16162a), mark: .white)
            HStack {
                Text(verbatim: "\(heat.studyDays) GÜN · " + TimeText.hmShort(heat.total))
                    .foregroundColor(.white)
                Spacer()
                HStack(spacing: 3) {
                    Text("AZ").foregroundColor(Pal.grey)
                    ForEach(1..<6, id: \.self) { i in
                        Rectangle()
                            .fill(HeatRamp.arcade[i])
                            .frame(width: 7, height: 7)
                    }
                    Text("ÇOK").foregroundColor(Pal.grey)
                }
                .accessibilityHidden(true)
            }
            .font(.pixel(7))
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .accessibilityElement(children: .contain)
    }
}

/// AYLIK ÖZET sayfası. `onClose` varsa ayın ilk açılışındaki pencere (TAMAM), yoksa ANALİZ'den açılmış sayfa.
struct MonthSummaryScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let month: String
    var onBack: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil

    var body: some View {
        let snap = engine.snapshot(at: Date())
        let m = MonthSummary(month: month, snap: snap, book: BadgeBook(snap))
        ScrollView {
            VStack(spacing: 14) {
                if let onBack {
                    HStack {
                        BackLink(label: "ANALİZ", action: onBack)
                        Spacer()
                    }
                }
                VStack(spacing: 10) {
                    ShadowText(text: "AYLIK ÖZET", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    Text(verbatim: MonthSummary.title(month))
                        .font(.pixel(10))
                        .foregroundColor(.white)
                }
                .padding(.top, onBack == nil ? 10 : 0)
                VStack(spacing: 10) {
                    Text("TOPLAM")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                    ShadowText(text: TimeText.hmShort(m.total), size: 30, color: Pal.yellow, shadow: Pal.red, offset: 3)
                    if let prev = m.previous {
                        let diff = m.total - prev
                        Text(verbatim: "ÖNCEKİ AYA GÖRE " + (diff >= 0 ? "+" : "-") + TimeText.hmShort(abs(diff)))
                            .font(.pixel(8))
                            .foregroundColor(diff >= 0 ? Pal.green : Color(rgb: 0xff8c5a))
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 14, leading: 8, bottom: 14, trailing: 8))
                .accessibilityElement(children: .combine)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    stat("ÇALIŞILAN GÜN", "\(m.studyDays)", Pal.cyan)
                    stat("GÜNLÜK ORT.", m.avg.map { TimeText.hmShort($0) } ?? "-", .white)
                    stat("EN İYİ GÜN", m.bestDay.map { TimeText.hmShort($0.seconds) } ?? "-", Pal.yellow,
                         sub: m.bestDay.map { DayFormat.short($0.key, today: "") })
                    stat("EN İYİ HAFTA", m.bestWeek.map { TimeText.hmShort($0.seconds) } ?? "-", Pal.yellow,
                         sub: m.bestWeek.map { DayFormat.weekRange($0.ws) })
                    stat("EN UZUN SERİ", "\(m.streak) GÜN", Color(rgb: 0xff8c5a))
                    stat("İZİN GÜNÜ", "\(m.izinDays)", Pal.lav)
                }
                if m.wins > 0 {
                    HStack(spacing: 10) {
                        PixelArt(sprite: .crown, unit: 2, tint: Pal.yellow)
                        Text(verbatim: "GRUPTA \(m.wins) HAFTA BİRİNCİ OLDUN")
                            .font(.pixel(8))
                            .foregroundColor(Pal.yellow)
                    }
                    .frame(maxWidth: .infinity)
                    .pixelBox(EdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8))
                }
                VStack(spacing: 10) {
                    BoxTitle(text: "BU AY KAZANDIĞIN ROZETLER · \(m.badges.count)")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if m.badges.isEmpty {
                        Text("BU AY ROZET YOK")
                            .font(.pixel(8))
                            .foregroundColor(Pal.grey)
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 10) {
                            ForEach(m.badges, id: \.def.id) { b in
                                CoinView(glyph: b.def.glyph, palette: b.palette, unit: 1.5)
                                    .accessibilityLabel(b.def.name)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                if let onClose {
                    Button("TAMAM", action: onClose)
                        .buttonStyle(PillButtonStyle(kind: .primary))
                        .padding(.top, 4)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    private func stat(_ label: String, _ value: String, _ color: Color, sub: String? = nil) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(7))
                .foregroundColor(Pal.red)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: value)
                .font(.pixel(13))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let sub {
                Text(verbatim: sub)
                    .font(.pixel(7))
                    .foregroundColor(Pal.grey)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 70)
        .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
        .accessibilityElement(children: .combine)
    }
}

/// Ayın ilk açılışındaki AYLIK ÖZET penceresi (şimdilik her temada ARCADE görünümü)
struct MonthResultOverlay: View {
    let month: String
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            StarField()
            MonthSummaryScreen(month: month, onClose: onClose)
                .padding(.horizontal, 16)
        }
        .preferredColorScheme(.dark)
    }
}
