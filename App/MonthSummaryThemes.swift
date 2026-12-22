import SwiftUI

// AYLIK ÖZET ve YILLIK HARİTA: CHRONIE OS ve UZAY görünümleri

// MARK: CHRONIE OS

/// ANALİZ: yıllık harita
struct OSHeatMapBox: View {
    let snap: StatsSnapshot
    @State var year: Int? = nil

    var body: some View {
        let range = HeatYearRange(snap)
        let y = range.clamp(year)
        let heat = HeatYear(year: y, snap: snap)
        OSGroupBox(title: "Yıllık harita") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(verbatim: "\(heat.studyDays) gün · \(OSDuration.text(heat.total))")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Button {
                        year = range.clamp(y - 1)
                    } label: {
                        Text("◀")
                            .font(OSPal.text(20))
                            .frame(width: 34)
                    }
                    .buttonStyle(OSButtonStyle())
                    .frame(height: 30)
                    .disabled(y <= range.first)
                    .opacity(y <= range.first ? 0.4 : 1)
                    .accessibilityLabel("Önceki yıl")
                    Text(verbatim: "\(y)")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.ink)
                    Button {
                        year = range.clamp(y + 1)
                    } label: {
                        Text("▶")
                            .font(OSPal.text(20))
                            .frame(width: 34)
                    }
                    .buttonStyle(OSButtonStyle())
                    .frame(height: 30)
                    .disabled(y >= range.last)
                    .opacity(y >= range.last ? 0.4 : 1)
                    .accessibilityLabel("Sonraki yıl")
                }
                HeatGrid(heat: heat, snap: snap, ramp: HeatRamp.os, izin: OSPal.mustard,
                         future: OSPal.paper, mark: OSPal.red)
                    .padding(6)
                    .osField()
                HStack(spacing: 4) {
                    Spacer()
                    Text("Az")
                    ForEach(1..<6, id: \.self) { i in
                        Rectangle()
                            .fill(HeatRamp.os[i])
                            .frame(width: 10, height: 10)
                            .overlay(Rectangle().strokeBorder(OSPal.darkIn, lineWidth: 1))
                    }
                    Text("Çok")
                    Rectangle()
                        .fill(OSPal.mustard)
                        .frame(width: 10, height: 10)
                        .padding(.leading, 6)
                    Text("İzin")
                }
                .font(OSPal.text(18))
                .foregroundColor(OSPal.label)
                .accessibilityHidden(true)
            }
        }
    }
}

/// ANALİZ: aylar listesi
struct OSMonthListBox: View {
    let snap: StatsSnapshot
    let onMonth: (String) -> Void

    var body: some View {
        let months = Array(MonthSummary.months(snap).prefix(12))
        OSGroupBox(title: "Aylık özet") {
            VStack(spacing: 0) {
                ForEach(Array(months.enumerated()), id: \.element) { i, m in
                    let total = MonthSummary.keys(m, upTo: snap.today).reduce(0) { $0 + snap.total($1) }
                    Button {
                        onMonth(m)
                    } label: {
                        HStack(spacing: 8) {
                            Text(verbatim: OSFmt.sentence(MonthSummary.title(m))
                                 + (m == String(snap.today.prefix(7)) ? " · bu ay" : ""))
                                .foregroundColor(OSPal.ink)
                            Spacer()
                            Text(verbatim: OSDuration.text(total))
                                .foregroundColor(OSPal.label)
                            PixelArt(sprite: .osPlay, unit: 2)
                        }
                        .font(OSPal.text(22))
                        .padding(.horizontal, 8)
                        .frame(height: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(MonthSummary.title(m)), \(OSDuration.spoken(total)). Özeti aç")
                    if i < months.count - 1 {
                        Rectangle()
                            .fill(OSPal.rowLine)
                            .frame(height: 1)
                    }
                }
            }
            .osField()
        }
    }
}

/// Bir ayın özeti (pencerede). `onClose` varsa ayın ilk açılışındaki pencere (Tamam düğmesiyle).
struct OSMonthSummaryView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let month: String
    var onClose: (() -> Void)? = nil

    var body: some View {
        let snap = engine.snapshot(at: Date())
        let m = MonthSummary(month: month, snap: snap, book: BadgeBook(snap))
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: OSFmt.sentence(MonthSummary.title(month)) + " · aylık özet")
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                VStack(spacing: 8) {
                    Text("Ayın toplamı")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                    PixelArt(sprite: OSDigits.sprite(TimeText.hm(m.total)), unit: 6)
                    if let prev = m.previous {
                        let d = m.total - prev
                        HStack(spacing: 6) {
                            PixelArt(sprite: d >= 0 ? .osTrendUp : .osTrendDown, unit: 2, tint: d >= 0 ? OSPal.green : OSPal.red)
                            Text(verbatim: "Önceki aya göre \(d >= 0 ? "+" : "-")\(OSDuration.text(abs(d)))")
                                .font(OSPal.text(22))
                                .foregroundColor(d >= 0 ? OSPal.green : OSPal.red)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .osField()
                .accessibilityElement(children: .combine)
                HStack(spacing: 10) {
                    box("Çalışılan gün", "\(m.studyDays)")
                    box("Günlük ort.", m.avg.map { OSDuration.text($0) } ?? "-")
                }
                HStack(spacing: 10) {
                    box("En iyi gün", m.bestDay.map { "\(OSFmt.short($0.key, today: "")) · \(TimeText.hmShort($0.seconds))" } ?? "-")
                    box("En iyi hafta", m.bestWeek.map { TimeText.hmShort($0.seconds) } ?? "-")
                }
                HStack(spacing: 10) {
                    box("En uzun seri", "\(m.streak) gün")
                    box("İzin günü", "\(m.izinDays)")
                }
                if m.wins > 0 {
                    HStack(spacing: 8) {
                        PixelArt(sprite: .osCrown, unit: 2)
                        Text(verbatim: "Grupta \(m.wins) hafta birinci oldun")
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.green)
                    }
                    .frame(maxWidth: .infinity)
                }
                OSGroupBox(title: "Bu ay kazandığın rozetler · \(m.badges.count)") {
                    if m.badges.isEmpty {
                        Text("Bu ay rozet yok")
                            .font(OSPal.text(20))
                            .foregroundColor(OSPal.label)
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 10) {
                            ForEach(m.badges, id: \.def.id) { b in
                                OSCoinView(glyph: b.def.glyph, palette: b.palette, unit: 1.5)
                                    .accessibilityLabel(b.def.name)
                            }
                        }
                    }
                }
                if let onClose {
                    Button(action: onClose) {
                        Text("Tamam")
                            .font(OSPal.text(24))
                    }
                    .buttonStyle(OSButtonStyle(isDefault: true))
                    .frame(height: 44)
                    .padding(.top, 4)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func box(_ title: String, _ value: String) -> some View {
        OSGroupBox(title: title) {
            Text(verbatim: value)
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
        }
    }
}

/// Ayın ilk açılışında: masaüstünde ortada "Aylık özet" penceresi
struct OSMonthResultOverlay: View {
    let month: String
    let onClose: () -> Void

    var body: some View {
        ZStack {
            OSWallpaper()
            OSWindow(title: "AYLIK ÖZET", icon: .osChart, onClose: onClose) {
                OSMonthSummaryView(month: month, onClose: onClose)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
    }
}

// MARK: UZAY

/// TELEMETRİ: yıllık harita
struct UzayHeatBlock: View {
    let snap: StatsSnapshot
    @State var year: Int? = nil

    var body: some View {
        let range = HeatYearRange(snap)
        let y = range.clamp(year)
        let heat = HeatYear(year: y, snap: snap)
        VStack(spacing: 0) {
            UzaySection(title: "YILLIK HARİTA", right: "\(heat.studyDays) GÜN · \(TimeText.hmShort(heat.total))")
            HStack(spacing: 0) {
                arrow(left: true, enabled: y > range.first) {
                    year = range.clamp(y - 1)
                }
                .accessibilityLabel("Önceki yıl")
                Text(verbatim: "\(y)")
                    .font(UzayPal.vt(16))
                    .foregroundColor(UzayPal.bright)
                    .uzayGlow(radius: 2)
                    .frame(maxWidth: .infinity)
                arrow(left: false, enabled: y < range.last) {
                    year = range.clamp(y + 1)
                }
                .accessibilityLabel("Sonraki yıl")
            }
            .frame(height: 26)
            .padding(.horizontal, UzayM.box)
            .padding(.top, 4)
            HeatGrid(heat: heat, snap: snap, ramp: HeatRamp.uzay, izin: UzayPal.amber.opacity(0.7),
                     future: Color(rgb: 0x071a0d), mark: UzayPal.amber)
                .padding(4)
                .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                .padding(.horizontal, UzayM.box)
                .padding(.top, 4)
            HStack(spacing: 3) {
                Spacer()
                Text("AZ")
                ForEach(1..<6, id: \.self) { i in
                    Rectangle()
                        .fill(HeatRamp.uzay[i])
                        .frame(width: 7, height: 7)
                }
                Text("ÇOK")
                Rectangle()
                    .fill(UzayPal.amber.opacity(0.7))
                    .frame(width: 7, height: 7)
                    .padding(.leading, 5)
                Text("İZİN")
            }
            .font(UzayPal.vt(11))
            .foregroundColor(UzayPal.dim)
            .padding(.horizontal, UzayM.text)
            .frame(height: 16)
            .padding(.top, 3)
            .accessibilityHidden(true)
        }
        .frame(width: UzayM.w)
    }

    private func arrow(left: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            UzayTriangle(left: left)
                .fill(enabled ? UzayPal.text : UzayPal.line)
                .frame(width: 7, height: 10)
                .frame(width: 34, height: 26)
                .overlay(Rectangle().strokeBorder(enabled ? UzayPal.dim : UzayPal.line, lineWidth: 0.67))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// TELEMETRİ: aylar listesi
struct UzayMonthList: View {
    let snap: StatsSnapshot
    let onMonth: (String) -> Void

    var body: some View {
        let months = Array(MonthSummary.months(snap).prefix(12))
        VStack(spacing: 5.33) {
            UzaySection(title: "AYLIK RAPORLAR")
            ForEach(months, id: \.self) { m in
                let total = MonthSummary.keys(m, upTo: snap.today).reduce(0) { $0 + snap.total($1) }
                Button {
                    Feedback.shared.tap()
                    onMonth(m)
                } label: {
                    HStack(spacing: 6.67) {
                        Text(verbatim: MonthSummary.title(m) + (m == String(snap.today.prefix(7)) ? " · BU AY" : ""))
                            .font(UzayPal.vt(13.33))
                            .foregroundColor(UzayPal.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Spacer(minLength: 4)
                        Text(verbatim: TimeText.hmShort(total))
                            .font(UzayPal.vt(15))
                            .foregroundColor(UzayPal.bright)
                            .uzayGlow(radius: 1.5)
                        UzayTriangle(left: false)
                            .fill(UzayPal.text)
                            .frame(width: 6, height: 8)
                    }
                    .padding(.horizontal, 6.67)
                    .frame(height: 28)
                    .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, UzayM.box)
                .accessibilityLabel("\(MonthSummary.title(m)), \(UzayFmt.dur(total)). Raporu aç")
            }
        }
        .frame(width: UzayM.w)
    }
}

/// Aylık rapor (monitörde). `onClose` varsa ayın ilk açılışındaki pencere (TAMAM düğmesiyle).
struct UzayMonthView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let month: String
    let back: String
    let onBack: () -> Void
    var onClose: (() -> Void)? = nil

    var body: some View {
        let snap = engine.snapshot(at: Date())
        let m = MonthSummary(month: month, snap: snap, book: BadgeBook(snap))
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayPageHeader.tallHeight) {
                content(m)
            }
            UzayPageHeader(back: back, title: onClose == nil ? "AYLIK RAPOR" : "AYIN ÖZETİ",
                           subtitle: MonthSummary.title(month), onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private func content(_ m: MonthSummary) -> some View {
        let diff = m.previous.map { m.total - $0 }
        return VStack(spacing: 0) {
            UzaySection(title: "AYIN TOPLAMI")
                .padding(.top, 2)
            UzaySegmentTime(text: TimeText.hm(m.total), color: m.total > 0 ? Color(rgb: 0x8cff8c) : UzayPal.dim)
                .frame(width: UzayM.w * 0.62, height: 46)
                .frame(width: UzayM.w - UzayM.box * 2, height: 63.33)
                .overlay(Rectangle().strokeBorder(UzayPal.text, lineWidth: 0.67))
                .padding(.top, 7.67)
                .accessibilityLabel("Ayın toplamı \(UzayFmt.dur(m.total))")
            if let d = diff {
                UzayTrendRow(text: "ÖNCEKİ AYA GÖRE " + (d >= 0 ? "+" : "-") + UzayFmt.dur(abs(d)),
                             color: d >= 0 ? UzayPal.bright : UzayPal.amber, up: d == 0 ? nil : d > 0, size: 12)
                    .padding(.top, 4.33)
            }
            pair(UzayValueBox(label: "ÇALIŞILAN GÜN", value: "\(m.studyDays)"),
                 UzayValueBox(label: "GÜNLÜK ORT.", value: m.avg.map { UzayFmt.dur($0) } ?? "-"))
                .padding(.top, 9.67)
            pair(UzayValueBox(label: "EN İYİ GÜN",
                              value: m.bestDay.map { "\(UzayFmt.short($0.key, today: "")) · \(TimeText.hmShort($0.seconds))" } ?? "-",
                              color: UzayPal.amber),
                 UzayValueBox(label: "EN İYİ HAFTA",
                              value: m.bestWeek.map { TimeText.hmShort($0.seconds) } ?? "-", color: UzayPal.amber))
                .padding(.top, 6.67)
            pair(UzayValueBox(label: "EN UZUN SERİ", value: "\(m.streak) GÜN"),
                 UzayValueBox(label: "İZİN GÜNÜ", value: "\(m.izinDays)"))
                .padding(.top, 6.67)
            if m.wins > 0 {
                UzayHelp(text: "FİLODA \(m.wins) HAFTA BİRİNCİ OLDUN!", color: UzayPal.amber, size: 12, center: true)
                    .padding(.top, 8)
            }
            UzaySection(title: "BU AY KAZANILAN NİŞANLAR", right: "\(m.badges.count)")
                .padding(.top, 10.33)
            if m.badges.isEmpty {
                UzayHelp(text: "BU AY NİŞAN YOK", size: 12, center: true)
                    .padding(.top, 6)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 6) {
                    ForEach(m.badges, id: \.def.id) { b in
                        UzayPatch(glyph: b.def.glyph, on: true, radius: 12)
                            .accessibilityLabel(b.def.name)
                    }
                }
                .padding(.horizontal, UzayM.box)
                .padding(.top, 7)
            }
            if let onClose {
                Button("TAMAM") {
                    Feedback.shared.tap()
                    onClose()
                }
                .buttonStyle(UzayButtonStyle(height: 29.33))
                .padding(.horizontal, UzayM.box)
                .padding(.top, 12)
            }
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    private func pair(_ a: UzayValueBox, _ b: UzayValueBox) -> some View {
        HStack(spacing: 6.67) {
            a
            b
        }
        .padding(.horizontal, UzayM.box)
        .frame(height: 39.33)
    }
}
