import AppIntents
import SwiftUI
import WidgetKit

// ANA EKRAN WİDGET'I (1.4): bugünkü süre, hedef çubuğu, seri, sınava kalan gün ve (orta boyda) SIRADAKİ
// satırı ile başlat/mola düğmesi. Görünüş uygulamada seçili temaya uyar (ARCADE, CHRONIE OS, UZAY).
// Kilit ekranında: satır (süre + hedef çubuğu), halka ve saatin üstündeki tek satır.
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
                    .containerBackground(for: .widget) { OSPal.face }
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

    /// Düğmenin yazısı: çalışıyorsa mola, moladaysa devam, hiç başlamadıysa başlat
    static func button(_ day: WidgetDay, upper: Bool) -> String {
        let text = day.running ? "Mola" : (day.paused ? "Devam" : "Başlat")
        return upper ? text.uppercased(with: Locale(identifier: "tr_TR")) : text
    }
}

/// Hedef çubuğu. Kronometre çalışırken sistem saatiyle kendi kendine dolar.
struct TodayGoalBar: View {
    let day: WidgetDay
    let tint: Color

    var body: some View {
        if let goal = day.goal {
            if day.running && day.total < goal {
                ProgressView(timerInterval: day.anchor...day.anchor.addingTimeInterval(TimeInterval(goal)),
                             countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.linear)
                .tint(tint)
            } else {
                ProgressView(value: Double(min(day.total, goal)), total: Double(goal))
                    .progressViewStyle(.linear)
                    .tint(tint)
            }
        }
    }
}

/// SIRADAKİ basamağa kalan süre: çalışırken geri sayar
struct TodayLeftText: View {
    let day: WidgetDay
    let left: Int

    var body: some View {
        if day.running {
            let end = day.date.addingTimeInterval(TimeInterval(left))
            Text(timerInterval: day.date...max(day.date, end), countsDown: true)
        } else {
            Text(verbatim: TimeText.hmsShort(left))
        }
    }
}

// MARK: ARCADE

struct TodayArcadeBackdrop: View {
    var body: some View {
        ZStack {
            Color.black
            ScanLines()
                .fill(Color.white.opacity(0.035))
        }
    }
}

struct TodayArcade: View {
    let day: WidgetDay
    let medium: Bool

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: medium ? 8 : 7) {
                HStack(spacing: 4) {
                    Text("BUGÜN")
                        .foregroundColor(Pal.grey)
                    Spacer(minLength: 2)
                    if day.running {
                        Text("ÇALIŞIYOR")
                            .foregroundColor(Pal.green)
                    } else if day.paused {
                        Text("MOLA")
                            .foregroundColor(Pal.yellow)
                    }
                }
                .font(.pixel(medium ? 7 : 6))
                .lineLimit(1)
                LiveTimer(state: day.clockState, size: medium ? 22 : 15, shadow: medium ? 3 : 2)
                if let goal = day.goal {
                    VStack(alignment: .leading, spacing: 4) {
                        TodayGoalBar(day: day, tint: Pal.yellow)
                        Text(verbatim: "HEDEF \(TodayText.hours(goal, upper: true))")
                            .font(.pixel(6))
                            .foregroundColor(Pal.yellowDim)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if medium, let next = day.next, let left = day.nextLeft {
                    RivalLiveLine(state: day.clockState, name: next.name, left: left)
                }
                HStack(spacing: 4) {
                    Text(verbatim: "SERİ \(day.streak)")
                        .foregroundColor(Pal.cyan)
                    Spacer(minLength: 2)
                    if let n = day.examDays {
                        Text(verbatim: TodayText.exam(n, upper: true))
                            .foregroundColor(Pal.red)
                    }
                }
                .font(.pixel(6))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            if medium {
                Button(intent: ToggleTimerIntent(value: !day.running)) {
                    VStack(spacing: 8) {
                        PixelArt(sprite: day.running ? .c2YPause : .c2GPlay, unit: 2.4)
                        Text(verbatim: TodayText.button(day, upper: true))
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
                .accessibilityLabel(TodayText.button(day, upper: false))
            }
        }
        .padding(medium ? 14 : 12)
    }
}

// MARK: CHRONIE OS

struct TodayOS: View {
    let day: WidgetDay
    let medium: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                PixelArt(sprite: day.running ? .osLedOn : .osLedOff, unit: 1.2)
                Text("Chronie")
                    .font(OSPal.text(16))
                    .foregroundColor(OSPal.light)
                Spacer(minLength: 2)
                if day.running || day.paused {
                    Text(day.running ? "Çalışıyor" : "Molada")
                        .font(OSPal.text(14))
                        .foregroundColor(OSPal.light.opacity(0.85))
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(OSPal.navy)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Bugün")
                        .font(OSPal.text(15))
                        .foregroundColor(OSPal.label)
                    LiveClockText(state: day.clockState, font: .lcd(medium ? 30 : 25))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: medium ? 40 : 34)
                        .background(OSPal.paper)
                        .osSunken()
                    if let goal = day.goal {
                        TodayGoalBar(day: day, tint: OSPal.navy)
                        Text(verbatim: "Hedef \(TodayText.hours(goal, upper: false))")
                            .font(OSPal.text(14))
                            .foregroundColor(OSPal.label)
                    }
                    Spacer(minLength: 0)
                    if medium, let next = day.next, let left = day.nextLeft {
                        HStack(spacing: 4) {
                            Text(verbatim: "Sıradaki: \(next.title)")
                                .foregroundColor(OSPal.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Spacer(minLength: 2)
                            TodayLeftText(day: day, left: left)
                                .foregroundColor(OSPal.navy)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 64, alignment: .trailing)
                        }
                        .font(OSPal.text(15))
                    }
                    Text(verbatim: osInfo)
                        .font(OSPal.text(14))
                        .foregroundColor(OSPal.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                if medium {
                    Button(intent: ToggleTimerIntent(value: !day.running)) {
                        VStack(spacing: 6) {
                            PixelArt(sprite: day.running ? .osPause : .osPlay, unit: 3)
                            Text(verbatim: TodayText.button(day, upper: false))
                                .font(OSPal.text(18))
                                .foregroundColor(OSPal.ink)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .frame(width: 78)
                        .frame(maxHeight: .infinity)
                        .background(OSPal.face)
                        .osRaised()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(TodayText.button(day, upper: false))
                }
            }
            .padding(10)
        }
    }

    private var osInfo: String {
        var parts = ["Seri \(day.streak) gün"]
        if let n = day.examDays {
            parts.append(TodayText.exam(n, upper: false))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: UZAY

struct TodayUzayBackdrop: View {
    var body: some View {
        ZStack {
            Color(rgb: 0x030d05)
            RadialGradient(colors: [UzayLive.glow.opacity(0.10), .clear], center: .center, startRadius: 4, endRadius: 170)
            ScanLines()
                .fill(Color.black.opacity(0.35))
        }
    }
}

struct TodayUzay: View {
    let day: WidgetDay
    let medium: Bool

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text("BUGÜN")
                        .foregroundColor(UzayLive.text)
                    Spacer(minLength: 2)
                    if day.running {
                        Text("ÇALIŞIYOR")
                            .foregroundColor(UzayLive.bright)
                    } else if day.paused {
                        Text("MOLA")
                            .foregroundColor(UzayLive.amber)
                    }
                }
                .font(UzayLive.vt(medium ? 17 : 15))
                .lineLimit(1)
                LiveClockText(state: day.clockState, font: UzayLive.seg(medium ? 34 : 25))
                    .foregroundColor(day.running ? UzayLive.digit : UzayLive.digitPaused)
                    .shadow(color: UzayLive.glow.opacity(0.7), radius: 5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let goal = day.goal {
                    TodayGoalBar(day: day, tint: UzayLive.glow)
                    Text(verbatim: "HEDEF \(TodayText.hours(goal, upper: true))")
                        .font(UzayLive.vt(14))
                        .foregroundColor(UzayLive.text)
                }
                Spacer(minLength: 0)
                if medium, let next = day.next, let left = day.nextLeft {
                    HStack(spacing: 4) {
                        Text(verbatim: "SIRADAKİ: \(next.name)")
                            .foregroundColor(UzayLive.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 2)
                        TodayLeftText(day: day, left: left)
                            .foregroundColor(UzayLive.amber)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 64, alignment: .trailing)
                    }
                    .font(UzayLive.vt(16))
                }
                HStack(spacing: 4) {
                    Text(verbatim: "SERİ \(day.streak)")
                        .foregroundColor(UzayLive.text)
                    Spacer(minLength: 2)
                    if let n = day.examDays {
                        Text(verbatim: TodayText.exam(n, upper: true))
                            .foregroundColor(UzayLive.amber)
                    }
                }
                .font(UzayLive.vt(14))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            if medium {
                Button(intent: ToggleTimerIntent(value: !day.running)) {
                    VStack(spacing: 6) {
                        Image(systemName: day.running ? "pause.fill" : "play.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(UzayLive.bright)
                            .shadow(color: UzayLive.glow.opacity(0.8), radius: 4)
                        Text(verbatim: TodayText.button(day, upper: true))
                            .font(UzayLive.vt(16))
                            .foregroundColor(UzayLive.text)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .frame(width: 70)
                    .frame(maxHeight: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(UzayLive.glow.opacity(0.7), lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(TodayText.button(day, upper: false))
            }
        }
        .padding(medium ? 14 : 12)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(UzayLive.ghost, lineWidth: 2)
                .padding(4)
        )
    }
}

// MARK: Kilit ekranı

struct TodayRectangular: View {
    let day: WidgetDay

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: day.running ? "timer" : "stopwatch")
                Text(day.running ? "Bugün · çalışıyor" : "Bugün")
            }
            .font(.caption2.weight(.semibold))
            .widgetAccentable()
            LiveClockText(state: day.clockState, font: .system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if day.goal != nil {
                TodayGoalBar(day: day, tint: .primary)
            } else if let n = day.examDays {
                Text(verbatim: TodayText.exam(n, upper: false))
                    .font(.caption2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TodayCircular: View {
    let day: WidgetDay

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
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
            if day.running {
                // Çalışırken süre halkada ilerler; ortadaki yazı donup kalmasın diye yalnızca simge
                Image(systemName: "timer")
                    .font(.system(size: 18, weight: .semibold))
            } else {
                VStack(spacing: 0) {
                    Image(systemName: "stopwatch")
                        .font(.system(size: 11, weight: .semibold))
                    Text(verbatim: TimeText.hmShort(day.total))
                        .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(6)
            }
        }
        .widgetAccentable()
    }
}

struct TodayInline: View {
    let day: WidgetDay

    var body: some View {
        if day.running {
            Text(Image(systemName: "timer")) + Text(" Bugün ")
                + Text(timerInterval: day.anchor...Date.distantFuture, countsDown: false)
        } else {
            Text(Image(systemName: "stopwatch")) + Text(" Bugün \(TimeText.hmsShort(day.total))")
        }
    }
}
