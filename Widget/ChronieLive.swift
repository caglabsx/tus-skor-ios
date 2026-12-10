import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct ChronieLiveBundle: WidgetBundle {
    var body: some Widget {
        ChronieLiveActivity()
    }
}

struct ChronieLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChronieAttributes.self) { context in
            LockScreenCard(state: context.state)
                .activityBackgroundTint(Color.black)
                .activitySystemActionForegroundColor(Pal.yellow)
        } dynamicIsland: { context in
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
                CompactTime(state: context.state)
            } minimal: {
                if context.state.running {
                    PixelArt(sprite: .miniWatch, unit: 1.5)
                } else {
                    PixelArt(sprite: .miniPause, unit: 2)
                }
            }
            .keylineTint(Pal.yellow)
        }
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
            // Toggle: iOS düğmenin görünümünü dokunulduğu anda değiştirir, uygulama arkadan yetişir.
            Toggle(isOn: state.running, intent: ToggleTimerIntent(value: !state.running)) {
                Text(state.running ? "Duraklat" : "Devam et")
            }
            .toggleStyle(PlayPauseToggleStyle())
        }
    }
}

struct PlayPauseToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            PixelArt(sprite: configuration.isOn ? .c2YPause : .c2GPlay, unit: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(configuration.isOn ? "Duraklat" : "Devam et")
    }
}

/// Saat:dakika:saniye. Çalışırken sistem saatiyle kendi kendine ilerler; moladayken sabit durur.
struct LiveClockText: View {
    let state: ChronieAttributes.ContentState
    let font: Font

    var body: some View {
        if state.running {
            if #available(iOS 18.0, *) {
                Text(.currentDate,
                     format: SystemFormatStyle.Stopwatch(startingAt: state.timerStart,
                                                         showsHours: true,
                                                         maxFieldCount: 3,
                                                         maxPrecision: .seconds(1)))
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

/// Dynamic Island'ın sağ tarafı: 3x5 piksel rakamlarla 00:12:40.
/// Bir piksel 5/3 nokta: 3x ekranda tam 5 piksele denk gelir, genişlik ~47 nokta (sınır ~52).
struct CompactTime: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        LiveClockText(state: state, font: .mini(25.0 / 3.0))
            .foregroundColor(state.running ? Pal.yellow : Pal.yellowDim)
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .frame(maxWidth: 52, alignment: .trailing)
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
