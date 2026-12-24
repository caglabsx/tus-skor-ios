import SwiftUI

// MARK: ANALİZ

struct OSAnalysisView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onWeek: (String) -> Void
    var onMonth: (String) -> Void = { _ in }
    @State var editing = false

    var body: some View {
        NavLayer(open: editing, inset: 0, edgeOut: 12, backdrop: AnyView(OSPal.face), style: .window,
                 onBack: { editing = false }) {
            TimelineView(.periodic(from: .now, by: engine.phase == .running ? 5 : 60)) { context in
                let snap = engine.snapshot(at: context.date)
                let a = AnalysisModel(snap)
                ScrollView {
                    VStack(spacing: 10) {
                        HStack {
                            Spacer()
                            Button {
                                editing = true
                            } label: {
                                Text("Kartları düzenle…")
                                    .font(OSPal.text(22))
                                    .padding(.horizontal, 10)
                            }
                            .buttonStyle(OSButtonStyle())
                            .frame(height: 34)
                            .fixedSize()
                        }
                        .padding(.top, 8)
                        ForEach(AnalysisLayout.visible) { card in
                            cardView(card, a, snap)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
            }
        } top: {
            if editing {
                OSAnalysisEditView(onBack: { editing = false })
            }
        }
    }

    @ViewBuilder
    private func cardView(_ card: AnalysisCard, _ a: AnalysisModel, _ snap: StatsSnapshot) -> some View {
        switch card {
        case .week: weekButton(a)
        case .goal: OSGoalCard(snap: snap)
        case .weeks: weeksBox(a)
        case .weekdays: weekdaysBox(a)
        case .weekPart: weekPartBox(a)
        case .hours: hoursBox(a)
        case .session: sessionBox(a)
        case .heat: OSHeatMapBox(snap: snap)
        case .months: OSMonthListBox(snap: snap, onMonth: onMonth)
        case .streaks: OSStreakCard(snap: snap)
        case .breaks: OSBreakCard(snap: snap)
        case .monthCompare: OSMonthCompareCard(snap: snap)
        case .exam: OSExamCard(snap: snap)
        case .nextBadge: OSNextBadgeCard(snap: snap)
        }
    }

    /// Geçen hafta: dokununca haftalık özet
    private func weekButton(_ a: AnalysisModel) -> some View {
        VStack(spacing: 10) {
            Button {
                onWeek(a.weekStart)
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(OSFmt.sentence(a.weekLabel)) · \(OSFmt.weekRange(a.weekStart))")
                            .font(OSPal.text(20))
                            .foregroundColor(OSPal.label)
                        HStack(alignment: .lastTextBaseline, spacing: 12) {
                            Text(verbatim: OSDuration.text(a.weekTotal))
                                .font(OSPal.text(30))
                                .foregroundColor(OSPal.ink)
                            Text(verbatim: "ort. \(a.weekAvg.map { OSDuration.text(Int($0)) } ?? "-")")
                                .font(OSPal.text(22))
                                .foregroundColor(OSPal.label)
                        }
                    }
                    Spacer(minLength: 4)
                    Text("Özet")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.ink)
                    PixelArt(sprite: .osPlay, unit: 2)
                }
                .padding(.horizontal, 12)
                .frame(height: 64)
            }
            .buttonStyle(OSDoorStyle())
            .accessibilityLabel("\(OSFmt.sentence(a.weekLabel)): \(OSDuration.spoken(a.weekTotal)). Haftalık özeti aç")
        }
    }

    /// Hafta içi / hafta sonu: son 4 haftanın günlük ortalamaları ve toplamları
    private func weekPartBox(_ a: AnalysisModel) -> some View {
        let wd = a.weekdayPart.avg ?? 0
        let we = a.weekendPart.avg ?? 0
        let top = max(wd, we)
        let both = a.weekendDiff != nil
        return OSGroupBox(title: "Hafta içi / hafta sonu · son 4 hafta") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    partColumn("Hafta içi", part: a.weekdayPart, top: top, hi: both && wd > we)
                    partColumn("Hafta sonu", part: a.weekendPart, top: top, hi: both && we > wd)
                }
                Text(verbatim: Self.partLine(a))
                    .font(OSPal.text(20))
                    .foregroundColor(both ? OSPal.ink : OSPal.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    private func partColumn(_ name: String, part: AnalysisModel.WeekPart, top: Double, hi: Bool) -> some View {
        let avg = part.avg
        let said = avg.map { "günlük ortalama \(OSDuration.spoken(Int($0))), toplam \(OSDuration.spoken(part.total))" }
        return VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: name)
                .font(OSPal.text(22))
                .foregroundColor(OSPal.ink)
            Text("Günlük ortalama")
                .font(OSPal.text(18))
                .foregroundColor(OSPal.label)
            Text(verbatim: avg.map { OSDuration.text(Int($0)) } ?? "-")
                .font(OSPal.text(26))
                .foregroundColor(hi ? OSPal.navy : OSPal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            OSProgressBar(fraction: top > 0 ? (avg ?? 0) / top : 0)
                .padding(.vertical, 2)
            Text(verbatim: "Toplam " + (part.days > 0 ? OSDuration.text(part.total) : "-"))
                .font(OSPal.text(19))
                .foregroundColor(OSPal.label)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(said ?? "kayıt yok")")
    }

    /// "Hafta sonu günde 2 sa 24 dk daha az"
    static func partLine(_ a: AnalysisModel) -> String {
        guard let diff = a.weekendDiff else { return "Veri birikiyor" }
        let minutes = Int((abs(diff) / 60).rounded())
        if minutes == 0 {
            return "Hafta içi ve hafta sonu aynı"
        }
        return "Hafta sonu günde \(OSDuration.text(minutes * 60)) daha \(diff < 0 ? "az" : "fazla")"
    }

    private func weeksBox(_ a: AnalysisModel) -> some View {
        let today = DayKey.key(Date())
        let bars = a.weeks.enumerated().map { i, w in
            OSBarChart.Bar(value: w.avg, text: DayFormat.avg(w.avg), highlight: i == a.weeks.count - 1)
        }
        return OSGroupBox(title: "Son 8 hafta · günlük ortalama") {
            VStack(alignment: .leading, spacing: 6) {
                OSBarChart(bars: bars, maxHeight: 62)
                HStack {
                    Text(verbatim: OSFmt.short(a.weeks.first?.ws ?? today, today: today))
                    Spacer()
                    Text(verbatim: OSFmt.short(a.weeks.last?.ws ?? today, today: today))
                }
                .font(OSPal.text(18))
                .foregroundColor(OSPal.label)
                if let t = a.trend {
                    let up = t.diff >= 0
                    HStack(spacing: 6) {
                        PixelArt(sprite: up ? .osTrendUp : .osTrendDown, unit: 2, tint: up ? OSPal.green : OSPal.red)
                        Text(verbatim: "\(t.weeks) haftada günlük ortalaman \(OSDuration.text(Int(abs(t.diff)))) \(up ? "arttı" : "azaldı")")
                            .font(OSPal.text(19))
                            .foregroundColor(up ? OSPal.green : OSPal.red)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                } else {
                    Text("Veri birikiyor")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                }
            }
        }
    }

    private func weekdaysBox(_ a: AnalysisModel) -> some View {
        let vals = a.weekdays.compactMap { $0 }
        let hi = vals.max() ?? 0
        let lo = vals.min() ?? 0
        let showBest = vals.count > 1
        let bars = a.weekdays.enumerated().map { i, v in
            OSBarChart.Bar(value: v, text: DayFormat.avg(v), label: OSFmt.weekdays[i], highlight: showBest && v == hi)
        }
        let strong = a.weekdays.firstIndex { $0 == hi } ?? 0
        let weak = a.weekdays.firstIndex { $0 == lo } ?? 0
        return OSGroupBox(title: "Haftanın günleri · ortalama") {
            VStack(alignment: .leading, spacing: 8) {
                OSBarChart(bars: bars, maxHeight: 58, barWidth: 24)
                if showBest {
                    HStack {
                        Text(verbatim: "En güçlü: \(OSFmt.weekdaysLong[strong])")
                            .foregroundColor(OSPal.ink)
                        Spacer(minLength: 6)
                        Text(verbatim: "En zayıf: \(OSFmt.weekdaysLong[weak])")
                            .foregroundColor(OSPal.label)
                    }
                    .font(OSPal.text(20))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
            }
        }
    }

    private func hoursBox(_ a: AnalysisModel) -> some View {
        let top = max(1, a.hours.max() ?? 1)
        let best = a.bestWindow
        let bestStart = Int(best?.prefix(2) ?? "") ?? -10
        return OSGroupBox(title: "Günün saatleri · son 4 hafta") {
            if best == nil {
                Text("Veri birikiyor")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
            } else {
                VStack(spacing: 6) {
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(0..<24, id: \.self) { i in
                            let v = a.hours[i]
                            Rectangle()
                                .fill(i >= bestStart && i < bestStart + 3 ? OSPal.mustard : Color(rgb: 0x5b83bf))
                                .frame(height: CGFloat(v > 0 ? max(2, (v / top * 46).rounded()) : 0))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 48, alignment: .bottom)
                    .accessibilityHidden(true)
                    Rectangle().fill(OSPal.darkIn).frame(height: 1)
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
                    .font(OSPal.text(18))
                    .foregroundColor(OSPal.label)
                    .accessibilityHidden(true)
                    HStack {
                        Text(verbatim: "En verimli: \(windowText(best ?? ""))")
                            .foregroundColor(OSPal.ink)
                        Spacer(minLength: 6)
                        if let weak = a.weakestHour {
                            Text(verbatim: "En zayıf: \(windowText(weak))")
                                .foregroundColor(OSPal.label)
                        }
                    }
                    .font(OSPal.text(20))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
            }
        }
    }

    /// "09-12" -> "09–12"
    private func windowText(_ s: String) -> String {
        s.replacingOccurrences(of: "-", with: "–")
    }

    private func sessionBox(_ a: AnalysisModel) -> some View {
        OSGroupBox(title: "Oturum karnesi") {
            HStack(alignment: .top, spacing: 8) {
                stat("Ort. oturum", a.session.map { OSFmt.sentence(DayFormat.sessionLength($0.average)) } ?? "-")
                stat("En uzun", a.session.map { OSDuration.text($0.longest) } ?? "-")
                stat("Günlük", a.session.map { "\($0.perDay) oturum" } ?? "-")
            }
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: label)
                .font(OSPal.text(19))
                .foregroundColor(OSPal.label)
                .lineLimit(1)
            Text(verbatim: value)
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: HAFTA ÖZETİ

struct OSWeekView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let weekStart: String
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
        let bars = (0..<7).map { i -> OSBarChart.Bar in
            let name = OSFmt.weekdays[i]
            guard let v = w.values[i] else {
                return OSBarChart.Bar(value: nil, text: "", label: name)
            }
            if s.isIzin(w.keys[i]) && v <= 0 {
                return OSBarChart.Bar(value: nil, text: "", label: name, cup: true)
            }
            return OSBarChart.Bar(value: Double(v), text: TimeText.hmShort(v), label: name, highlight: i == w.bestIndex)
        }
        let best = w.bestIndex.flatMap { i in w.values[i].map { (i, $0) } }
        return VStack(alignment: .leading, spacing: 0) {
            OSSectionLabel(title: "Haftanın toplamı")
                .padding(.top, 8)
            VStack(spacing: 8) {
                PixelArt(sprite: OSDigits.sprite(TimeText.hm(w.total)), unit: 8)
                diffLine(w.diff)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .osField()
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            HStack(spacing: 10) {
                OSGroupBox(title: "Ortalama") {
                    Text(verbatim: w.average.map { OSDuration.text(Int($0)) } ?? "-")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.ink)
                        .frame(maxWidth: .infinity)
                }
                OSGroupBox(title: "En iyi gün") {
                    Text(verbatim: best.map { "\(OSFmt.weekdays[$0.0]) · \(OSDuration.text($0.1))" } ?? "-")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 14)
            OSGroupBox(title: "Günler") {
                OSBarChart(bars: bars, maxHeight: 130, barWidth: 26)
            }
            .padding(.top, 12)
            if w.total > 0 {
                OSSaveToPhotosButton(onDialog: onDialog) {
                    OSShare.weekPNG(weekStart: w.ws, total: w.total, average: w.average, bars: bars)
                }
                .padding(.top, 14)
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private func diffLine(_ diff: Int?) -> some View {
        if let d = diff {
            if d == 0 {
                Text("Geçen haftayla aynı")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.label)
            } else {
                HStack(spacing: 6) {
                    PixelArt(sprite: d > 0 ? .osTrendUp : .osTrendDown, unit: 2, tint: d > 0 ? OSPal.green : OSPal.red)
                    Text(verbatim: "Geçen haftaya göre \(d > 0 ? "+" : "-")\(OSDuration.text(abs(d)))")
                        .font(OSPal.text(22))
                        .foregroundColor(d > 0 ? OSPal.green : OSPal.red)
                }
            }
        }
    }
}
