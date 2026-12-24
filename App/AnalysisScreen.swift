import SwiftUI

/// Sütun grafiği: üstte değer, altta ad
struct BarItem {
    let value: String
    let height: CGFloat
    let color: Color
    var label: String? = nil
    var highlight: Bool = false
    /// Sütun yerine kedi (izin günü)
    var cat: Bool = false
}

struct BarChart: View {
    let items: [BarItem]
    var spacing: CGFloat = 6

    var body: some View {
        HStack(alignment: .bottom, spacing: spacing) {
            ForEach(0..<items.count, id: \.self) { i in
                let b = items[i]
                VStack(spacing: 6) {
                    Text(verbatim: b.value)
                        .font(.pixel(8))
                        .foregroundColor(b.highlight ? Pal.yellow : .white)
                        .lineLimit(1)
                        .fixedSize()
                    if b.cat {
                        PixelArt(sprite: .cat, unit: 1.5)
                    } else {
                        Rectangle()
                            .fill(b.color)
                            .frame(height: b.height)
                            .overlay(alignment: .trailing) {
                                Rectangle().fill(Color.black.opacity(0.28)).frame(width: 3)
                            }
                    }
                    if let label = b.label {
                        Text(verbatim: label)
                            .font(.pixel(8))
                            .foregroundColor(b.highlight ? Pal.yellow : Pal.grey)
                            .fixedSize()
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Süreye göre sütun rengi (takvimdeki renkler)
func barColor(_ seconds: Double) -> Color {
    let s = Int(seconds)
    return s < 60 ? Pal.boxLine : DayCategory.of(s).bg
}

/// Kutu başlığı: kırmızı küçük yazı
struct BoxTitle: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.pixel(8))
            .foregroundColor(Pal.red)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Yukarı / aşağı ok ve fark: "↑ 8 HAFTADA +2:29"
struct TrendLine: View {
    let text: String
    let diff: Double

    var body: some View {
        let up = diff >= 0
        HStack(spacing: 8) {
            PixelArt(sprite: up ? .upS : .downS, unit: 2, tint: up ? Pal.green : Pal.red)
            Text(verbatim: text)
                .font(.pixel(8))
                .foregroundColor(up ? Pal.green : Pal.red)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// ANALİZ sekmesi: DÜZENLE ile seçilen kartlar (1.4)
struct AnalysisScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onWeek: (String) -> Void
    var onMonth: (String) -> Void = { _ in }
    @State var editing = false

    var body: some View {
        NavLayer(open: editing, onBack: { editing = false }) {
            TimelineView(.periodic(from: .now, by: engine.phase == .running ? 5 : 60)) { context in
                let snap = engine.snapshot(at: context.date)
                let a = AnalysisModel(snap)
                ScrollView {
                    VStack(spacing: 14) {
                        header
                        ForEach(AnalysisLayout.visible) { card in
                            cardView(card, a, snap)
                        }
                    }
                    .padding(.top, 2)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
            }
        } top: {
            if editing {
                AnalysisEditScreen(onBack: { editing = false })
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            ShadowText(text: "ANALİZ", size: 18, color: Pal.yellow, shadow: Pal.red, offset: 3)
            Button {
                editing = true
            } label: {
                HStack(spacing: 6) {
                    Text("DÜZENLE")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                        .underline()
                }
                .frame(height: 32)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kartları düzenle")
        }
    }

    @ViewBuilder
    private func cardView(_ card: AnalysisCard, _ a: AnalysisModel, _ snap: StatsSnapshot) -> some View {
        switch card {
        case .week: weekBox(a)
        case .goal: GoalCard(snap: snap)
        case .weeks: weeksBox(a)
        case .weekdays: weekdaysBox(a)
        case .weekPart: weekPartBox(a)
        case .hours: hoursBox(a)
        case .session: sessionBox(a)
        case .heat: HeatMapBox(snap: snap)
        case .months: MonthListBox(snap: snap, onMonth: onMonth)
        case .streaks: StreakCard(snap: snap)
        case .breaks: BreakCard(snap: snap)
        case .monthCompare: MonthCompareCard(snap: snap)
        case .exam: ExamCard(snap: snap)
        case .nextBadge: NextBadgeCard(snap: snap)
        }
    }

    /// GEÇEN HAFTA: dokununca haftalık özet
    private func weekBox(_ a: AnalysisModel) -> some View {
        Button {
            onWeek(a.weekStart)
        } label: {
            VStack(spacing: 10) {
                BoxTitle(text: "\(a.weekLabel) · \(DayFormat.weekRange(a.weekStart))")
                HStack(alignment: .bottom, spacing: 14) {
                    ShadowText(text: TimeText.hmShort(a.weekTotal), size: 24, color: Pal.yellow, shadow: Pal.red, offset: 3)
                    Text(verbatim: "ORT \(DayFormat.avg(a.weekAvg))")
                        .font(.pixel(9))
                        .foregroundColor(Pal.grey)
                        .fixedSize()
                    Spacer(minLength: 4)
                    HStack(spacing: 8) {
                        Text("ÖZET")
                            .font(.pixel(8))
                            .foregroundColor(Pal.grey)
                        PixelArt(sprite: .playS, unit: 2, tint: Pal.grey)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(a.weekLabel): \(TimeText.hmShort(a.weekTotal)). Haftalık özeti aç")
    }

    /// HAFTA İÇİ / HAFTA SONU: son 4 haftanın günlük ortalamaları ve toplamları
    private func weekPartBox(_ a: AnalysisModel) -> some View {
        let wd = a.weekdayPart.avg ?? 0
        let we = a.weekendPart.avg ?? 0
        let top = max(wd, we)
        let both = a.weekendDiff != nil
        return VStack(spacing: 12) {
            BoxTitle(text: "HAFTA İÇİ / HAFTA SONU · SON 4 HAFTA")
            HStack(alignment: .top, spacing: 14) {
                partColumn("HAFTA İÇİ", spoken: "Hafta içi", part: a.weekdayPart, top: top, hi: both && wd > we)
                partColumn("HAFTA SONU", spoken: "Hafta sonu", part: a.weekendPart, top: top, hi: both && we > wd)
            }
            Text(verbatim: Self.partLine(a))
                .font(.pixel(8))
                .foregroundColor(both ? .white : Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }

    private func partColumn(_ name: String, spoken: String, part: AnalysisModel.WeekPart, top: Double,
                            hi: Bool) -> some View {
        let avg = part.avg
        let total = part.days > 0 ? TimeText.hmShort(part.total) : "-"
        let said = avg.map { "günlük ortalama \(OSDuration.spoken(Int($0))), toplam \(OSDuration.spoken(part.total))" }
        return VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: name)
                .font(.pixel(9))
                .foregroundColor(.white)
            Text("GÜNLÜK ORT.")
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
            Text(verbatim: DayFormat.avg(avg))
                .font(.pixel(16))
                .foregroundColor(hi ? Pal.yellow : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            ProgressCells(fraction: top > 0 ? (avg ?? 0) / top : 0, color: barColor(avg ?? 0))
            Text(verbatim: "TOPLAM \(total)")
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spoken): \(said ?? "kayıt yok")")
    }

    /// "HAFTA SONU GÜNDE 2:24 DAHA AZ"
    static func partLine(_ a: AnalysisModel) -> String {
        guard let diff = a.weekendDiff else { return "VERİ BİRİKİYOR" }
        let minutes = Int((abs(diff) / 60).rounded())
        if minutes == 0 {
            return "HAFTA İÇİ VE HAFTA SONU AYNI"
        }
        return "HAFTA SONU GÜNDE \(TimeText.hmShort(minutes * 60)) DAHA \(diff < 0 ? "AZ" : "FAZLA")"
    }

    private func weeksBox(_ a: AnalysisModel) -> some View {
        let top = max(1, a.weeks.compactMap { $0.avg }.max() ?? 1)
        let items = a.weeks.enumerated().map { i, w -> BarItem in
            guard let v = w.avg else {
                return BarItem(value: "-", height: 0, color: .clear, highlight: i == 7)
            }
            return BarItem(value: DayFormat.avg(v), height: CGFloat(max(3, (v / top * 110).rounded())), color: barColor(v),
                           highlight: i == 7)
        }
        return VStack(spacing: 12) {
            BoxTitle(text: "SON 8 HAFTA · GÜNLÜK ORTALAMA")
            BarChart(items: items)
                .frame(height: 130, alignment: .bottom)
            VStack(spacing: 0) {
                Rectangle().fill(Pal.boxLine).frame(height: 2)
                HStack {
                    Text(verbatim: DayFormat.short(a.weeks.first?.ws ?? "", today: DayKey.key(Date())))
                    Spacer()
                    Text(verbatim: DayFormat.short(a.weeks.last?.ws ?? "", today: DayKey.key(Date())))
                }
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
                .padding(.top, 8)
            }
            if let t = a.trend {
                let sign = t.diff >= 0 ? "+" : "-"
                TrendLine(text: "\(t.weeks) HAFTADA \(sign)\(DayFormat.avg(abs(t.diff)))", diff: t.diff)
            } else {
                Text("VERİ BİRİKİYOR")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }

    private func weekdaysBox(_ a: AnalysisModel) -> some View {
        let vals = a.weekdays.compactMap { $0 }
        let hi = vals.max() ?? 0
        let lo = vals.min() ?? 0
        let showBest = vals.count > 1
        let items = a.weekdays.enumerated().map { i, v -> BarItem in
            guard let v = v else {
                return BarItem(value: "-", height: 0, color: .clear, label: DayFormat.weekdays[i])
            }
            return BarItem(value: DayFormat.avg(v), height: CGFloat(max(3, (v / max(hi, 1) * 100).rounded())), color: barColor(v),
                           label: DayFormat.weekdays[i], highlight: showBest && v == hi)
        }
        let strong = a.weekdays.firstIndex { $0 == hi } ?? 0
        let weak = a.weekdays.firstIndex { $0 == lo } ?? 0
        return VStack(spacing: 12) {
            BoxTitle(text: "HAFTANIN GÜNLERİ · ORTALAMA")
            BarChart(items: items)
                .frame(height: 134, alignment: .bottom)
            if showBest {
                HStack {
                    Text(verbatim: "EN GÜÇLÜ: \(DayFormat.weekdaysLong[strong])").foregroundColor(Pal.yellow)
                    Spacer(minLength: 6)
                    Text(verbatim: "EN ZAYIF: \(DayFormat.weekdaysLong[weak])").foregroundColor(Pal.grey)
                }
                .font(.pixel(8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }

    private func hoursBox(_ a: AnalysisModel) -> some View {
        let top = max(1, a.hours.max() ?? 1)
        let best = a.bestWindow
        let bestStart = Int(best?.prefix(2) ?? "") ?? -10
        return VStack(spacing: 12) {
            BoxTitle(text: "GÜNÜN SAATLERİ · SON 4 HAFTA")
            if best == nil {
                Text("VERİ BİRİKİYOR")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(0..<24, id: \.self) { i in
                        let v = a.hours[i]
                        Rectangle()
                            .fill(i >= bestStart && i < bestStart + 3 ? Pal.yellow : Color(rgb: 0x00a6c7))
                            .frame(height: CGFloat(v > 0 ? max(2, (v / top * 80).rounded()) : 0))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 84, alignment: .bottom)
                .accessibilityHidden(true)
                VStack(spacing: 0) {
                    Rectangle().fill(Pal.boxLine).frame(height: 2)
                    HStack {
                        Text(verbatim: "00")
                        Spacer()
                        Text(verbatim: "06")
                        Spacer()
                        Text(verbatim: "12")
                        Spacer()
                        Text(verbatim: "18")
                        Spacer()
                        Text(verbatim: "23")
                    }
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                    .padding(.top, 8)
                }
                HStack {
                    Text(verbatim: "EN VERİMLİ: \(best ?? "")").foregroundColor(Pal.yellow)
                    Spacer(minLength: 6)
                    if let weak = a.weakestHour {
                        Text(verbatim: "EN ZAYIF: \(weak)").foregroundColor(Pal.grey)
                    }
                }
                .font(.pixel(8))
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }

    private func sessionBox(_ a: AnalysisModel) -> some View {
        VStack(spacing: 12) {
            BoxTitle(text: "OTURUM KARNESİ")
            HStack(alignment: .top, spacing: 8) {
                stat("ORT. OTURUM", a.session.map { DayFormat.sessionLength($0.average) } ?? "-")
                stat("EN UZUN", a.session.map { TimeText.hmShort($0.longest) } ?? "-")
                stat("GÜNLÜK", a.session.map { "\($0.perDay) OTURUM" } ?? "-")
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(verbatim: value)
                .font(.pixel(12))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// HAFTALIK ÖZET
struct WeeklyScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let weekStart: String
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 5 : 60)) { context in
            let snap = engine.snapshot(at: context.date)
            ScrollView {
                page(WeekModel(snap, weekStart: weekStart), snapshot: snap)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func page(_ w: WeekModel, snapshot s: StatsSnapshot) -> some View {
        let best = w.bestIndex.flatMap { i in w.values[i].map { (i, $0) } }
        let top = max(1, best?.1 ?? 1)
        let items = (0..<7).map { i -> BarItem in
            let name = DayFormat.weekdays[i]
            guard let v = w.values[i] else {
                return BarItem(value: "", height: 0, color: .clear, label: name)
            }
            if v <= 0 && s.isIzin(w.keys[i]) {
                return BarItem(value: "", height: 0, color: .clear, label: name, cat: true)
            }
            return BarItem(value: TimeText.hmShort(v), height: CGFloat(v <= 0 ? 3 : max(3, (Double(v) / Double(top) * 100).rounded())),
                           color: barColor(Double(v)), label: name, highlight: i == w.bestIndex)
        }
        return VStack(spacing: 14) {
            HStack {
                BackLink(label: "ANALİZ", action: onBack)
                Spacer()
            }
            VStack(spacing: 10) {
                ShadowText(text: "HAFTALIK ÖZET", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                Text(verbatim: DayFormat.weekRange(w.ws, spaced: true))
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            VStack(spacing: 12) {
                Text("HAFTANIN TOPLAMI")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                ShadowText(text: TimeText.hmShort(w.total), size: 30, color: Pal.yellow, shadow: Pal.red, offset: 3)
                if let d = w.diff {
                    if d == 0 {
                        Text("GEÇEN HAFTAYLA AYNI")
                            .font(.pixel(8))
                            .foregroundColor(Pal.grey)
                    } else {
                        HStack(spacing: 8) {
                            PixelArt(sprite: d > 0 ? .upS : .downS, unit: 2, tint: d > 0 ? Pal.green : Pal.red)
                            Text(verbatim: "GEÇEN HAFTAYA GÖRE \(d > 0 ? "+" : "-")\(TimeText.hmShort(abs(d)))")
                                .font(.pixel(8))
                                .foregroundColor(d > 0 ? Pal.green : Pal.red)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 16, leading: 12, bottom: 16, trailing: 12))
            HStack(spacing: 10) {
                StatBox(label: "ORTALAMA", value: DayFormat.avg(w.average))
                VStack(spacing: 8) {
                    Text("EN İYİ GÜN")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                    Text(verbatim: best.map { "\(DayFormat.weekdays[$0.0]) \(TimeText.hmShort($0.1))" } ?? "-")
                        .font(.pixel(14))
                        .foregroundColor(Pal.yellow)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
                .accessibilityElement(children: .combine)
            }
            VStack(spacing: 12) {
                BoxTitle(text: "GÜNLER")
                BarChart(items: items)
                    .frame(height: 134, alignment: .bottom)
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
            if w.total > 0 {
                SaveToPhotosButton(seconds: w.total, week: true, onDialog: onDialog)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }
}
