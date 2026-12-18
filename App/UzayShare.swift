import SwiftUI

// MARK: UZAY paylaşım görselleri

/// Gün sayfası ve Haftalık Rapor'daki FOTOĞRAFLARA KAYDET: kokpitteki monitör tek başına (koyu zeminde),
/// camında günün ya da haftanın süresi; altta CHRONIE şeridi.
/// Tasarım 360x360 nokta; 3 katı (1080x1080) çizilir. Monitör resmi: tools/make_uzay_share.py
enum UzayShare {
    /// GÜNÜN SKORU: "06:20", "AYIN 5. EN İYİ GÜNÜ"; altta "15 ARALIK 2026 / SALI"
    @MainActor
    static func dayPNG(key: String, total: Int, rankText: String) -> Data? {
        let p = DayKey.parts(key)
        let card = UzayShareCard(title: "GÜNÜN SKORU",
                                 seg: TimeText.hm(total),
                                 sub: rankText,
                                 footTop: "\(p.d) \(DayFormat.months[max(0, min(11, p.m - 1))]) \(p.y)",
                                 footBottom: UzayFmt.weekdaysLong[DayKey.weekdayIndex(key)])
        return png(card)
    }

    /// HAFTANIN TOPLAMI: pazartesiden pazara (pazar dahil) toplam ve her günün süresi; altta "7–13 ARALIK"
    @MainActor
    static func weekPNG(weekStart: String, total: Int, days: [Int?]) -> Data? {
        let card = UzayShareCard(title: "HAFTANIN TOPLAMI",
                                 seg: TimeText.hm(total),
                                 days: days,
                                 footTop: UzayFmt.weekRange(weekStart),
                                 footBottom: "HAFTALIK RAPOR")
        return png(card)
    }

    @MainActor
    private static func png<V: View>(_ view: V) -> Data? {
        let renderer = ImageRenderer(content: view.environment(\.displayScale, 3))
        renderer.scale = 3
        return renderer.uiImage?.pngData()
    }
}

/// Paylaşım görseli: üstte monitör (UzayPaylasMonitor), camında yazılar; altta CHRONIE şeridi
struct UzayShareCard: View {
    let title: String
    let seg: String
    var sub: String? = nil
    /// Haftalık görsel: pazartesiden pazara günlerin süresi (gelecek günler nil)
    var days: [Int?]? = nil
    let footTop: String
    let footBottom: String

    static let side: CGFloat = 360
    /// Monitör resminin boyu (1080x879 piksel)
    static let top: CGFloat = 293
    /// Monitörün camının resimdeki yeri (tools/make_uzay_share.py yazar)
    static let glass = CGRect(x: 62.3, y: 54.3, width: 238.9, height: 162.1)

    var body: some View {
        VStack(spacing: 0) {
            Image("UzayPaylasMonitor")
                .resizable()
                .frame(width: Self.side, height: Self.top)
                .overlay(alignment: .topLeading) {
                    screen
                        .frame(width: Self.side, height: Self.top, alignment: .topLeading)
                }
            footer
                .frame(width: Self.side, height: Self.side - Self.top)
        }
        .frame(width: Self.side, height: Self.side)
        .background(Color(rgb: 0x0a100d))
    }

    @ViewBuilder
    private var screen: some View {
        if let days = days {
            weekScreen(days)
        } else {
            dayScreen
        }
    }

    /// Gün: başlık, büyük 7 parçalı süre ve ayın kaçıncı günü olduğu
    private var dayScreen: some View {
        let g = Self.glass
        return ZStack(alignment: .topLeading) {
            titleText(14)
                .position(x: g.midX, y: g.minY + g.height * 0.21)
            UzaySegmentTime(text: seg, color: Color(rgb: 0x8cff8c))
                .frame(width: 150, height: 56)
                .position(x: g.midX, y: g.minY + g.height * 0.5)
            Text(verbatim: sub ?? "")
                .font(UzayPal.vt(15))
                .foregroundColor(UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2)
                .frame(width: g.width * 0.86)
                .position(x: g.midX, y: g.minY + g.height * 0.79)
        }
        .frame(width: Self.side, height: Self.top, alignment: .topLeading)
    }

    /// Hafta: başlık, toplam ve pazartesiden pazara günler
    private func weekScreen(_ days: [Int?]) -> some View {
        let g = Self.glass
        return ZStack(alignment: .topLeading) {
            titleText(12.67)
                .position(x: g.midX, y: g.minY + g.height * 0.15)
            UzaySegmentTime(text: seg, color: Color(rgb: 0x8cff8c))
                .frame(width: 118, height: 44)
                .position(x: g.midX, y: g.minY + g.height * 0.37)
            UzayShareDays(values: days)
                .frame(width: g.width - 40, height: 56)
                .position(x: g.midX, y: g.minY + g.height * 0.72)
        }
        .frame(width: Self.side, height: Self.top, alignment: .topLeading)
    }

    private func titleText(_ size: CGFloat) -> some View {
        Text(verbatim: title)
            .font(.pixel(size))
            .foregroundColor(UzayPal.bright)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .uzayGlow(radius: 3)
            .frame(width: Self.glass.width * 0.88)
    }

    /// Alt şerit: solda CHRONIE / UZAY YOLCULUĞU, sağda tarih
    private var footer: some View {
        ZStack(alignment: .top) {
            Color(rgb: 0x0a100d)
            Rectangle()
                .fill(UzayPal.fill3)
                .frame(height: 1.33)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("CHRONIE")
                        .font(.pixel(13.33))
                        .foregroundColor(UzayPal.bright)
                        .frame(height: 13.33)
                    Text("UZAY YOLCULUĞU")
                        .font(UzayPal.vt(11.33))
                        .foregroundColor(UzayPal.dim)
                        .frame(height: 11.33)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: footTop)
                        .font(UzayPal.vt(15.33))
                        .foregroundColor(UzayPal.text)
                        .lineLimit(1)
                        .frame(height: 15.33)
                    Text(verbatim: footBottom)
                        .font(UzayPal.vt(11.33))
                        .foregroundColor(UzayPal.dim)
                        .lineLimit(1)
                        .frame(height: 11.33)
                }
            }
            .uzayGlow(radius: 2.67)
            .padding(.horizontal, 17.33)
            .frame(maxHeight: .infinity)
            .padding(.top, 2.67)
        }
    }
}

/// Haftalık görseldeki günler: üstte süre, LED sütun, altta gün adı (PZT ... PAZ). En iyi gün turuncu.
struct UzayShareDays: View {
    let values: [Int?]

    var body: some View {
        let top = max(values.compactMap { $0 }.max() ?? 0, 1)
        let best = Self.bestIndex(values)
        HStack(spacing: 0) {
            ForEach(0..<values.count, id: \.self) { i in
                column(i, top: top, best: best)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    static func bestIndex(_ values: [Int?]) -> Int? {
        var index: Int? = nil
        var best = 0
        for i in 0..<values.count {
            if let v = values[i], v > best {
                best = v
                index = i
            }
        }
        return index
    }

    private func column(_ i: Int, top: Int, best: Int?) -> some View {
        let v = values[i] ?? 0
        let hi = i == best
        let count: Int = v > 0 ? max(1, Int((CGFloat(v) / CGFloat(top) * 10).rounded())) : 0
        let color: Color = hi ? UzayPal.amber : UzayPal.fill3
        let label: String = values[i] == nil ? "" : (v > 0 ? TimeText.hmShort(v) : "—")
        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text(verbatim: label)
                .font(UzayPal.vt(9.33))
                .foregroundColor(hi ? UzayPal.amber : (v > 0 ? UzayPal.text : UzayPal.dim))
                .lineLimit(1)
                .fixedSize()
                .frame(height: 10)
            VStack(spacing: 1) {
                ForEach(0..<count, id: \.self) { _ in
                    Rectangle()
                        .fill(color)
                        .frame(width: 14, height: 2)
                }
            }
            .padding(.top, 2)
            Text(verbatim: DayFormat.weekdays[i])
                .font(UzayPal.vt(9.33))
                .foregroundColor(hi ? UzayPal.amber : UzayPal.dim)
                .frame(height: 10)
                .padding(.top, 3)
        }
    }
}
