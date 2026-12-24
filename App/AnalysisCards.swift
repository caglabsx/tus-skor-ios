import SwiftUI

// İSTATİSTİK KARTLARI (1.4): ANALİZ sayfası kartlardan oluşur. DÜZENLE ile kartlar açılıp kapanır ve
// sıraları değişir. Yeni kartlar (hedef dışında) başta kapalı.

enum AnalysisCard: String, CaseIterable, Identifiable {
    case week, goal, weeks, weekdays, weekPart, hours, session, heat, months
    case streaks, breaks, monthCompare, exam, nextBadge

    var id: String { rawValue }

    /// DÜZENLE listesindeki ad
    var name: String {
        switch self {
        case .week: return "GEÇEN HAFTA"
        case .goal: return "GÜNLÜK HEDEF"
        case .weeks: return "SON 8 HAFTA"
        case .weekdays: return "HAFTANIN GÜNLERİ"
        case .weekPart: return "HAFTA İÇİ · HAFTA SONU"
        case .hours: return "GÜNÜN SAATLERİ"
        case .session: return "OTURUM KARNESİ"
        case .heat: return "YILLIK HARİTA"
        case .months: return "AYLIK ÖZET"
        case .streaks: return "SERİLER"
        case .breaks: return "MOLA KARNESİ"
        case .monthCompare: return "BU AY · GEÇEN AY"
        case .exam: return "SINAVA KADAR"
        case .nextBadge: return "SIRADAKİ ROZET"
        }
    }

    /// Başta kapalı olanlar
    static let hiddenByDefault: Set<AnalysisCard> = [.streaks, .breaks, .monthCompare, .exam, .nextBadge]
}

/// Kartların sırası ve görünürlüğü (telefonda saklanır)
enum AnalysisLayout {
    static let orderKey = "analiz.sira"
    static let hiddenKey = "analiz.gizli"

    static var order: [AnalysisCard] {
        let saved = (UserDefaults.standard.string(forKey: orderKey) ?? "")
            .split(separator: ",").compactMap { AnalysisCard(rawValue: String($0)) }
        var list: [AnalysisCard] = []
        for c in saved where !list.contains(c) {
            list.append(c)
        }
        // Sonradan eklenen kartlar sona
        for c in AnalysisCard.allCases where !list.contains(c) {
            list.append(c)
        }
        return list
    }

    static var hidden: Set<AnalysisCard> {
        guard let raw = UserDefaults.standard.string(forKey: hiddenKey) else {
            return AnalysisCard.hiddenByDefault
        }
        return Set(raw.split(separator: ",").compactMap { AnalysisCard(rawValue: String($0)) })
    }

    static var visible: [AnalysisCard] {
        let h = hidden
        return order.filter { !h.contains($0) }
    }

    static func save(order: [AnalysisCard], hidden: Set<AnalysisCard>) {
        UserDefaults.standard.set(order.map { $0.rawValue }.joined(separator: ","), forKey: orderKey)
        UserDefaults.standard.set(hidden.map { $0.rawValue }.sorted().joined(separator: ","), forKey: hiddenKey)
    }
}

// MARK: Hesaplar

/// SERİLER: her gün en az 1 saat (izin günleri bozmaz, bugün henüz bitmedi)
struct StreakStats {
    let current: Int
    let best: Int
    let bestEnd: String?

    init(_ s: StatsSnapshot) {
        var cur = 0
        var best = 0
        var bestEnd: String?
        let start = DayKey.number(min(s.firstDay, s.today))
        for n in start...DayKey.number(s.today) {
            let k = DayKey.key(number: n)
            if s.total(k) >= 3600 {
                cur += 1
                if cur > best {
                    best = cur
                    bestEnd = k
                }
            } else if !s.isIzin(k) && k != s.today {
                cur = 0
            }
        }
        current = cur
        self.best = best
        self.bestEnd = bestEnd
    }
}

/// MOLA KARNESİ: son 4 hafta (mola kayıtları 1.3'ten beri tutuluyor)
struct BreakStats {
    /// Çalışılan günlerde günlük ortalama mola sayısı
    let perDay: Double
    /// Ortalama mola süresi (saniye)
    let average: Double
    /// Her 1 saat çalışmaya düşen mola (dakika)
    let perHour: Double

    init?(_ s: StatsSnapshot) {
        var count = 0
        var seconds = 0
        var study = 0
        var days = 0
        for i in 0..<28 {
            let k = DayKey.add(s.today, -i)
            let t = s.total(k)
            guard t >= 60, let info = s.data.days[k], let mc = info.mc else { continue }
            count += mc
            seconds += info.mt ?? 0
            study += t
            days += 1
        }
        guard days > 0, study > 0 else { return nil }
        perDay = Double(count) / Double(days)
        average = count > 0 ? Double(seconds) / Double(count) : 0
        perHour = Double(seconds) / 60 / (Double(study) / 3600)
    }
}

/// BU AY · GEÇEN AY: ayın aynı gününe kadar
struct MonthCompare {
    let thisMonth: Int
    let lastMonth: Int
    let day: Int

    init(_ s: StatsSnapshot) {
        let p = DayKey.parts(s.today)
        day = p.d
        var a = 0
        for d in 1...p.d {
            a += s.total(DayKey.make(p.y, p.m, d))
        }
        let ly = p.m == 1 ? p.y - 1 : p.y
        let lm = p.m == 1 ? 12 : p.m - 1
        let n = min(p.d, DayKey.daysInMonth(y: ly, m: lm))
        var b = 0
        for d in 1...n {
            b += s.total(DayKey.make(ly, lm, d))
        }
        thisMonth = a
        lastMonth = b
    }
}

/// SIRADAKİ ROZET: kazanılmamış (gizli olmayan) rozetlerden en çok ilerleyeni
enum NextBadge {
    static func pick(_ book: BadgeBook) -> BadgeStatus? {
        book.sections.flatMap { $0.items }
            .filter { $0.earned == nil && !$0.def.secret && ($0.fraction ?? 0) < 1 && ($0.fraction ?? 0) > 0 }
            .max { ($0.fraction ?? 0) < ($1.fraction ?? 0) }
    }
}

// MARK: ARCADE kartları

/// İnce ilerleme çubuğu
struct PixelBar: View {
    let fraction: Double
    var color: Color = Pal.green

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(Pal.boxLine)
                Rectangle().fill(color).frame(width: g.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

struct ArcadeStat: View {
    let label: String
    let value: String
    var color: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: value)
                .font(.pixel(12))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// GÜNLÜK HEDEF kartı
struct GoalCard: View {
    let snap: StatsSnapshot

    var body: some View {
        VStack(spacing: 12) {
            BoxTitle(text: "GÜNLÜK HEDEF")
            if let g = DailyGoal.summary(snap), DailyGoal.current(snap.data, today: snap.today) != nil || g.monthDays > 0 {
                let mine = snap.total(snap.today)
                if let t = g.todayTarget {
                    HStack {
                        Text(verbatim: "BUGÜN \(TimeText.hmShort(mine)) / \(TimeText.hmShort(t))")
                            .foregroundColor(g.todayHit ? Pal.green : .white)
                        Spacer()
                        Text(verbatim: g.todayHit ? "TAMAM!" : "\(Int(Double(mine) / Double(t) * 100))%")
                            .foregroundColor(g.todayHit ? Pal.green : Pal.yellow)
                    }
                    .font(.pixel(9))
                    PixelBar(fraction: Double(mine) / Double(t), color: g.todayHit ? Pal.green : Pal.yellow)
                } else {
                    Text(snap.isIzin(snap.today) ? "BUGÜN İZİN GÜNÜ" : "BUGÜN HEDEF YOK")
                        .font(.pixel(9))
                        .foregroundColor(Pal.lav)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(alignment: .top, spacing: 8) {
                    ArcadeStat(label: "BU AY", value: "\(g.monthHit)/\(g.monthDays) GÜN")
                    ArcadeStat(label: "HEDEF SERİSİ", value: "\(g.streak) GÜN", color: Pal.yellow)
                    ArcadeStat(label: "EN İYİ SERİ", value: "\(g.best) GÜN")
                }
            } else {
                Text("Ayarlar'dan günlük hedefini koyunca burada ilerlemeni ve hedef serini görürsün.")
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }
}

/// SERİLER kartı
struct StreakCard: View {
    let snap: StatsSnapshot

    var body: some View {
        let st = StreakStats(snap)
        VStack(spacing: 12) {
            BoxTitle(text: "SERİLER · HER GÜN EN AZ 1 SAAT")
            HStack(alignment: .top, spacing: 8) {
                ArcadeStat(label: "ŞU ANKİ SERİ", value: "\(st.current) GÜN", color: Pal.yellow)
                ArcadeStat(label: "EN UZUN SERİ", value: "\(st.best) GÜN")
            }
            Text("İzin günleri seriyi bozmaz.")
                .font(.custom("VT323-Regular", fixedSize: 18))
                .foregroundColor(Pal.grey)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }
}

/// MOLA KARNESİ kartı
struct BreakCard: View {
    let snap: StatsSnapshot

    var body: some View {
        VStack(spacing: 12) {
            BoxTitle(text: "MOLA KARNESİ · SON 4 HAFTA")
            if let b = BreakStats(snap) {
                HStack(alignment: .top, spacing: 8) {
                    ArcadeStat(label: "GÜNDE", value: String(format: "%.1f MOLA", b.perDay))
                    ArcadeStat(label: "ORT. MOLA", value: DayFormat.sessionLength(b.average))
                    ArcadeStat(label: "SAATTE", value: "\(Int(b.perHour.rounded())) DK")
                }
                Text("SAATTE: her 1 saat çalışmaya düşen mola süresi.")
                    .font(.custom("VT323-Regular", fixedSize: 18))
                    .foregroundColor(Pal.grey)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Kronometrede PAUSE'a bastığın molalar burada toplanır.")
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }
}

/// BU AY · GEÇEN AY kartı
struct MonthCompareCard: View {
    let snap: StatsSnapshot

    var body: some View {
        let m = MonthCompare(snap)
        VStack(spacing: 12) {
            BoxTitle(text: "BU AY · GEÇEN AY · İLK \(m.day) GÜN")
            HStack(alignment: .top, spacing: 8) {
                ArcadeStat(label: "BU AY", value: TimeText.hmShort(m.thisMonth), color: Pal.yellow)
                ArcadeStat(label: "GEÇEN AY", value: TimeText.hmShort(m.lastMonth))
            }
            if m.lastMonth > 0 || m.thisMonth > 0 {
                let d = m.thisMonth - m.lastMonth
                TrendLine(text: (d >= 0 ? "GEÇEN AYDAN +" : "GEÇEN AYDAN -") + TimeText.hmShort(abs(d)), diff: Double(d))
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }
}

/// SINAVA KADAR kartı
struct ExamCard: View {
    let snap: StatsSnapshot
    @AppStorage(ExamDate.key) private var exam = ""

    var body: some View {
        VStack(spacing: 12) {
            BoxTitle(text: "SINAVA KADAR")
            if let days = ExamDate.daysLeft(exam.isEmpty ? nil : exam, now: snap.now) {
                let avg = snap.average((1...28).map { DayKey.add(snap.today, -$0) }) ?? 0
                HStack(alignment: .top, spacing: 8) {
                    ArcadeStat(label: "KALAN", value: "\(days) GÜN", color: Pal.red)
                    ArcadeStat(label: "GÜNLÜK ORT.", value: DayFormat.avg(avg > 0 ? avg : nil))
                }
                if avg >= 60 {
                    Text(verbatim: "Bu hızla sınava kadar yaklaşık \(Int(avg * Double(days) / 3600)) saat daha çalışırsın.")
                        .font(.custom("VT323-Regular", fixedSize: 20))
                        .foregroundColor(Pal.yellow)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("Ayarlar'dan sınav tarihini seçince burada kalan günü ve tahmini toplam süreni görürsün.")
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }
}

/// SIRADAKİ ROZET kartı
struct NextBadgeCard: View {
    let snap: StatsSnapshot

    var body: some View {
        VStack(spacing: 12) {
            BoxTitle(text: "SIRADAKİ ROZET")
            if let b = NextBadge.pick(BadgeBook(snap)) {
                HStack(spacing: 14) {
                    CoinView(glyph: b.def.glyph, palette: b.palette, unit: 2)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: b.def.name)
                            .font(.pixel(9))
                            .foregroundColor(.white)
                        if let p = b.progress {
                            Text(verbatim: p)
                                .font(.pixel(7))
                                .foregroundColor(Pal.grey)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        PixelBar(fraction: b.fraction ?? 0, color: Pal.yellow)
                    }
                }
                Text(verbatim: b.def.info)
                    .font(.custom("VT323-Regular", fixedSize: 18))
                    .foregroundColor(Pal.grey)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Şimdilik yakın bir rozet yok. Çalışmaya devam!")
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .accessibilityElement(children: .combine)
    }
}

/// DÜZENLE: kartları aç-kapa ve sırala
struct AnalysisEditScreen: View {
    let onBack: () -> Void
    @State var order: [AnalysisCard] = AnalysisLayout.order
    @State var hidden: Set<AnalysisCard> = AnalysisLayout.hidden

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "ANALİZ", action: onBack)
                    Spacer()
                }
                ShadowText(text: "KARTLAR", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                Text("Açık kartlar ANALİZ'de bu sırayla görünür.")
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                VStack(spacing: 0) {
                    ForEach(Array(order.enumerated()), id: \.element) { i, card in
                        row(card, index: i)
                        if i < order.count - 1 {
                            Rectangle().fill(Pal.rowLine).frame(height: 2)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10))
                Button("VARSAYILANA DÖN") {
                    order = AnalysisCard.allCases
                    hidden = AnalysisCard.hiddenByDefault
                    save()
                }
                .buttonStyle(PillButtonStyle(kind: .secondary))
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    private func row(_ card: AnalysisCard, index i: Int) -> some View {
        let on = !hidden.contains(card)
        return HStack(spacing: 6) {
            Text(verbatim: card.name)
                .font(.pixel(8))
                .foregroundColor(on ? .white : Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            arrow(up: true, enabled: i > 0) {
                order.swapAt(i, i - 1)
                save()
            }
            .accessibilityLabel("\(card.name) yukarı")
            arrow(up: false, enabled: i < order.count - 1) {
                order.swapAt(i, i + 1)
                save()
            }
            .accessibilityLabel("\(card.name) aşağı")
            PixelSwitch(on: on) {
                if on {
                    hidden.insert(card)
                } else {
                    hidden.remove(card)
                }
                save()
            }
            .accessibilityLabel(card.name)
        }
        .frame(height: 48)
    }

    private func arrow(up: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            PixelArt(sprite: up ? .upS : .downS, unit: 2, tint: enabled ? Pal.yellow : Pal.boxLine)
                .frame(width: 30, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func save() {
        AnalysisLayout.save(order: order, hidden: hidden)
    }
}
