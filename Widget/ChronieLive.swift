import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct ChronieLiveBundle: WidgetBundle {
    var body: some Widget {
        ChronieLiveActivity()
        ChronieTodayWidget()
    }
}

struct ChronieLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChronieAttributes.self) { context in
            if context.state.theme == "os" {
                OSLockCard(state: context.state)
                    .activityBackgroundTint(OSPal.wall)
                    .activitySystemActionForegroundColor(OSPal.navy)
            } else if context.state.theme == "uzay" {
                UzayLockCard(state: context.state)
                    .activityBackgroundTint(Color.black)
                    .activitySystemActionForegroundColor(UzayLive.text)
            } else {
                LockScreenCard(state: context.state)
                    .activityBackgroundTint(Color.black)
                    .activitySystemActionForegroundColor(Pal.yellow)
            }
        } dynamicIsland: { context in
            if context.state.theme == "os" {
                return Self.osIsland(context)
            }
            if context.state.theme == "uzay" {
                return Self.uzayIsland(context)
            }
            return Self.arcadeIsland(context)
        }
    }

    /// ARCADE: siyah üstünde sarı piksel yazılar
    static func arcadeIsland(_ context: ActivityViewContext<ChronieAttributes>) -> DynamicIsland {
        DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                PlayerTag()
                    .padding(.leading, 10)
                    .frame(maxHeight: .infinity, alignment: .center)
            }
            DynamicIslandExpandedRegion(.trailing) {
                StatusTag(running: context.state.running)
                    .padding(.trailing, 10)
                    .frame(maxHeight: .infinity, alignment: .center)
            }
            DynamicIslandExpandedRegion(.bottom) {
                TimerRow(state: context.state)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 4)
            }
        } compactLeading: {
            if context.state.running {
                PixelArt(sprite: .miniWatch, unit: 2)
            } else {
                PixelArt(sprite: .miniPause, unit: 2.5)
            }
        } compactTrailing: {
            CompactTime(state: context.state,
                        small: context.isStale || context.state.elapsed >= 36_000)
        } minimal: {
            if context.state.running {
                PixelArt(sprite: .miniWatch, unit: 1.5)
            } else {
                PixelArt(sprite: .miniPause, unit: 2)
            }
        }
        .keylineTint(Pal.yellow)
    }

    /// CHRONIE OS: Dynamic Island'ın zemini hep siyah; üstünde krem yazılar ve çalışırken yeşil ışık.
    /// Basılı tutunca kilit ekranındaki süre paneli ve düğme açılır.
    static func osIsland(_ context: ActivityViewContext<ChronieAttributes>) -> DynamicIsland {
        let state = context.state
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                HStack(spacing: 6) {
                    PixelArt(sprite: .osLogo, unit: 1.25)
                    Text(verbatim: "CHRONIE.EXE")
                        .font(.pixel(9))
                        .foregroundColor(OSPal.light)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.leading, 10)
                .frame(maxHeight: .infinity, alignment: .center)
            }
            DynamicIslandExpandedRegion(.trailing) {
                OSLiveStatus(running: state.running, size: 22)
                    .padding(.trailing, 10)
                    .frame(maxHeight: .infinity, alignment: .center)
            }
            DynamicIslandExpandedRegion(.bottom) {
                OSLiveTimerRow(state: state, height: 58)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
            }
        } compactLeading: {
            OSIslandMark(running: state.running)
        } compactTrailing: {
            OSCompactTime(state: state, small: context.isStale || state.elapsed >= 36_000)
        } minimal: {
            OSIslandMark(running: state.running)
        }
        .keylineTint(OSPal.wall)
    }
}

// MARK: - Kilit ekranı kartı

struct LockScreenCard: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PlayerTag()
                Spacer(minLength: 8)
                StatusTag(running: state.running)
            }
            .frame(height: 16)
            TimerRow(state: state)
            if let name = state.target, let left = state.remaining, left > 0 {
                RivalLiveLine(state: state, name: name, left: left)
            }
        }
        .padding(14)
        .background(alignment: .topLeading) {
            CardStars()
        }
        .overlay(
            ScanLines()
                .fill(Color.white.opacity(0.035))
                .allowsHitTesting(false)
        )
    }
}

/// RAKİP SATIRI (1.4): sıradaki hedefe geri sayım. Çalışırken kendi kendine azalır.
struct RivalLiveLine: View {
    let state: ChronieAttributes.ContentState
    let name: String
    let left: Int

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: "SIRADAKİ: \(name)")
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 4)
            if state.running {
                let end = state.timerStart.addingTimeInterval(TimeInterval(state.elapsed + left))
                Text(timerInterval: Date()...max(Date(), end), countsDown: true)
                    .foregroundColor(Pal.yellow)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 92, alignment: .trailing)
            } else {
                Text(verbatim: TimeText.hmsShort(left))
                    .foregroundColor(Pal.yellow)
            }
        }
        .font(.pixel(8))
    }
}

struct PlayerTag: View {
    var body: some View {
        HStack(spacing: 8) {
            PixelArt(sprite: .miniWatch, unit: 1.5)
            Text("PLAYER 1")
                .font(.pixel(8))
                .foregroundColor(Pal.cyan)
                .fixedSize()
        }
    }
}

struct StatusTag: View {
    let running: Bool

    var body: some View {
        Text(running ? "ÇALIŞIYOR" : "MOLA")
            .font(.pixel(8))
            .foregroundColor(running ? Pal.green : Pal.yellow)
            .fixedSize()
    }
}

/// Büyük sayaç + tek düğme (çalışıyorsa PAUSE, moladaysa START).
struct TimerRow: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            LiveTimer(state: state, size: 24, shadow: 3)
                .frame(maxWidth: .infinity, alignment: .leading)
            // Düz düğme: simge her zaman gerçek durumu gösterir ve gördüğün komutu gönderir.
            // (Toggle, Face ID beklerken simgeyi önceden çeviriyordu; onay iptal edilince ters kalıyordu.)
            Button(intent: ToggleTimerIntent(value: !state.running)) {
                PixelArt(sprite: state.running ? .c2YPause : .c2GPlay, unit: 2)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.running ? "Duraklat" : "Devam et")
        }
    }
}

/// Saat biçimleri her dilde ":" ile ve Latin rakamlarla yazılsın.
private let clockLocale = Locale(identifier: "en_US_POSIX")

/// 00:12:40. Çalışırken sistem saatiyle kendi kendine ilerler; moladayken sabit durur.
/// Saat hanesi bir saatin altında da görünür (iOS'un kronometre biçimi bunu göstermiyordu).
struct LiveClockText: View {
    let state: ChronieAttributes.ContentState
    let font: Font

    var body: some View {
        if state.running {
            if #available(iOS 18.0, *) {
                Text(.durationOffset(to: state.timerStart),
                     format: Duration.TimeFormatStyle(pattern: .hourMinuteSecond(padHourToLength: 2,
                                                                                 fractionalSecondsLength: 0,
                                                                                 roundFractionalSeconds: .down),
                                                      locale: clockLocale))
                    .font(font)
            } else {
                Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
                    .font(font)
            }
        } else {
            Text(TimeText.hms(state.elapsed))
                .font(font)
        }
    }
}

/// Kilit ekranındaki büyük sayaç (kırmızı piksel gölgeli).
struct LiveTimer: View {
    let state: ChronieAttributes.ContentState
    let size: CGFloat
    let shadow: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            LiveClockText(state: state, font: .pixel(size))
                .foregroundColor(Pal.red)
                .offset(x: shadow, y: shadow)
            LiveClockText(state: state, font: .pixel(size))
                .foregroundColor(Pal.yellow)
        }
        .multilineTextAlignment(.leading)
        .lineLimit(1)
    }
}

/// Dynamic Island'ın sağ tarafı: ilk tasarımdaki gibi 3x5 piksel rakamlarla saat:dakika (2:12).
/// Bir piksel 3 nokta (15 pt yazı). 10 saati geçince "10:12" sığsın diye bir piksel 8/3 noktaya iner.
struct CompactTime: View {
    let state: ChronieAttributes.ContentState
    /// 10 saat ve üstü (ya da canlı etkinlik o ana vardığı için "eskimiş" sayıldı)
    let small: Bool

    var body: some View {
        Group {
            if state.running {
                if #available(iOS 18.0, *) {
                    Text(.durationOffset(to: state.timerStart),
                         format: Duration.TimeFormatStyle(pattern: .hourMinute(padHourToLength: 1, roundSeconds: .down),
                                                          locale: clockLocale))
                } else {
                    Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
                        .font(.mini(25.0 / 3.0))
                }
            } else {
                Text(TimeText.hmShort(state.elapsed))
            }
        }
        .font(.mini(small ? 40.0 / 3.0 : 15))
        .foregroundColor(state.running ? Pal.yellow : Pal.yellowDim)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .frame(width: 52, alignment: .trailing)
    }
}

/// Kartın sağındaki birkaç yıldız (tasarımdaki konumlar).
struct CardStars: View {
    private static let stars: [(CGFloat, CGFloat, UInt32)] = [
        (196, 22, 0x8c8ca8), (238, 50, 0xffffff), (276, 74, 0x23d5ff),
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<Self.stars.count, id: \.self) { i in
                Rectangle()
                    .fill(Color(rgb: Self.stars[i].2))
                    .frame(width: 2, height: 2)
                    .offset(x: Self.stars[i].0, y: Self.stars[i].1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

// MARK: - CHRONIE OS

/// Hardal sarısı (uygulamadaki OSPal.mustard)
private let osMustard = Color(rgb: 0xe8b13b)
/// Siyah üstünde sönük krem (moladaki süre)
private let osCreamDim = Color(rgb: 0xa39b88)

/// Kilit ekranı: krem masaüstünde küçük CHRONIE.EXE penceresi; başlıkta durum ışığı,
/// altta süre paneli ve tek düğme (çalışırken Duraklat, moladayken Devam).
struct OSLockCard: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        VStack(spacing: 0) {
            OSLiveTitleBar(running: state.running)
            OSLiveTimerRow(state: state, height: 56)
                .padding(7)
            if let name = state.target, let left = state.remaining, left > 0 {
                HStack(spacing: 6) {
                    Text(verbatim: "Sıradaki: \(name)")
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    if state.running {
                        let end = state.timerStart.addingTimeInterval(TimeInterval(state.elapsed + left))
                        Text(timerInterval: Date()...max(Date(), end), countsDown: true)
                            .foregroundColor(OSPal.navy)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 92, alignment: .trailing)
                    } else {
                        Text(verbatim: TimeText.hmsShort(left))
                            .foregroundColor(OSPal.navy)
                    }
                }
                .font(OSPal.text(22))
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }
        }
        .padding(3)
        .background(OSPal.face)
        .osRaised()
        .background(OSDitherShadow().fill(OSPal.shade))
        .padding(.top, 12)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(OSWallDots().fill(OSPal.wallDot))
        .background(OSPal.wall)
    }
}

struct OSLiveTitleBar: View {
    let running: Bool

    var body: some View {
        HStack(spacing: 6) {
            PixelArt(sprite: .osLogo, unit: 1)
            Text(verbatim: "CHRONIE.EXE")
                .font(.pixel(9))
                .foregroundColor(OSPal.light)
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 4)
            OSLiveStatus(running: running, size: 21)
        }
        .padding(.leading, 3)
        .padding(.trailing, 8)
        .frame(height: 22)
        .background(OSPal.navy)
    }
}

/// Yeşil ışık + "Çalışıyor" ya da sönük ışık + "Molada"
struct OSLiveStatus: View {
    let running: Bool
    let size: CGFloat

    var body: some View {
        HStack(spacing: 7) {
            PixelArt(sprite: running ? .osLedOn : .osLedOff, unit: 1.5)
            Text(running ? "Çalışıyor" : "Molada")
                .font(OSPal.text(size))
                .foregroundColor(OSPal.light)
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Çökük kâğıt panelde büyük süre + kabarık düğme
struct OSLiveTimerRow: View {
    let state: ChronieAttributes.ContentState
    let height: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            LiveClockText(state: state, font: .lcd(39))
                .foregroundColor(OSPal.ink)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(OSPal.paper)
                .osSunken()
            // Düz düğme: her zaman gerçek durumu gösterir ve gördüğün komutu gönderir (ARCADE'deki gibi).
            Button(intent: ToggleTimerIntent(value: !state.running)) {
                VStack(spacing: 4) {
                    PixelArt(sprite: state.running ? .osPause : .osPlay, unit: 2.5)
                    Text(state.running ? "Duraklat" : "Devam")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(width: 96, height: height)
                .background(OSPal.face)
                .osRaised()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.running ? "Duraklat" : "Devam et")
        }
    }
}

/// Dynamic Island'ın sol tarafı: çalışırken yeşil ışık, moladayken sarı mola işareti
struct OSIslandMark: View {
    let running: Bool

    var body: some View {
        if running {
            PixelArt(sprite: .osLedOn, unit: 2)
                .accessibilityLabel("Çalışıyor")
        } else {
            PixelArt(sprite: .osPause, unit: 2, tint: osMustard)
                .accessibilityLabel("Molada")
        }
    }
}

/// Dynamic Island'ın sağ tarafı: CHRONIE OS rakamlarıyla saat:dakika (0:47).
/// 10 saati geçince "10:12" sığsın diye rakamlar biraz küçülür.
struct OSCompactTime: View {
    let state: ChronieAttributes.ContentState
    let small: Bool

    var body: some View {
        Group {
            if state.running {
                if #available(iOS 18.0, *) {
                    Text(.durationOffset(to: state.timerStart),
                         format: Duration.TimeFormatStyle(pattern: .hourMinute(padHourToLength: 1, roundSeconds: .down),
                                                          locale: clockLocale))
                        .font(.lcd(small ? 16 : 18))
                } else {
                    Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
                        .font(.lcd(13.5))
                }
            } else {
                Text(TimeText.hmShort(state.elapsed))
                    .font(.lcd(small ? 16 : 18))
            }
        }
        .foregroundColor(state.running ? OSPal.wall : osCreamDim)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .frame(width: 56, alignment: .trailing)
    }
}
