import SwiftUI

// UZAY: Telemetri (ANALİZ sekmesi) ve Haftalık Rapor.

// MARK: Sütun grafiği

/// Sütun grafiğinin bir sütunu
struct UzayBar {
    var value: Double = 0
    /// Sütunun üstündeki yazı
    var text: String? = nil
    /// Çizginin altındaki ad
    var label: String? = nil
    /// Vurgulanan sütun (en iyi)
    var hi = false
}

/// LED dilimli sütunlar: dilimler alttan yukarı yanar; üstte değer, çizginin altında ad.
struct UzayBarChart: View {
    let bars: [UzayBar]
    var hiColor: Color = UzayPal.bright
    /// En uzun sütunun boyu
    var maxH: CGFloat = 50
    /// Sütun genişliğinin sütun aralığına oranı
    var frac: CGFloat = 0.58
    var seg: CGFloat = 2.67
    var gap: CGFloat = 1.33
    /// Sütunların üstünde yazı var mı
    var texts = true
    /// Çizginin altında ad var mı
    var labels = true
    /// Vurgulanan sütunun adı da vurgu renginde mi
    var labelHi = true
    /// Ekran okuyucunun okuyacağı özet
    var spoken = ""

    var body: some View {
        let w = UzayM.w
        let cw = (w - UzayM.box * 2) / CGFloat(max(bars.count, 1))
        let top = max(bars.map { $0.value }.max() ?? 0, 0.000_001)
        let base: CGFloat = (texts ? 13.33 : 1.33) + maxH
        let step = seg + gap
        let counts: [Int] = bars.map { Self.count($0.value, top: top, maxH: maxH, step: step) }
        let colors: [Color] = bars.map { $0.hi ? hiColor : UzayPal.fill3 }
        let height: CGFloat = base + 2.67 + (labels ? 16 : 0)
        ZStack(alignment: .topLeading) {
            segments(counts: counts, colors: colors, cw: cw, base: base)
                .frame(width: w, height: height)
            if texts {
                ForEach(0..<bars.count, id: \.self) { i in
                    if bars[i].text != nil {
                        valueText(i, count: counts[i], cw: cw, base: base)
                    }
                }
            }
            if labels {
                ForEach(0..<bars.count, id: \.self) { i in
                    if bars[i].label != nil {
                        labelText(i, cw: cw, base: base)
                    }
                }
            }
        }
        .frame(width: w, height: height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHidden(spoken.isEmpty)
    }

    /// Bir sütundaki yanan dilim sayısı
    static func count(_ value: Double, top: Double, maxH: CGFloat, step: CGFloat) -> Int {
        let h = CGFloat(value / top) * maxH
        if h <= 0 {
            return 0
        }
        return max(1, Int((h / step).rounded()))
    }

    private func segments(counts: [Int], colors: [Color], cw: CGFloat, base: CGFloat) -> some View {
        let x0 = UzayM.box
        let w = UzayM.w
        let bw = cw * frac
        let s = seg
        let step = seg + gap
        let line = UzayPal.line
        return Canvas { ctx, _ in
            for i in 0..<counts.count {
                let c = x0 + cw * (CGFloat(i) + 0.5)
                for k in 0..<counts[i] {
                    let yb = base - CGFloat(k) * step
                    ctx.fill(Path(CGRect(x: c - bw / 2, y: yb - s, width: bw, height: s)), with: .color(colors[i]))
                }
            }
            ctx.fill(Path(CGRect(x: x0, y: base + 2.33, width: w - x0 * 2, height: 0.67)), with: .color(line))
        }
    }

    private func valueText(_ i: Int, count: Int, cw: CGFloat, base: CGFloat) -> some View {
        let b = bars[i]
        let topY: CGFloat = count > 0 ? base - CGFloat(count - 1) * (seg + gap) - seg : base
        let color: Color = b.hi ? hiColor : (count > 0 ? UzayPal.text : UzayPal.dim)
        return Text(verbatim: b.text ?? "")
            .font(UzayPal.vt(10))
            .foregroundColor(color)
            .fixedSize()
            .position(x: UzayM.box + cw * (CGFloat(i) + 0.5), y: topY - 7.33)
    }

    private func labelText(_ i: Int, cw: CGFloat, base: CGFloat) -> some View {
        let b = bars[i]
        return Text(verbatim: b.label ?? "")
            .font(UzayPal.vt(10))
            .foregroundColor(labelHi && b.hi ? hiColor : UzayPal.dim)
            .fixedSize()
            .position(x: UzayM.box + cw * (CGFloat(i) + 0.5), y: base + 11.33)
    }
}

/// Yukarı ya da aşağı dolu üçgen (artış, azalış)
struct UzayArrow: Shape {
    var down = false

    func path(in r: CGRect) -> Path {
        var p = Path()
        if down {
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        } else {
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.midX, y: r.minY))
        }
        p.closeSubpath()
        return p
    }
}

/// Okla birlikte tek satır: "▲ 8 HAFTADA GÜNLÜK ORTALAMAN 1 SA 53 DK ARTTI"
struct UzayTrendRow: View {
    let text: String
    let color: Color
    /// true: yukarı ok, false: aşağı ok, nil: ok yok
    let up: Bool?
    var size: CGFloat = 11.33

    var body: some View {
        HStack(spacing: 4.67) {
            if let up = up {
                UzayArrow(down: !up)
                    .fill(color)
                    .frame(width: 7.33, height: 7)
            }
            Text(verbatim: text)
                .font(UzayPal.vt(size))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, UzayM.text)
        .frame(height: 14)
        .accessibilityElement(children: .combine)
    }
}

/// Başlık ve değer kutusu (ORTALAMA, EN İYİ GÜN, oturum karnesi)
struct UzayValueBox: View {
    let label: String
    let value: String
    var color: Color = UzayPal.bright
    var line: Color = UzayPal.text
    /// true: başlık piksel yazı, false: VT323
    var pixelLabel = true
    var valueSize: CGFloat = 15.33

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: label)
                .font(pixelLabel ? Font.pixel(7) : UzayPal.vt(10))
                .foregroundColor(UzayPal.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: pixelLabel ? 7 : 10)
                .padding(.top, pixelLabel ? 6.5 : 7)
            Text(verbatim: value)
                .font(UzayPal.vt(valueSize))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: valueSize)
                .padding(.top, pixelLabel ? 5.5 : 5.33)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, pixelLabel ? 6 : 5.33)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(Rectangle().strokeBorder(line, lineWidth: 0.67))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Telemetri

/// Hafta içi ya da hafta sonu kutusu (Telemetri): ad, günlük ortalama, LED çubuk ve toplam
struct UzayWeekPartBox: View {
    let name: String
    let part: AnalysisModel.WeekPart
    /// İki ortalamadan büyüğü (çubuğun dolu boyu)
    let top: Double
    /// Çubuk parlak yeşil mi
    let hi: Bool

    var body: some View {
        let avg = part.avg
        let total = part.days > 0 ? UzayFmt.dur(part.total) : "-"
        let said = avg.map { "günlük ortalama \(OSDuration.spoken(Int($0))), toplam \(OSDuration.spoken(part.total))" }
        ZStack(alignment: .topLeading) {
            Text(verbatim: name)
                .font(.pixel(7))
                .foregroundColor(UzayPal.text)
                .frame(height: 10)
                .offset(x: 6, y: 6.33)
            Text("GÜNLÜK ORTALAMA")
                .font(UzayPal.vt(10))
                .foregroundColor(UzayPal.dim)
                .frame(height: 12)
                .offset(x: 6, y: 20.67)
            Text(verbatim: UzayAnalysisView.avgText(avg))
                .font(UzayPal.vt(16.67))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: 18)
                .offset(x: 5.33, y: 31.67)
            UzayLED(fraction: top > 0 ? (avg ?? 0) / top : 0, color: hi ? UzayPal.bright : UzayPal.fill3)
                .frame(height: 5.33)
                .padding(.horizontal, 6)
                .offset(y: 50.67)
            Text(verbatim: "TOPLAM \(total)")
                .font(UzayPal.vt(10.67))
                .foregroundColor(UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 12)
                .offset(x: 6, y: 62)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(Rectangle().strokeBorder(UzayPal.text, lineWidth: 0.67))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name.lowercased(with: UzayFmt.tr)): \(said ?? "kayıt yok")")
    }
}

/// UZAY: Telemetri. Geçen haftanın kartı (dokununca haftalık rapor), son 8 hafta, haftanın günleri,
/// hafta içi / hafta sonu, günün saatleri ve oturum karnesi.
struct UzayAnalysisView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onWeek: (String) -> Void
    var onMonth: (String) -> Void = { _ in }
    @State var editing = false

    var body: some View {
        NavLayer(uzay: editing, onBack: { editing = false }) {
            TimelineView(.periodic(from: .now, by: engine.phase == .running ? 5 : 60)) { context in
                ZStack(alignment: .topLeading) {
                    UzayTabTitle(text: "TELEMETRİ")
                    Button {
                        Feedback.shared.tap()
                        editing = true
                    } label: {
                        Text("DÜZENLE")
                            .font(UzayPal.vt(11.33))
                            .foregroundColor(UzayPal.dim)
                            .underline()
                            .frame(height: 20)
                            .padding(.horizontal, UzayM.text)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(width: UzayM.w, alignment: .trailing)
                    .accessibilityLabel("Kartları düzenle")
                    UzayScrollArea(top: UzayM.tabTop) {
                        let snap = engine.snapshot(at: context.date)
                        content(AnalysisModel(snap), snap: snap, today: DayKey.key(context.date))
                    }
                }
                .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
            }
        } top: {
            if editing {
                UzayAnalysisEditView(onBack: { editing = false })
            }
        }
    }

    private func content(_ a: AnalysisModel, snap: StatsSnapshot, today: String) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(AnalysisLayout.visible.enumerated()), id: \.element) { i, card in
                cardView(card, a, snap: snap, today: today)
                    .padding(.top, i == 0 ? 3.33 : 10.67)
            }
            if BuildKind.isTestFlight {
                // Haritadaki TEST düğmesiyle eklenen süre bugüne sayılır; bu haftanın raporunda yolculuk görünür
                Button {
                    onWeek(DayKey.weekStart(today))
                } label: {
                    Text("BU HAFTANIN RAPORU · YALNIZCA TESTFLIGHT")
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(UzayPal.amber)
                        .underline()
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                .accessibilityLabel("Bu haftanın raporu. Yalnızca TestFlight'ta.")
            }
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    @ViewBuilder
    private func cardView(_ card: AnalysisCard, _ a: AnalysisModel, snap: StatsSnapshot, today: String) -> some View {
        switch card {
        case .week:
            weekCard(a)
        case .goal:
            UzayGoalCard(snap: snap)
        case .weeks:
            let trend = Self.trend(a)
            VStack(spacing: 0) {
                UzaySection(title: "SON 8 HAFTA", right: "GÜNLÜK ORTALAMA")
                UzayBarChart(bars: weekBars(a, today: today), maxH: 50, labelHi: false,
                             spoken: weekSpoken(a))
                    .padding(.top, 7.67)
                UzayTrendRow(text: trend.text, color: trend.color, up: trend.up)
            }
        case .weekdays:
            VStack(spacing: 0) {
                UzaySection(title: "HAFTANIN GÜNLERİ", right: "ORTALAMA")
                UzayBarChart(bars: weekdayBars(a), hiColor: UzayPal.amber, maxH: 46.67, spoken: weekdaySpoken(a))
                    .padding(.top, 7.67)
                strongWeakRow(a)
            }
        case .weekPart:
            VStack(spacing: 0) {
                UzaySection(title: "HAFTA İÇİ / HAFTA SONU", right: "SON 4 HAFTA")
                weekPartBoxes(a)
                    .padding(.top, 7.67)
                UzayTrendRow(text: Self.partLine(a), color: a.weekendDiff == nil ? UzayPal.dim : UzayPal.text, up: nil)
                    .padding(.top, 5)
            }
        case .hours:
            VStack(spacing: 0) {
                UzaySection(title: "GÜNÜN SAATLERİ", right: "SON 4 HAFTA")
                hoursBlock(a)
                    .padding(.top, 7.67)
            }
        case .session:
            VStack(spacing: 0) {
                UzaySection(title: "OTURUM KARNESİ")
                sessionCards(a)
                    .padding(.top, 7.67)
            }
        case .heat:
            UzayHeatBlock(snap: snap)
        case .months:
            UzayMonthList(snap: snap, onMonth: onMonth)
        case .streaks:
            UzayStreakCard(snap: snap)
        case .breaks:
            UzayBreakCard(snap: snap)
        case .monthCompare:
            UzayMonthCompareCard(snap: snap)
        case .exam:
            UzayExamCard(snap: snap)
        case .nextBadge:
            UzayNextBadgeCard(snap: snap)
        }
    }

    /// GEÇEN HAFTA kartı: dokununca haftalık rapor açılır
    private func weekCard(_ a: AnalysisModel) -> some View {
        let total = UzayFmt.dur(a.weekTotal)
        let avg = Self.avgText(a.weekAvg)
        let range = UzayFmt.weekRange(a.weekStart)
        return Button {
            Feedback.shared.tap()
            onWeek(a.weekStart)
        } label: {
            ZStack(alignment: .topLeading) {
                Text(verbatim: "\(a.weekLabel) · \(range)")
                    .font(.pixel(7.33))
                    .foregroundColor(UzayPal.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 8.67)
                    .offset(y: 11)
                Text(verbatim: total)
                    .font(UzayPal.vt(20.67))
                    .foregroundColor(UzayPal.bright)
                    .lineLimit(1)
                    .uzayGlow(radius: 2)
                    .offset(x: 8, y: 23)
                Text(verbatim: "GÜNLÜK ORT. \(avg)")
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .offset(x: 8.67, y: 43.67)
                HStack(spacing: 3.33) {
                    Text("ÖZET")
                        .font(UzayPal.vt(13.33))
                        .foregroundColor(UzayPal.text)
                    UzayTriangle()
                        .fill(UzayPal.text)
                        .frame(width: 6, height: 9.33)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 8.67)
                .offset(y: 24.33)
            }
            .frame(width: UzayM.w - UzayM.box * 2, height: 60, alignment: .topLeading)
            .overlay(Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1))
            .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67).padding(2.33))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(a.weekLabel.lowercased(with: UzayFmt.tr)), \(range): \(total). Günlük ortalama \(avg)")
        .accessibilityHint("Haftalık raporu açar")
    }

    /// Son 8 hafta: günlük ortalamalar; ilk ve son haftanın tarihi altta
    private func weekBars(_ a: AnalysisModel, today: String) -> [UzayBar] {
        var out: [UzayBar] = []
        let n = a.weeks.count
        for i in 0..<n {
            let wk = a.weeks[i]
            var b = UzayBar()
            b.hi = i == n - 1
            if let v = wk.avg {
                b.value = v
                b.text = Self.hm(v)
            } else {
                b.text = "-"
            }
            if i == 0 || i == n - 1 {
                b.label = UzayFmt.short(wk.ws, today: today)
            }
            out.append(b)
        }
        return out
    }

    private func weekSpoken(_ a: AnalysisModel) -> String {
        var parts: [String] = []
        for wk in a.weeks {
            let value = wk.avg == nil ? "kayıt yok" : Self.avgText(wk.avg)
            parts.append("\(UzayFmt.weekRange(wk.ws)): \(value)")
        }
        return "Son 8 hafta, günlük ortalama. " + parts.joined(separator: ", ")
    }

    /// Haftanın günleri: son 8 haftanın ortalaması; en güçlü gün turuncu
    private func weekdayBars(_ a: AnalysisModel) -> [UzayBar] {
        let vals = a.weekdays.compactMap { $0 }
        let best: Double = vals.count > 1 ? (vals.max() ?? 0) : -1
        var out: [UzayBar] = []
        for i in 0..<7 {
            var b = UzayBar()
            b.label = DayFormat.weekdays[i]
            if let v = a.weekdays[i] {
                b.value = v
                b.text = Self.hm(v)
                b.hi = v == best
            } else {
                b.text = "-"
            }
            out.append(b)
        }
        return out
    }

    private func weekdaySpoken(_ a: AnalysisModel) -> String {
        var parts: [String] = []
        for i in 0..<7 {
            let v = a.weekdays[i]
            let value = v == nil ? "kayıt yok" : Self.avgText(v)
            parts.append("\(UzayFmt.weekdaysLong[i].lowercased(with: UzayFmt.tr)) \(value)")
        }
        return "Haftanın günleri, ortalama. " + parts.joined(separator: ", ")
    }

    private func strongWeakRow(_ a: AnalysisModel) -> some View {
        let vals = a.weekdays.compactMap { $0 }
        let hi = vals.max() ?? 0
        let lo = vals.min() ?? 0
        let strong = a.weekdays.firstIndex { $0 == hi } ?? 0
        let weak = a.weekdays.firstIndex { $0 == lo } ?? 0
        return HStack(spacing: 6) {
            if vals.count > 1 {
                Text(verbatim: "EN GÜÇLÜ: \(UzayFmt.weekdaysLong[strong])")
                    .foregroundColor(UzayPal.amber)
                Spacer(minLength: 6)
                Text(verbatim: "EN ZAYIF: \(UzayFmt.weekdaysLong[weak])")
                    .foregroundColor(UzayPal.dim)
            } else {
                Text("VERİ BİRİKİYOR")
                    .foregroundColor(UzayPal.dim)
                Spacer(minLength: 0)
            }
        }
        .font(UzayPal.vt(12))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, UzayM.text)
        .frame(height: 14)
        .accessibilityElement(children: .combine)
    }

    /// Hafta içi ve hafta sonu kutuları; günlük ortalaması büyük olanın çubuğu parlak
    private func weekPartBoxes(_ a: AnalysisModel) -> some View {
        let wd = a.weekdayPart.avg ?? 0
        let we = a.weekendPart.avg ?? 0
        let top = max(wd, we)
        return HStack(spacing: 6.67) {
            UzayWeekPartBox(name: "HAFTA İÇİ", part: a.weekdayPart, top: top, hi: wd >= we)
            UzayWeekPartBox(name: "HAFTA SONU", part: a.weekendPart, top: top, hi: we > wd)
        }
        .padding(.horizontal, UzayM.box)
        .frame(width: UzayM.w, height: 80)
    }

    /// Günün saatleri: son 4 hafta; en verimli 3 saat turuncu
    @ViewBuilder
    private func hoursBlock(_ a: AnalysisModel) -> some View {
        if let best = a.bestWindow {
            VStack(spacing: 0) {
                UzayBarChart(bars: hourBars(a), hiColor: UzayPal.amber, maxH: 50, frac: 0.7, seg: 2, gap: 1,
                             texts: false, labelHi: false)
                HStack(spacing: 6) {
                    Text(verbatim: "EN VERİMLİ: \(Self.dash(best))")
                        .foregroundColor(UzayPal.amber)
                    Spacer(minLength: 6)
                    if let weak = a.weakestHour {
                        Text(verbatim: "EN ZAYIF: \(Self.dash(weak))")
                            .foregroundColor(UzayPal.dim)
                    }
                }
                .font(UzayPal.vt(12))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, UzayM.text)
                .frame(height: 14)
                .accessibilityElement(children: .combine)
            }
        } else {
            Text("VERİ BİRİKİYOR")
                .font(UzayPal.vt(12))
                .foregroundColor(UzayPal.dim)
                .padding(.horizontal, UzayM.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 14)
        }
    }

    private func hourBars(_ a: AnalysisModel) -> [UzayBar] {
        let start = a.bestWindow.flatMap { Int($0.prefix(2)) } ?? -10
        var out: [UzayBar] = []
        for h in 0..<24 {
            var b = UzayBar()
            b.value = a.hours[h]
            b.hi = h >= start && h < start + 3
            if h == 0 || h == 6 || h == 12 || h == 18 || h == 23 {
                b.label = String(format: "%02d", h)
            }
            out.append(b)
        }
        return out
    }

    private func sessionCards(_ a: AnalysisModel) -> some View {
        let s = a.session
        return HStack(spacing: 4.67) {
            UzayValueBox(label: "ORT. OTURUM", value: s.map { Self.lengthText($0.average) } ?? "-",
                         line: UzayPal.line, pixelLabel: false, valueSize: 14)
            UzayValueBox(label: "EN UZUN", value: s.map { Self.lengthText(Double($0.longest)) } ?? "-",
                         line: UzayPal.line, pixelLabel: false, valueSize: 14)
            UzayValueBox(label: "GÜNLÜK", value: s.map { "\($0.perDay) OTURUM" } ?? "-",
                         line: UzayPal.line, pixelLabel: false, valueSize: 14)
        }
        .padding(.horizontal, UzayM.box)
        .frame(height: 42.67)
    }

    // MARK: Yazılar

    /// "4 SA 43 DK" (en yakın dakika), ortalama yoksa "-"
    static func avgText(_ seconds: Double?) -> String {
        guard let s = seconds else { return "-" }
        return UzayFmt.dur(Int((s / 60).rounded()) * 60)
    }

    /// "4:43" (en yakın dakika)
    static func hm(_ seconds: Double) -> String {
        TimeText.hmShort(Int((seconds / 60).rounded()) * 60)
    }

    /// Oturum süresi: "52 DK", bir saatten uzunsa "1 SA 12 DK"
    static func lengthText(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        if m < 60 {
            return "\(m) DK"
        }
        return UzayFmt.dur(m * 60)
    }

    /// "09-12" -> "09–12"
    static func dash(_ s: String) -> String {
        s.replacingOccurrences(of: "-", with: "–")
    }

    /// "HAFTA SONU GÜNDE 2 SA 24 DK DAHA AZ"
    static func partLine(_ a: AnalysisModel) -> String {
        guard let diff = a.weekendDiff else { return "VERİ BİRİKİYOR" }
        let minutes = Int((abs(diff) / 60).rounded())
        if minutes == 0 {
            return "HAFTA İÇİ VE HAFTA SONU AYNI"
        }
        return "HAFTA SONU GÜNDE \(lengthText(Double(minutes * 60))) DAHA \(diff < 0 ? "AZ" : "FAZLA")"
    }

    /// 8 haftadaki değişim yazısı, rengi ve oku
    static func trend(_ a: AnalysisModel) -> (text: String, color: Color, up: Bool?) {
        guard let t = a.trend else {
            return ("VERİ BİRİKİYOR", UzayPal.dim, nil)
        }
        let minutes = Int((abs(t.diff) / 60).rounded())
        if minutes == 0 {
            return ("\(t.weeks) HAFTADA GÜNLÜK ORTALAMAN DEĞİŞMEDİ", UzayPal.dim, nil)
        }
        let up = t.diff > 0
        let change = up ? "ARTTI" : "AZALDI"
        return ("\(t.weeks) HAFTADA GÜNLÜK ORTALAMAN \(UzayFmt.dur(minutes * 60)) \(change)",
                up ? UzayPal.bright : UzayPal.amber, up)
    }
}

// MARK: Haftalık rapor

/// UZAY: Haftalık rapor. Haftanın toplamı, geçen haftaya göre fark, ortalama ve en iyi gün, günler,
/// hafta boyunca geminin gittiği yol ve FOTOĞRAFLARA KAYDET.
struct UzayWeeklyView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let weekStart: String
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 5 : 60)) { context in
            let snap = engine.snapshot(at: context.date)
            ZStack(alignment: .topLeading) {
                UzayScrollArea(top: UzayM.subTop) {
                    content(WeekModel(snap, weekStart: weekStart), snapshot: snap, now: context.date)
                }
                UzayPageHeader(back: "TELEMETRİ", title: "HAFTALIK RAPOR", onBack: onBack)
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        }
    }

    private func content(_ w: WeekModel, snapshot s: StatsSnapshot, now: Date) -> some View {
        let journey = Self.journey(engine.data, weekStart: w.ws, now: now)
        let diff = Self.diffInfo(w.diff)
        return VStack(spacing: 0) {
            UzaySection(title: "HAFTANIN TOPLAMI", right: UzayFmt.weekRange(w.ws))
            UzaySegmentTime(text: TimeText.hm(w.total), color: w.total > 0 ? Color(rgb: 0x8cff8c) : UzayPal.dim)
                .frame(width: UzayM.w * 0.56, height: 46)
                .frame(width: UzayM.w - UzayM.box * 2, height: 63.33)
                .overlay(Rectangle().strokeBorder(UzayPal.text, lineWidth: 0.67))
                .padding(.top, 7.67)
                .accessibilityLabel("Haftanın toplamı \(UzayFmt.dur(w.total))")
            UzayTrendRow(text: diff.text, color: diff.color, up: diff.up, size: 12)
                .padding(.top, 4.33)
                .opacity(w.diff == nil ? 0 : 1)
                .accessibilityHidden(w.diff == nil)
            HStack(spacing: 6.67) {
                UzayValueBox(label: "ORTALAMA", value: UzayAnalysisView.avgText(w.average))
                UzayValueBox(label: "EN İYİ GÜN", value: bestText(w), color: UzayPal.amber)
            }
            .padding(.horizontal, UzayM.box)
            .frame(height: 39.33)
            .padding(.top, 9.67)
            UzaySection(title: "GÜNLER")
                .padding(.top, 10.33)
            UzayBarChart(bars: dayBars(w, snapshot: s), hiColor: UzayPal.amber, maxH: 56.67, spoken: daySpoken(w))
                .padding(.top, 7.67)
            if let j = journey {
                UzaySection(title: "YOLCULUK", right: "BU HAFTA \(Self.gainText(j.end - j.start))")
                    .padding(.top, 6.33)
                UzayWeekRoute(startSec: j.start, endSec: j.end)
                journeyMessage(start: j.start, end: j.end)
                    .padding(.top, 1.33)
            }
            if w.total > 0 {
                UzaySaveToPhotos(onDialog: onDialog) {
                    UzayShare.weekPNG(weekStart: w.ws, total: w.total, days: w.values)
                }
                .padding(.horizontal, UzayM.box)
                    .padding(.top, journey == nil ? 14 : 10.33)
            }
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// "CUMA · 7:13"
    private func bestText(_ w: WeekModel) -> String {
        guard let i = w.bestIndex, let v = w.values[i] else { return "-" }
        return "\(UzayFmt.weekdaysLong[i]) · \(TimeText.hmShort(v))"
    }

    /// Günler: en iyi gün turuncu; çalışılmayan gün "—", izin günü "İZİN", gelecek günler boş
    private func dayBars(_ w: WeekModel, snapshot s: StatsSnapshot) -> [UzayBar] {
        var out: [UzayBar] = []
        for i in 0..<7 {
            var b = UzayBar()
            b.label = DayFormat.weekdays[i]
            if let v = w.values[i] {
                b.value = Double(v)
                b.hi = i == w.bestIndex
                if v > 0 {
                    b.text = TimeText.hmShort(v)
                } else {
                    b.text = s.isIzin(w.keys[i]) ? "İZİN" : "—"
                }
            }
            out.append(b)
        }
        return out
    }

    private func daySpoken(_ w: WeekModel) -> String {
        var parts: [String] = []
        for i in 0..<7 {
            guard let v = w.values[i] else { continue }
            parts.append("\(UzayFmt.weekdaysLong[i].lowercased(with: UzayFmt.tr)) \(UzayFmt.dur(v))")
        }
        return "Günler. " + parts.joined(separator: ", ")
    }

    private func journeyMessage(start: Int, end: Int) -> some View {
        let m = Self.message(start: start, end: end)
        return Text(verbatim: m.text)
            .font(UzayPal.vt(12))
            .foregroundColor(m.color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, UzayM.text)
            .frame(maxWidth: .infinity)
            .frame(height: 14)
            .accessibilityLabel("Yolculuk: bu hafta \(Self.gainText(end - start).lowercased(with: UzayFmt.tr)). "
                + m.text.lowercased(with: UzayFmt.tr))
    }

    // MARK: Hesaplar

    /// Haftanın başında ve sonunda yolculuğa sayılan süre; UZAY bu haftadan sonra alındıysa nil
    static func journey(_ data: StudyData, weekStart ws: String, now: Date) -> (start: Int, end: Int)? {
        guard let p = UzayJourney.start(data) else { return nil }
        let we = DayKey.add(ws, 6)
        if DayKey.key(ms: p) > we {
            return nil
        }
        let a = UzayJourney.seconds(data, now: now.ms, through: DayKey.add(ws, -1))
        let b = UzayJourney.seconds(data, now: now.ms, through: we)
        return (start: a, end: max(a, b))
    }

    /// "33 SA", bir saatten azsa "45 DK", hiç yol alınmadıysa "0 SA"
    static func gainText(_ seconds: Int) -> String {
        seconds < 60 ? "0 SA" : UzayJourney.shortDuration(seconds)
    }

    /// Yolculuğun altındaki yazı ve rengi
    static func message(start: Int, end: Int) -> (text: String, color: Color) {
        let k0 = UzayJourney.position(start).index
        let k1 = UzayJourney.position(end).index
        if k1 > k0 {
            let dative = UzayJourney.stops[k1].dative
            if k1 - k0 == 1 {
                return ("BU HAFTA \(dative) VARDIN", UzayPal.amber)
            }
            return ("BU HAFTA \(k1 - k0) DURAK GEÇTİN, \(dative) VARDIN", UzayPal.amber)
        }
        if end - start < 60 {
            return ("BU HAFTA GEMİ YERİNDE KALDI", UzayPal.dim)
        }
        if k1 < UzayJourney.last {
            return ("SIRADAKİ DURAK: \(UzayJourney.stops[k1 + 1].short)", UzayPal.text)
        }
        return ("ANDROMEDA'DASIN", UzayPal.text)
    }

    /// Geçen haftaya göre fark: yazı, renk ve ok
    static func diffInfo(_ diff: Int?) -> (text: String, color: Color, up: Bool?) {
        guard let d = diff else {
            return ("", UzayPal.dim, nil)
        }
        if abs(d) < 60 {
            return ("GEÇEN HAFTAYLA AYNI", UzayPal.dim, nil)
        }
        let sign = d > 0 ? "+" : "-"
        return ("GEÇEN HAFTAYA GÖRE \(sign)\(UzayFmt.dur(abs(d)))", d > 0 ? UzayPal.bright : UzayPal.amber, d > 0)
    }
}

// MARK: Haftanın yolculuğu

/// Haftalık rapordaki yolculuk: üç durak, haftanın başında geminin olduğu yer (turuncu halka),
/// hafta boyunca gidilen yol (turuncu), kalan yol (noktalı) ve gemi.
struct UzayWeekRoute: View {
    let startSec: Int
    let endSec: Int

    static let height: CGFloat = 78

    var body: some View {
        let w = UzayM.w
        let k0 = UzayJourney.position(startSec).index
        let k1 = UzayJourney.position(endSec).index
        let first = min(max(k1 - 1, 0), UzayJourney.last - 2)
        let xs: [CGFloat] = [40, w / 2, w - 40]
        let yr: CGFloat = 57.67
        let edgeL: CGFloat = 13.33
        let nose = Self.nose(endSec, first: first, xs: xs)
        let ring = max(edgeL, Self.nose(startSec, first: first, xs: xs) - 22.67)
        ZStack(alignment: .topLeading) {
            lines(ring: ring, tail: nose - 20, nose: nose, yr: yr, edgeL: edgeL)
            ForEach(0..<3, id: \.self) { j in
                stop(first + j, k0: k0, k1: k1, x: xs[j], yr: yr)
            }
            if ring > edgeL + 0.5 {
                Circle()
                    .strokeBorder(UzayPal.amber, lineWidth: 1)
                    .frame(width: 5.33, height: 5.33)
                    .position(x: ring, y: yr)
            }
            PixelArt(sprite: .uzayShipRight, unit: 1)
                .frame(width: 20, height: 7)
                .position(x: nose - 10, y: yr)
        }
        .frame(width: w, height: Self.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    /// Geminin burnu: durağı geçince kuyruğu durağın hemen sağında başlar, sıradaki durağın hemen solunda biter
    /// (Onur Panosu'ndaki şeritle aynı). Pencerenin solundaki durak, aynı aralıkla ekranın dışında sayılır.
    static func nose(_ seconds: Int, first: Int, xs: [CGFloat]) -> CGFloat {
        let h = Double(seconds) / 3600
        let stops = UzayJourney.stops
        var points: [(x: CGFloat, h: Double)] = []
        if first > 0 {
            points.append((x: xs[0] - (xs[1] - xs[0]), h: Double(stops[first - 1].hours)))
        }
        for j in 0..<3 {
            points.append((x: xs[j], h: Double(stops[first + j].hours)))
        }
        if h <= points[0].h {
            return points[0].x + 25.67
        }
        for j in 0..<(points.count - 1) {
            let a = points[j]
            let b = points[j + 1]
            if h < b.h {
                let f = CGFloat((h - a.h) / max(b.h - a.h, 0.001))
                let start = a.x + 25.67
                return start + f * max(0, b.x - 5.33 - start)
            }
        }
        return points[points.count - 1].x + 25.67
    }

    private func lines(ring: CGFloat, tail: CGFloat, nose: CGFloat, yr: CGFloat, edgeL: CGFloat) -> some View {
        let w = UzayM.w
        let edgeR = w - edgeL
        let faint = UzayPal.faint
        let amber = UzayPal.amber
        let dim = UzayPal.dim
        return Canvas { ctx, _ in
            // haftadan önceki yol soluk, hafta boyunca gidilen yol turuncu, kalan yol noktalı
            if ring > edgeL {
                ctx.fill(Path(CGRect(x: edgeL, y: yr - 0.5, width: ring - edgeL, height: 1)), with: .color(faint))
            }
            if tail > ring {
                ctx.fill(Path(CGRect(x: ring, y: yr - 0.83, width: tail - ring, height: 1.67)), with: .color(amber))
            }
            var x = nose + 3.33
            while x + 2 <= edgeR {
                ctx.fill(Path(CGRect(x: x, y: yr - 0.5, width: 2, height: 1)), with: .color(dim))
                x += 4
            }
        }
        .frame(width: w, height: Self.height)
    }

    @ViewBuilder
    private func stop(_ i: Int, k0: Int, k1: Int, x: CGFloat, yr: CGFloat) -> some View {
        let st = UzayJourney.stops[i]
        let seen = i <= k1
        let reached = i > k0 && i <= k1
        let size = UzayIcons.route[st.icon] ?? (15, 15)
        Image("UzayRota-\(st.icon)-\(seen ? "a" : "d")")
            .resizable()
            .interpolation(.none)
            .frame(width: CGFloat(size.w) * 5 / 3, height: CGFloat(size.h) * 5 / 3)
            .position(x: x, y: 26.33)
        ZStack {
            if seen {
                Rectangle().fill(UzayPal.text)
            } else {
                Rectangle().fill(UzayPal.dark)
                Rectangle().strokeBorder(UzayPal.dim, lineWidth: 0.67)
            }
        }
        .frame(width: 4.67, height: 4.67)
        .position(x: x, y: yr)
        Text(verbatim: st.short)
            .font(UzayPal.vt(10.67))
            .foregroundColor(reached ? UzayPal.bright : (seen ? UzayPal.text : UzayPal.dim))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: 70)
            .position(x: x, y: yr + 12.67)
    }
}
