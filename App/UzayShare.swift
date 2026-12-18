import SwiftUI

// MARK: UZAY paylaşım görselleri

/// Gün sayfası ve Haftalık Rapor'daki FOTOĞRAFLARA KAYDET: kokpitin penceresi, üst göstergeler ve ortadaki
/// monitör; altta CHRONIE şeridi. Pencerede gemi o günün (ya da haftanın) sonunda hangi duraktaysa o görünür.
/// Tasarım 360x360 nokta; 3 katı (1080x1080) çizilir.
enum UzayShare {
    /// GÜNÜN SKORU: "06:20", "AYIN 5. EN İYİ GÜNÜ"; altta "15 ARALIK 2026 / SALI"
    @MainActor
    static func dayPNG(key: String, total: Int, rankText: String, record: Int, data: StudyData, now: Date) -> Data? {
        let journey = UzayJourney.seconds(data, now: now.ms, through: key)
        let p = DayKey.parts(key)
        let card = UzayShareCard(view: UzayJourney.position(journey).index,
                                 left: UzayJourney.readout(journey),
                                 right: "REKOR > " + TimeText.hm(record),
                                 title: "GÜNÜN SKORU",
                                 seg: TimeText.hm(total),
                                 sub: rankText,
                                 footTop: "\(p.d) \(DayFormat.months[max(0, min(11, p.m - 1))]) \(p.y)",
                                 footBottom: UzayFmt.weekdaysLong[DayKey.weekdayIndex(key)])
        return png(card)
    }

    /// HAFTANIN TOPLAMI: "33:01", "GÜNLÜK ORT. 4 SA 43 DK"; üstte o hafta gidilen yol ve varılan durak
    @MainActor
    static func weekPNG(weekStart: String, total: Int, average: Double?, record: Int, data: StudyData,
                        now: Date) -> Data? {
        let end = UzayJourney.seconds(data, now: now.ms, through: DayKey.add(weekStart, 6))
        var left = UzayJourney.readout(end)
        var right = "REKOR > " + TimeText.hm(record)
        if let j = UzayWeeklyView.journey(data, weekStart: weekStart, now: now) {
            left = "BU HAFTA \(UzayWeeklyView.gainText(j.end - j.start)) YOL"
            let k0 = UzayJourney.position(j.start).index
            let k1 = UzayJourney.position(j.end).index
            if k1 > k0 {
                right = "\(UzayJourney.stops[k1].dative) VARDIN"
            }
        }
        let card = UzayShareCard(view: UzayJourney.position(end).index,
                                 left: left,
                                 right: right,
                                 title: "HAFTANIN TOPLAMI",
                                 seg: TimeText.hm(total),
                                 sub: "GÜNLÜK ORT. " + UzayAnalysisView.avgText(average),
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

/// Paylaşım görseli: kokpitin pencere ve monitör kısmı (tuvalin 213..533 noktası) ve altta CHRONIE şeridi
struct UzayShareCard: View {
    /// Penceredeki durak
    let view: Int
    let left: String
    let right: String
    let title: String
    let seg: String
    let sub: String
    let footTop: String
    let footBottom: String

    static let side: CGFloat = 360
    static let cropTop: CGFloat = 213.33
    static let cropHeight: CGFloat = 320

    var body: some View {
        let s = Self.side / UzayLayout.canvas.width
        let top = Self.cropHeight * s
        VStack(spacing: 0) {
            cockpit
                .frame(width: UzayLayout.canvas.width, height: UzayLayout.canvas.height, alignment: .topLeading)
                .scaleEffect(s, anchor: .topLeading)
                .offset(y: -Self.cropTop * s)
                .frame(width: Self.side, height: top, alignment: .topLeading)
                .clipped()
            footer
                .frame(width: Self.side, height: Self.side - top)
        }
        .frame(width: Self.side, height: Self.side)
        .background(Color(rgb: 0x0a100d))
    }

    private var cockpit: some View {
        ZStack(alignment: .topLeading) {
            UzayCanvasImage(name: "UzayKokpitHazir")
            UzayWindowView(index: view)
            UzayReadout(text: left, box: UzayLayout.readLeft)
            UzayReadout(text: right, box: UzayLayout.readRight)
            monitor
        }
    }

    /// Ortadaki monitör: başlık, 7 parçalı değer ve alt satır
    private var monitor: some View {
        let r = UzayLayout.crt
        let segWidth = r.width * (seg.count > 5 ? 0.84 : 0.6)
        return ZStack(alignment: .topLeading) {
            Text(verbatim: title)
                .font(.pixel(12))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 3)
                .frame(width: r.width * 0.84)
                .position(x: r.midX, y: r.minY + r.height * 0.24)
            UzaySegmentTime(text: seg, color: Color(rgb: 0x8cff8c))
                .frame(width: segWidth, height: 44)
                .position(x: r.midX, y: r.minY + r.height * 0.61)
            Text(verbatim: sub)
                .font(UzayPal.vt(12))
                .foregroundColor(UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2)
                .frame(width: r.width * 0.86)
                .position(x: r.midX, y: r.minY + r.height * 0.9)
        }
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
