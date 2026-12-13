import SwiftUI

// MARK: CHRONIE OS paylaşım görselleri

/// Fotoğraflar'a kaydedilen gün ve hafta görselleri: krem masaüstünde bir pencere, altta görev çubuğu.
/// Tasarım 540x540; net görünsün diye 2 katı (1080x1080) çizilir. (ARCADE'in görseli ShareCard.)
enum OSShare {
    @MainActor
    static func dayPNG(key: String, total: Int, rank: Int, sessions: [StudySession], live: DayPart?) -> Data? {
        let blocks = dayBlocks(key: key, sessions: sessions, live: live)
        let count = sessions.count + (live == nil ? 0 : 1)
        return png(OSShareCanvas(title: DayFormat.long(key), icon: .osCal, date: dateText(key)) {
            OSDayShareContent(total: total, rank: rank, blocks: blocks, count: count)
        })
    }

    @MainActor
    static func weekPNG(weekStart: String, total: Int, average: Double?, bars: [OSBarChart.Bar]) -> Data? {
        let today = DayKey.key(Date())
        let last = DayKey.add(weekStart, 6)
        return png(OSShareCanvas(title: DayFormat.weekRange(weekStart), icon: .osChart,
                                 date: dateText(min(today, last))) {
            OSWeekShareContent(total: total, average: average, bars: bars)
        })
    }

    static func rankText(_ r: Int) -> String {
        if r == 0 { return "Henüz skor yok" }
        if r == 1 { return "Ayın en iyi günü" }
        return "Ayın \(r). en iyi günü"
    }

    /// "2026-12-13" -> "13.12.2026"
    static func dateText(_ key: String) -> String {
        let p = DayKey.parts(key)
        return String(format: "%02d.%02d.%d", p.d, p.m, p.y)
    }

    /// Oturumların gün içindeki yerleri: 0 = sabah 04:00, 1 = ertesi sabah 04:00 (gün o saatte biter).
    /// Elle eklenen kayıtların saati olmadığı için çizelgede yer almazlar.
    static func dayBlocks(key: String, sessions: [StudySession], live: DayPart?) -> [ClosedRange<Double>] {
        let p = DayKey.parts(key)
        guard let start = DayKey.calendar.date(from: DateComponents(year: p.y, month: p.m, day: p.d,
                                                                    hour: DayKey.dayStartHour)) else { return [] }
        let t0 = start.timeIntervalSince1970
        var spans: [(Double, Double)] = sessions.compactMap { s in
            guard let a = s.s, let b = s.e else { return nil }
            return (a / 1000, b / 1000)
        }
        if let part = live {
            spans.append((part.s / 1000, part.e / 1000))
        }
        return spans.compactMap { span -> ClosedRange<Double>? in
            let f0 = min(max((span.0 - t0) / 86_400, 0), 1)
            let f1 = min(max((span.1 - t0) / 86_400, 0), 1)
            return f1 > f0 ? f0...f1 : nil
        }
    }

    @MainActor
    private static func png<V: View>(_ view: V) -> Data? {
        let renderer = ImageRenderer(content: view.environment(\.displayScale, 2))
        renderer.scale = 2
        return renderer.uiImage?.pngData()
    }
}

/// Duvar kâğıdı, ortada içeriğe göre boylanan pencere, altta görev çubuğu
struct OSShareCanvas<Content: View>: View {
    let title: String
    let icon: Sprite
    let date: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                OSTitleBar(title: title, icon: icon, onClose: {})
                content()
                    .padding(.horizontal, 10)
                    .padding(.top, 12)
                    .padding(.bottom, 14)
            }
            .padding(3)
            .background(OSPal.face)
            .osRaised()
            .osShadow()
            .frame(width: 456)
            Spacer(minLength: 0)
            OSShareTaskbar(date: date)
        }
        .frame(width: 540, height: 540)
        .background(OSWallpaper())
    }
}

/// Görev çubuğu: solda Chronie düğmesi, sağda tarih
struct OSShareTaskbar: View {
    let date: String

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                PixelArt(sprite: .osLogo, unit: 1)
                Text(verbatim: "Chronie")
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                    .fixedSize()
            }
            .frame(width: 132, height: 33)
            .background(OSPal.face)
            .osRaised()
            Spacer(minLength: 0)
            Text(verbatim: date)
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
                .fixedSize()
                .padding(.horizontal, 12)
                .frame(height: 33)
                .osSunken()
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .background(OSPal.face)
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                Rectangle().fill(OSPal.lightIn).frame(height: 1)
                Rectangle().fill(OSPal.light).frame(height: 1)
            }
        }
    }
}

/// Gün: büyük skor, ayın kaçıncı günü olduğu ve gün boyu çizelgesi
struct OSDayShareContent: View {
    let total: Int
    let rank: Int
    let blocks: [ClosedRange<Double>]
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Günün skoru")
                .font(OSPal.text(24))
                .foregroundColor(OSPal.label)
                .padding(.leading, 2)
            VStack(spacing: 12) {
                PixelArt(sprite: OSDigits.sprite(TimeText.hm(total)), unit: 12)
                HStack(spacing: 8) {
                    PixelArt(sprite: .osTrophy, unit: 1)
                    Text(verbatim: OSShare.rankText(rank))
                        .font(OSPal.text(26))
                        .foregroundColor(OSPal.ink)
                        .fixedSize()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 18)
            .padding(.bottom, 16)
            .osField()
            .padding(.top, 6)
            if !blocks.isEmpty {
                OSGroupBox(title: "Gün boyu · \(count) oturum") {
                    OSDayStrip(blocks: blocks)
                }
                .padding(.top, 14)
            }
        }
    }
}

/// Sabah 04:00'ten ertesi sabah 04:00'e kadar: lacivert kutular çalışılan saatler
struct OSDayStrip: View {
    let blocks: [ClosedRange<Double>]

    /// Kesikli çizgiler ve altlarındaki saatler (04:00'ten 2, 8, 14, 20 saat sonra)
    private static let ticks: [Double] = [2.0 / 24, 8.0 / 24, 14.0 / 24, 20.0 / 24]
    private static let labels = ["06", "12", "18", "00"]

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack(alignment: .topLeading) {
                    ForEach(0..<Self.ticks.count, id: \.self) { i in
                        OSShareVLine()
                            .stroke(OSPal.inkDim, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            .frame(width: 1, height: h)
                            .offset(x: (w * Self.ticks[i]).rounded())
                    }
                    ForEach(0..<blocks.count, id: \.self) { i in
                        let x0 = (w * blocks[i].lowerBound).rounded()
                        let x1 = (w * blocks[i].upperBound).rounded()
                        Rectangle()
                            .fill(OSPal.navy)
                            .frame(width: max(2, x1 - x0), height: max(2, h - 8))
                            .offset(x: x0, y: 4)
                    }
                }
            }
            .padding(4)
            .frame(height: 34)
            .background(OSPal.paper)
            .osSunken()
            GeometryReader { geo in
                ForEach(0..<Self.ticks.count, id: \.self) { i in
                    Text(verbatim: Self.labels[i])
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                        .fixedSize()
                        .position(x: 4 + (geo.size.width - 8) * Self.ticks[i], y: 9)
                }
            }
            .frame(height: 18)
        }
        .accessibilityHidden(true)
    }
}

struct OSShareVLine: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        return p
    }
}

/// Hafta: toplam, günlük ortalama ve gün gün sütunlar (en iyi gün sarı)
struct OSWeekShareContent: View {
    let total: Int
    let average: Double?
    let bars: [OSBarChart.Bar]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Haftanın toplamı")
                .font(OSPal.text(24))
                .foregroundColor(OSPal.label)
                .padding(.leading, 2)
            VStack(spacing: 10) {
                PixelArt(sprite: OSDigits.sprite(TimeText.hm(total)), unit: 10)
                if let a = average {
                    Text(verbatim: "Günlük ortalama \(OSDuration.text(Int(a)))")
                        .font(OSPal.text(26))
                        .foregroundColor(OSPal.ink)
                        .fixedSize()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
            .padding(.bottom, 14)
            .osField()
            .padding(.top, 6)
            OSGroupBox(title: "Günler") {
                OSBarChart(bars: bars, maxHeight: 90, barWidth: 30)
            }
            .padding(.top, 14)
        }
    }
}
