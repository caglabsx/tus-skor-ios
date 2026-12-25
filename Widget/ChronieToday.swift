import AppIntents
import SwiftUI
import WidgetKit

// ANA EKRAN WİDGET'I (1.4): görünüş uygulamada seçili temaya uyar.
// ARCADE: oyun ekranı (BUGÜN / HI-SCORE, PLAYER 1, sarı rakamlar, parçalı hedef çubuğu; ortada uygulamadaki
//         START / PAUSE düğmesi). CHRONIE OS: masaüstü (LCD saat, BUGÜN.TXT penceresi, görev çubuğunda düğme).
// UZAY: seyir haritası (duraklar, gemi, sıradaki durağa kalan süre, kokpit düğmesi).
// Kilit ekranında: satır, halka ve saatin üstündeki tek satır; iOS bunları tek renge boyar, tema yazı tipinden
// ve şekillerden belli olur.
// Veriyi uygulama hazırlar (Shared/WidgetFeed.swift); kronometre çalışırken süre kendi kendine ilerler.

struct ChronieTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetFeed.kind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Bugün")
        .description("Bugünkü çalışma süren, hedefin ve serin. Kronometreyi buradan başlatıp molaya alabilirsin.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let day: WidgetDay
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), day: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let now = Date()
        if !context.isPreview, let feed = WidgetFeed.load() {
            completion(TodayEntry(date: now, day: feed.at(now)))
        } else {
            completion(TodayEntry(date: now, day: .sample))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        guard let feed = WidgetFeed.load() else {
            // Uygulama güncellemeden sonra henüz açılmadı: boş gün göster, bir saat sonra yeniden bak
            let empty = WidgetDay(date: now, total: 0, running: false, paused: false, goal: nil, next: nil,
                                  streak: 0, examDays: nil, theme: "arcade")
            completion(Timeline(entries: [TodayEntry(date: now, day: empty)], policy: .after(now.addingTimeInterval(3600))))
            return
        }
        let dates = [now] + feed.changes(after: now)
        let entries = dates.map { TodayEntry(date: $0, day: feed.at($0)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let day = entry.day
        switch family {
        case .accessoryRectangular:
            TodayRectangular(day: day)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryCircular:
            TodayCircular(day: day)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryInline:
            TodayInline(day: day)
                .containerBackground(for: .widget) { Color.clear }
        default:
            let medium = family == .systemMedium
            switch day.theme {
            case "os":
                TodayOS(day: day, medium: medium)
                    .containerBackground(for: .widget) { TodayOSBackdrop() }
            case "uzay":
                TodayUzay(day: day, medium: medium)
                    .containerBackground(for: .widget) { TodayUzayBackdrop() }
            default:
                TodayArcade(day: day, medium: medium)
                    .containerBackground(for: .widget) { TodayArcadeBackdrop() }
            }
        }
    }
}

// MARK: Ortak parçalar

enum TodayText {
    /// "6 SA", "45 DK", "6 SA 30 DK" (küçük harfle: "6 sa 30 dk")
    static func hours(_ sec: Int, upper: Bool) -> String {
        let h = sec / 3600
        let m = (sec % 3600) / 60
        let sa = upper ? "SA" : "sa"
        let dk = upper ? "DK" : "dk"
        if h == 0 {
            return "\(m) \(dk)"
        }
        return m == 0 ? "\(h) \(sa)" : "\(h) \(sa) \(m) \(dk)"
    }

    static func exam(_ n: Int, upper: Bool) -> String {
        if n == 0 {
            return upper ? "SINAV GÜNÜ" : "Sınav günü"
        }
        return upper ? "SINAVA \(n) GÜN" : "Sınava \(n) gün"
    }

    /// Hedefin yüzdesi: "%55"; hedef yoksa yok
    static func percent(_ day: WidgetDay) -> String? {
        day.goalFraction.map { "%\(Int(($0 * 100).rounded(.down)))" }
    }
}

/// Saat:dakika. Çalışırken kendi kendine ilerler; iOS 17'de sistemin sayacı saniyeyi de yazar.
struct TodayHM: View {
    let anchor: Date
    let running: Bool
    let seconds: Int
    var pad = true

    var body: some View {
        if running {
            if #available(iOS 18.0, *) {
                Text(.durationOffset(to: anchor),
                     format: Duration.TimeFormatStyle(pattern: .hourMinute(padHourToLength: pad ? 2 : 1, roundSeconds: .down),
                                                      locale: Locale(identifier: "en_US_POSIX")))
            } else {
                Text(timerInterval: anchor...Date.distantFuture, countsDown: false)
            }
        } else {
            Text(verbatim: pad ? TimeText.hm(seconds) : TimeText.hmShort(seconds))
        }
    }
}

/// Parçalı çubuk (hedef). Widget beş dakikada bir tazelendiği için parçalar da öyle yanar.
struct TodaySegments: View {
    let fraction: Double
    let count: Int
    let on: Color
    let off: Color
    var spacing: CGFloat = 2

    var body: some View {
        let lit = Int((fraction * Double(count)).rounded(.down))
        HStack(spacing: spacing) {
            ForEach(0..<count, id: \.self) { i in
                Rectangle()
                    .fill(i < lit ? on : off)
            }
        }
    }
}

/// Bir yere kalan süre: çalışırken geri sayar
struct TodayCountdown: View {
    let day: WidgetDay
    let left: Int
    let width: CGFloat

    var body: some View {
        Group {
            if day.running {
                let end = day.date.addingTimeInterval(TimeInterval(left))
                Text(timerInterval: day.date...max(day.date, end), countsDown: true)
            } else {
                Text(verbatim: TimeText.hmsShort(left))
            }
        }
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .frame(width: width, alignment: .trailing)
    }
}

// MARK: ARCADE

struct TodayArcadeBackdrop: View {
    /// Kenarlardaki yıldızlar: yer (oran), boy, renk. Gri olanlar sönük.
    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, rgb: UInt32)] = [
        (0.035, 0.30, 2, 0xffffff), (0.05, 0.62, 2, 0x23d5ff), (0.03, 0.86, 1.5, 0x8c8ca8),
        (0.975, 0.10, 2, 0xffffff), (0.978, 0.52, 1.5, 0x8c8ca8), (0.97, 0.90, 2, 0xffd400),
        (0.30, 0.035, 1.5, 0x8c8ca8), (0.62, 0.04, 2, 0x23d5ff), (0.45, 0.955, 1.5, 0x8c8ca8),
        (0.72, 0.96, 2, 0xffffff), (0.16, 0.04, 2, 0xffd400), (0.86, 0.035, 1.5, 0x8c8ca8),
    ]

    var body: some View {
        ZStack {
            Color.black
            Canvas { ctx, size in
                for star in Self.stars {
                    let r = CGRect(x: star.x * size.width, y: star.y * size.height, width: star.size, height: star.size)
                    let dim = star.rgb == 0x8c8ca8
                    if !dim {
                        ctx.fill(Path(ellipseIn: r.insetBy(dx: -2, dy: -2)), with: .color(Color(rgb: star.rgb).opacity(0.25)))
                    }
                    ctx.fill(Path(r), with: .color(Color(rgb: star.rgb).opacity(dim ? 0.4 : 1)))
                }
            }
            ScanLines()
                .fill(Color.white.opacity(0.03))
        }
    }
}

/// Kırmızı gölgeli sarı piksel sayaç, ortalı
struct TodayArcadeClock: View {
    let day: WidgetDay
    let size: CGFloat
    let shadow: CGFloat

    var body: some View {
        ZStack {
            LiveClockText(state: day.clockState, font: .pixel(size))
                .foregroundColor(Pal.red)
                .offset(x: shadow, y: shadow)
            LiveClockText(state: day.clockState, font: .pixel(size))
                .foregroundColor(Pal.yellow)
        }
        .multilineTextAlignment(.center)
        .lineLimit(1)
        .frame(maxWidth: .infinity)
    }
}

struct TodayArcade: View {
    let day: WidgetDay
    let medium: Bool

    var body: some View {
        HStack(spacing: 8) {
            VStack(spacing: 0) {
                header
                Spacer(minLength: 4)
                VStack(spacing: medium ? 7 : 6) {
                    if !medium {
                        Text("PLAYER 1")
                            .font(.pixel(6))
                            .foregroundColor(Pal.cyan)
                    }
                    TodayArcadeClock(day: day, size: medium ? 22 : 15, shadow: medium ? 3 : 2)
                    status
                }
                Spacer(minLength: 4)
                footer
            }
            if medium {
                button
            }
        }
        .padding(.vertical, medium ? 14 : 12)
        .padding(.leading, medium ? 16 : 12)
        .padding(.trailing, medium ? 8 : 12)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
                Text("BUGÜN")
                    .font(.pixel(6))
                    .foregroundColor(Pal.red)
                TodayHM(anchor: day.anchor, running: day.running, seconds: day.total)
                    .font(.pixel(8))
                    .foregroundColor(Pal.yellow)
                    .multilineTextAlignment(.leading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: 52, alignment: .leading)
            }
            Spacer(minLength: 2)
            if medium {
                Text("PLAYER 1")
                    .font(.pixel(6))
                    .foregroundColor(Pal.cyan)
                    .padding(.top, 7)
                Spacer(minLength: 2)
            }
            VStack(alignment: .trailing, spacing: 4) {
                Text("HI-SCORE")
                    .font(.pixel(6))
                    .foregroundColor(Pal.red)
                TodayHM(anchor: day.anchor, running: day.bestLive, seconds: day.best)
                    .font(.pixel(8))
                    .foregroundColor(Pal.yellow)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: 52, alignment: .trailing)
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        Group {
            if day.running {
                Text("ÇALIŞIYOR")
                    .foregroundColor(Pal.green)
            } else if day.paused {
                Text("MOLA")
                    .foregroundColor(Pal.yellow)
            } else {
                Text("PRESS START")
                    .foregroundColor(Pal.cyan)
            }
        }
        .font(.pixel(6))
        .lineLimit(1)
    }

    private var footer: some View {
        VStack(spacing: 5) {
            if let f = day.goalFraction {
                TodaySegments(fraction: f, count: 12, on: Pal.yellow, off: Color(rgb: 0x3d3300))
                    .frame(height: 6)
            }
            if medium {
                if let next = day.next, let left = day.nextLeft {
                    HStack(spacing: 4) {
                        Text(verbatim: "SIRADAKİ: \(next.name)")
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 2)
                        TodayCountdown(day: day, left: left, width: 60)
                            .foregroundColor(Pal.yellow)
                    }
                } else if let goal = day.goal {
                    row(left: "HEDEF \(TodayText.hours(goal, upper: true))", leftColor: Pal.yellowDim,
                        right: TodayText.percent(day), rightColor: Pal.yellow)
                }
                row(left: "SERİ \(day.streak)", leftColor: Pal.cyan,
                    right: day.examDays.map { TodayText.exam($0, upper: true) }, rightColor: Pal.red)
            } else if let goal = day.goal {
                row(left: "HEDEF \(TodayText.hours(goal, upper: true))", leftColor: Pal.yellowDim,
                    right: "SERİ \(day.streak)", rightColor: Pal.cyan)
            } else {
                row(left: "SERİ \(day.streak)", leftColor: Pal.cyan,
                    right: day.examDays.map { TodayText.exam($0, upper: true) }, rightColor: Pal.red)
            }
        }
        .font(.pixel(6))
    }

    private func row(left: String, leftColor: Color, right: String?, rightColor: Color) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: left)
                .foregroundColor(leftColor)
            Spacer(minLength: 2)
            if let right {
                Text(verbatim: right)
                    .foregroundColor(rightColor)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// Uygulamadaki düğmenin aynısı: çalışırken sarı PAUSE, değilken yeşil START
    private var button: some View {
        Button(intent: ToggleTimerIntent(value: !day.running)) {
            VStack(spacing: 8) {
                PixelArt(sprite: day.running ? .c2YPause : .c2GPlay, unit: 2.4)
                Text(day.running ? "PAUSE" : "START")
                    .font(.pixel(6))
                    .foregroundColor(day.running ? Pal.yellow : Pal.startLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(width: 64)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.running ? "Duraklat" : "Başlat")
    }
}

// MARK: CHRONIE OS

/// Noktalı yeşil masaüstü
struct TodayOSBackdrop: View {
    var body: some View {
        ZStack {
            Color(rgb: 0x2f6f6a)
            Canvas { ctx, size in
                var dots = Path()
                var y: CGFloat = 3
                while y < size.height {
                    var x: CGFloat = 3
                    while x < size.width {
                        dots.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                        x += 6
                    }
                    y += 6
                }
                ctx.fill(dots, with: .color(Color(rgb: 0x3a7f79)))
            }
        }
    }
}

struct TodayOS: View {
    let day: WidgetDay
    let medium: Bool

    private static let lcdGreen = Color(rgb: 0x7ff2a6)

    var body: some View {
        VStack(spacing: 0) {
            if medium {
                desktopMedium
            } else {
                desktopSmall
            }
            taskbar
        }
    }

    // Küçük: masaüstünde LCD saat
    private var desktopSmall: some View {
        VStack(spacing: 7) {
            TodayHM(anchor: day.anchor, running: day.running, seconds: day.total, pad: false)
                .font(.lcd(30))
                .foregroundColor(Self.lcdGreen)
                .shadow(color: Self.lcdGreen.opacity(0.6), radius: 4)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 4)
                .frame(width: 104, height: 42)
                .background(Color(rgb: 0x0f1f14))
                .osSunken()
                .padding(3)
                .background(OSPal.face)
                .osRaised()
            Text(verbatim: smallLine)
                .font(OSPal.text(15))
                .foregroundColor(OSPal.light)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var smallLine: String {
        guard let f = day.goalFraction, let p = TodayText.percent(day) else {
            return "Seri \(day.streak) gün"
        }
        return f >= 1 ? "Hedef tamam!" : "Hedef \(p)"
    }

    // Orta: simgeler ve BUGÜN.TXT penceresi
    private var desktopMedium: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 8) {
                icon(label: "Süre") {
                    ZStack {
                        Circle()
                            .fill(OSPal.light)
                        Circle()
                            .strokeBorder(OSPal.ink, lineWidth: 2)
                        Rectangle()
                            .fill(OSPal.ink)
                            .frame(width: 2, height: 7)
                            .offset(y: -3)
                        Rectangle()
                            .fill(OSPal.red)
                            .frame(width: 6, height: 2)
                            .offset(x: 3)
                    }
                    .frame(width: 22, height: 22)
                }
                if let n = day.examDays {
                    icon(label: "Sınav") {
                        Text(verbatim: "\(n)")
                            .font(OSPal.text(13))
                            .foregroundColor(OSPal.red)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(width: 20, height: 22)
                            .background(OSPal.light)
                            .overlay(Rectangle().strokeBorder(OSPal.ink, lineWidth: 2))
                    }
                }
            }
            .padding(.top, 2)
            window
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func icon<Picture: View>(label: String, @ViewBuilder picture: () -> Picture) -> some View {
        VStack(spacing: 2) {
            picture()
            Text(verbatim: label)
                .font(OSPal.text(13))
                .foregroundColor(OSPal.light)
                .lineLimit(1)
        }
        .frame(width: 40)
    }

    private var window: some View {
        VStack(spacing: 0) {
            HStack {
                Text("BUGÜN.TXT")
                    .font(OSPal.text(14))
                    .foregroundColor(OSPal.light)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4)
            .frame(height: 15)
            .background(OSPal.navy)
            VStack(spacing: 3) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 4) {
                        Text(verbatim: row.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        Text(verbatim: row.value)
                            .lineLimit(1)
                    }
                    .foregroundColor(row.hot ? OSPal.red : OSPal.ink)
                }
            }
            .font(OSPal.text(15))
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(OSPal.light)
            .osSunken()
            .padding(3)
        }
        .background(OSPal.face)
        .osRaised()
        .background(Color(rgb: 0x1d4642).offset(x: 3, y: 3))
    }

    private var rows: [(label: String, value: String, hot: Bool)] {
        var out: [(label: String, value: String, hot: Bool)] = [
            ("Çalışılan", TodayText.hours(day.total, upper: false), false),
        ]
        if let goal = day.goal {
            if day.total >= goal {
                out.append(("Hedef", "tamam!", false))
            } else {
                out.append(("Hedefe kalan", TodayText.hours(goal - day.total, upper: false), false))
            }
        }
        out.append(("Rekor", TodayText.hours(day.best, upper: false), false))
        if let next = day.next, let left = day.nextLeft {
            out.append(("Sıradaki: \(next.title)", "+" + TodayText.hours(max(60, left), upper: false), true))
        }
        if out.count < 4, let n = day.examDays {
            out.append(("Sınava kalan", "\(n) gün", false))
        }
        if out.count < 4 {
            out.append(("Seri", "\(day.streak) gün", false))
        }
        return Array(out.prefix(4))
    }

    // Görev çubuğu
    private var taskbar: some View {
        HStack(spacing: 4) {
            if medium {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(OSPal.navy)
                        .frame(width: 8, height: 8)
                    Text("Chronie")
                        .font(OSPal.text(15))
                        .foregroundColor(OSPal.ink)
                }
                .padding(.horizontal, 6)
                .frame(height: 20)
                .background(OSPal.face)
                .osRaised()
            }
            Button(intent: ToggleTimerIntent(value: !day.running)) {
                HStack(spacing: 4) {
                    PixelArt(sprite: day.running ? .osPause : .osPlay, unit: 1.4)
                    Text(verbatim: buttonText)
                        .font(OSPal.text(15))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.horizontal, 6)
                .frame(height: 20)
                .background(OSPal.face)
                .osRaised()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(day.running ? "Duraklat" : "Başlat")
            Spacer(minLength: 4)
            if medium {
                HStack(spacing: 5) {
                    PixelArt(sprite: day.running ? .osLedOn : .osLedOff, unit: 1)
                    LiveClockText(state: day.clockState, font: .lcd(14))
                        .foregroundColor(OSPal.ink)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 66, alignment: .trailing)
                }
                .padding(.horizontal, 6)
                .frame(height: 20)
                .osSunken()
            } else {
                Text(verbatim: "Seri \(day.streak)")
                    .font(OSPal.text(15))
                    .foregroundColor(OSPal.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .frame(height: 20)
                    .osSunken()
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 30)
        .background(OSPal.face)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(OSPal.light)
                .frame(height: 1)
        }
    }

    private var buttonText: String {
        if day.running {
            return medium ? "Duraklat" : "Mola"
        }
        return day.paused ? "Devam" : "Başlat"
    }
}

// MARK: UZAY

struct TodayUzayBackdrop: View {
    private static let stars: [(CGFloat, CGFloat)] = [
        (0.47, 0.12), (0.62, 0.25), (0.89, 0.42), (0.07, 0.47), (0.41, 0.45), (0.76, 0.08),
    ]

    var body: some View {
        ZStack {
            Color(rgb: 0x03100a)
            RadialGradient(colors: [Color(rgb: 0x0e2a1c), .clear], center: UnitPoint(x: 0.28, y: 0.15),
                           startRadius: 2, endRadius: 220)
            Canvas { ctx, size in
                for (x, y) in Self.stars {
                    ctx.fill(Path(CGRect(x: x * size.width, y: y * size.height, width: 1, height: 1)),
                             with: .color(Color(rgb: 0x9fb4c8).opacity(0.7)))
                }
            }
            ScanLines()
                .fill(Color.black.opacity(0.3))
        }
    }
}

/// Yolculuk şeridi: duraklar, aralarındaki yol ve gemi. Gemi widget her tazelendiğinde ilerler.
struct TodayUzayRoute: View {
    let journey: Int
    let running: Bool
    /// Gösterilen durak sayısı (küçükte 2: bulunduğun ve sıradaki)
    let count: Int
    /// Simgelerin altında durak adları
    let labels: Bool

    static let dim = Color(rgb: 0x4f9a5a)
    static let faint = Color(rgb: 0x2f6a3a)

    var body: some View {
        let pos = UzayJourney.position(journey)
        let k = pos.index
        let last = UzayJourney.last
        let first = count <= 2 ? min(k, last - 1) : min(max(0, k - 1), max(0, last - (count - 1)))
        let ids = Array(first...min(last, first + count - 1))
        GeometryReader { geo in
            let y: CGFloat = 12
            let inset: CGFloat = labels ? 26 : 11
            let step = ids.count > 1 ? (geo.size.width - 2 * inset) / CGFloat(ids.count - 1) : 0
            let xs = ids.map { inset + CGFloat($0 - first) * step }
            let shipW: CGFloat = running ? 26.67 : 20
            let nose = shipNose(k: k, first: first, fraction: pos.fraction, xs: xs, shipW: shipW)
            ZStack(alignment: .topLeading) {
                Path { p in
                    p.move(to: CGPoint(x: xs[0], y: y))
                    p.addLine(to: CGPoint(x: xs[xs.count - 1], y: y))
                }
                .stroke(UzayLive.glow.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                Path { p in
                    p.move(to: CGPoint(x: xs[0], y: y))
                    p.addLine(to: CGPoint(x: max(xs[0], nose - shipW / 2), y: y))
                }
                .stroke(UzayLive.digit, lineWidth: 1.5)
                .shadow(color: UzayLive.glow.opacity(0.8), radius: 3)
                ForEach(Array(ids.enumerated()), id: \.offset) { n, i in
                    Self.icon(i, seen: i <= k)
                        .position(x: xs[n], y: y)
                    if labels {
                        Text(verbatim: UzayJourney.stops[i].short)
                            .font(UzayLive.vt(12))
                            .foregroundColor(i == k ? UzayLive.text : (i == k + 1 ? UzayLive.amber : (i < k ? Self.dim : Self.faint)))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: max(10, step - 4))
                            .position(x: xs[n], y: 31)
                    }
                }
                PixelArt(sprite: running ? .uzayShipRight : .uzayShipBody, unit: 1.3333)
                    .frame(width: shipW, height: 9.33)
                    .position(x: nose - shipW / 2, y: y)
            }
        }
        .accessibilityHidden(true)
    }

    /// Durak simgesi (Onur Panosu'ndaki şeridin simgeleri). Büyük gezegenler daha ince piksellerle çizilir.
    static func icon(_ i: Int, seen: Bool) -> some View {
        let st = UzayJourney.stops[i]
        let cells = UzayIcons.route[st.icon] ?? (15, 15)
        let unit: CGFloat = max(cells.w, cells.h) <= 21 ? 1 : 2.0 / 3.0
        return Image("UzayRota-\(st.icon)-\(seen ? "a" : "d")")
            .resizable()
            .interpolation(.none)
            .frame(width: CGFloat(cells.w) * unit, height: CGFloat(cells.h) * unit)
    }

    static func half(_ i: Int) -> CGFloat {
        let cells = UzayIcons.route[UzayJourney.stops[i].icon] ?? (15, 15)
        let unit: CGFloat = max(cells.w, cells.h) <= 21 ? 1 : 2.0 / 3.0
        return CGFloat(cells.w) * unit / 2
    }

    /// Geminin burnu: bulunduğun duraktan sıradakine giden yolun oranı kadar ileride
    private func shipNose(k: Int, first: Int, fraction: Double, xs: [CGFloat], shipW: CGFloat) -> CGFloat {
        let a0 = xs[k - first]
        guard k < UzayJourney.last, k + 1 - first < xs.count else {
            return a0 - Self.half(k) - 3
        }
        let a = a0 + Self.half(k) + 3 + shipW
        let b = xs[k + 1 - first] - Self.half(k + 1) - 3
        return a + CGFloat(fraction) * max(0, b - a)
    }
}

struct TodayUzay: View {
    let day: WidgetDay
    let medium: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if medium {
                headerMedium
            } else {
                headerSmall
            }
            Spacer(minLength: 4)
            if let j = day.journey {
                TodayUzayRoute(journey: j, running: day.running, count: medium ? 5 : 2, labels: medium)
                    .frame(height: medium ? 38 : 24)
                Spacer(minLength: medium ? 2 : 4)
                if medium {
                    footerMedium(j)
                } else {
                    footerSmall(j)
                }
            } else {
                goalFallback
            }
        }
        .padding(14)
    }

    private var statusText: some View {
        Group {
            if day.running {
                Text("MOTOR ÇALIŞIYOR")
                    .foregroundColor(UzayLive.bright)
                    .shadow(color: UzayLive.glow.opacity(0.8), radius: 3)
            } else if day.paused {
                Text("MOLADA")
                    .foregroundColor(UzayLive.amber)
                    .shadow(color: UzayLive.amberGlow.opacity(0.8), radius: 3)
            } else {
                Text("MOTOR KAPALI")
                    .foregroundColor(UzayLive.text)
            }
        }
        .font(UzayLive.vt(15))
        .lineLimit(1)
    }

    private var digitColor: Color {
        day.running ? UzayLive.digit : UzayLive.digitPaused
    }

    private var headerSmall: some View {
        VStack(alignment: .leading, spacing: 3) {
            statusText
            TodayHM(anchor: day.anchor, running: day.running, seconds: day.total, pad: false)
                .font(UzayLive.seg(30))
                .foregroundColor(digitColor)
                .uzayLiveGlow(UzayLive.glow, radius: 3)
                .multilineTextAlignment(.leading)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private var headerMedium: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                statusText
                LiveClockText(state: day.clockState, font: UzayLive.seg(30))
                    .foregroundColor(digitColor)
                    .uzayLiveGlow(UzayLive.glow, radius: 3)
                    .multilineTextAlignment(.leading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: 142, alignment: .leading)
            }
            Spacer(minLength: 4)
            if let j = day.journey {
                nextStop(j)
            }
            Button(intent: ToggleTimerIntent(value: !day.running)) {
                Image(day.running ? "UzayDugmeCalisiyor" : "UzayDugmeMolada")
                    .resizable()
                    .frame(width: 40, height: 41)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(day.running ? "Duraklat" : "Başlat")
        }
    }

    private func nextStop(_ j: Int) -> some View {
        let k = UzayJourney.position(j).index
        return VStack(alignment: .trailing, spacing: 2) {
            if k < UzayJourney.last, let rem = UzayJourney.remaining(j) {
                Text("SIRADAKİ DURAK")
                    .font(UzayLive.vt(13))
                    .foregroundColor(UzayLive.text)
                Text(verbatim: UzayJourney.stops[k + 1].short)
                    .font(UzayLive.vt(18))
                    .foregroundColor(UzayLive.amber)
                    .shadow(color: UzayLive.amberGlow.opacity(0.7), radius: 3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Group {
                    if day.running {
                        TodayCountdown(day: day, left: rem, width: 84)
                    } else {
                        Text(verbatim: UzayJourney.mapDuration(rem, roundUp: true))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .font(UzayLive.vt(15))
                .foregroundColor(UzayLive.amber)
            } else {
                Text("YOLCULUK TAMAM")
                    .font(UzayLive.vt(13))
                    .foregroundColor(UzayLive.text)
                Text("ANDROMEDA'DASIN")
                    .font(UzayLive.vt(16))
                    .foregroundColor(UzayLive.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: 100, alignment: .trailing)
    }

    private func footerSmall(_ j: Int) -> some View {
        let k = UzayJourney.position(j).index
        return HStack(spacing: 4) {
            Text(verbatim: UzayJourney.stops[k].short)
                .foregroundColor(UzayLive.text)
            Spacer(minLength: 2)
            Text(verbatim: k < UzayJourney.last ? UzayJourney.readout(j) : "YOLCULUK TAMAM")
                .foregroundColor(UzayLive.amber)
        }
        .font(UzayLive.vt(13))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func footerMedium(_ j: Int) -> some View {
        let left = max(0, UzayJourney.stops[UzayJourney.last].hours * 3600 - j)
        let hours = Int((Double(left) / 3600).rounded(.up))
        return HStack(spacing: 4) {
            if let p = TodayText.percent(day) {
                Text(verbatim: "HEDEF \(p)")
            } else {
                Text(verbatim: "SERİ \(day.streak)")
            }
            Spacer(minLength: 2)
            if left > 0 {
                Text(verbatim: "ANDROMEDA'YA \(UzayJourney.hoursText(hours))")
            }
        }
        .font(UzayLive.vt(12))
        .foregroundColor(TodayUzayRoute.dim)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// Yolculuk bilgisi yoksa (uygulama henüz açılmadı): hedef çubuğu
    private var goalFallback: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let f = day.goalFraction, let goal = day.goal {
                TodaySegments(fraction: f, count: 12, on: UzayLive.digit, off: UzayLive.ghost)
                    .frame(height: 5)
                Text(verbatim: "HEDEF \(TodayText.hours(goal, upper: true))")
            } else {
                Text(verbatim: "SERİ \(day.streak)")
            }
        }
        .font(UzayLive.vt(13))
        .foregroundColor(UzayLive.text)
    }
}

// MARK: Kilit ekranı

struct TodayRectangular: View {
    let day: WidgetDay

    var body: some View {
        switch day.theme {
        case "os":
            osRect
        case "uzay":
            uzayRect
        default:
            arcadeRect
        }
    }

    private var arcadeRect: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("PLAYER 1")
                Spacer(minLength: 2)
                Text(verbatim: "SERİ \(day.streak)")
            }
            .font(.pixel(6))
            .opacity(0.75)
            LiveClockText(state: day.clockState, font: .pixel(15))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let f = day.goalFraction {
                TodaySegments(fraction: f, count: 12, on: .primary, off: .primary.opacity(0.25))
                    .frame(height: 5)
            } else if let n = day.examDays {
                Text(verbatim: TodayText.exam(n, upper: true))
                    .font(.pixel(6))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(AccessoryWidgetBackground().clipShape(RoundedRectangle(cornerRadius: 12)))
        .widgetAccentable()
    }

    private var osRect: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("CHRONIE.EXE")
                    .font(OSPal.text(13))
                    .foregroundColor(.black)
                Spacer(minLength: 0)
                Rectangle()
                    .stroke(Color.black, lineWidth: 1)
                    .frame(width: 7, height: 6)
            }
            .padding(.horizontal, 6)
            .frame(height: 14)
            .background(Color.white)
            HStack(spacing: 4) {
                LiveClockText(state: day.clockState, font: .lcd(24))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let p = TodayText.percent(day) {
                    Text(verbatim: p)
                        .font(OSPal.text(15))
                        .opacity(0.8)
                        .fixedSize()
                }
            }
            .padding(.horizontal, 7)
            .frame(maxHeight: .infinity)
        }
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .widgetAccentable()
    }

    private var uzayRect: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(day.running ? "MOTOR" : (day.paused ? "MOLADA" : "KAPALI"))
                Spacer(minLength: 2)
                if let j = day.journey, UzayJourney.position(j).index < UzayJourney.last {
                    Text(verbatim: UzayJourney.readout(j))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .font(UzayLive.vt(14))
            .opacity(0.85)
            LiveClockText(state: day.clockState, font: UzayLive.seg(24))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let j = day.journey {
                let f = UzayJourney.position(j).fraction
                GeometryReader { geo in
                    let x = max(0, geo.size.width - 14) * CGFloat(f)
                    ZStack(alignment: .leading) {
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: 4))
                            p.addLine(to: CGPoint(x: geo.size.width, y: 4))
                        }
                        .stroke(Color.primary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        Rectangle()
                            .fill(Color.primary)
                            .frame(width: x, height: 1.5)
                            .offset(y: 0.25)
                        PixelArt(sprite: .uzayShipBody, unit: 1, tint: .primary)
                            .frame(width: 15, height: 7)
                            .offset(x: x)
                    }
                }
                .frame(height: 8)
            } else if let f = day.goalFraction {
                TodaySegments(fraction: f, count: 12, on: .primary, off: .primary.opacity(0.25))
                    .frame(height: 5)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(AccessoryWidgetBackground().clipShape(RoundedRectangle(cornerRadius: 12)))
        .widgetAccentable()
    }
}

/// Halkanın ortasındaki saat:dakika. iOS 17'de çalışırken yalnızca simge (sistemin sayacı sığmaz).
struct TodayCircleClock: View {
    let day: WidgetDay
    let font: Font

    var body: some View {
        if day.running {
            if #available(iOS 18.0, *) {
                TodayHM(anchor: day.anchor, running: true, seconds: day.total, pad: false)
                    .font(font)
            } else {
                Image(systemName: "timer")
                    .font(.system(size: 15, weight: .semibold))
            }
        } else {
            Text(verbatim: TimeText.hmShort(day.total))
                .font(font)
        }
    }
}

/// Hedef halkası: çalışırken sistem saatiyle kendi kendine dolar
struct TodayGoalRing: View {
    let day: WidgetDay

    var body: some View {
        if let goal = day.goal {
            if day.running && day.total < goal {
                ProgressView(timerInterval: day.anchor...day.anchor.addingTimeInterval(TimeInterval(goal)),
                             countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
            } else {
                Gauge(value: Double(min(day.total, goal)), in: 0...Double(goal)) {
                    EmptyView()
                }
                .gaugeStyle(.accessoryCircularCapacity)
            }
        }
    }
}

struct TodayCircular: View {
    let day: WidgetDay

    var body: some View {
        Group {
            switch day.theme {
            case "os":
                VStack(spacing: 3) {
                    TodayCircleClock(day: day, font: .lcd(19))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if let f = day.goalFraction {
                        TodaySegments(fraction: f, count: 6, on: .primary, off: .clear, spacing: 1)
                            .frame(width: 41, height: 5)
                            .padding(1)
                            .overlay(Rectangle().strokeBorder(Color.primary, lineWidth: 1))
                    }
                }
                .padding(4)
                .frame(width: 64, height: 64)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.9), lineWidth: 1.5))
            case "uzay":
                ZStack {
                    AccessoryWidgetBackground()
                    TodayGoalRing(day: day)
                    VStack(spacing: 2) {
                        PixelArt(sprite: .uzayShipBody, unit: 1, tint: .primary)
                            .frame(width: 15, height: 7)
                        TodayCircleClock(day: day, font: UzayLive.seg(14))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .padding(8)
                }
            default:
                ZStack {
                    AccessoryWidgetBackground()
                    TodayGoalRing(day: day)
                    VStack(spacing: 4) {
                        Text("1UP")
                            .font(.pixel(6))
                            .opacity(0.75)
                        TodayCircleClock(day: day, font: .pixel(10))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .padding(8)
                }
            }
        }
        .widgetAccentable()
    }
}

struct TodayInline: View {
    let day: WidgetDay

    var body: some View {
        let prefix = day.theme == "uzay" ? "MOTOR" : (day.theme == "os" ? "Chronie" : "PLAYER 1")
        if day.running {
            Text(Image(systemName: "timer")) + Text(verbatim: " \(prefix) ")
                + Text(timerInterval: day.anchor...Date.distantFuture, countsDown: false)
        } else {
            Text(Image(systemName: "stopwatch")) + Text(verbatim: " \(prefix) \(TimeText.hmsShort(day.total))")
        }
    }
}
