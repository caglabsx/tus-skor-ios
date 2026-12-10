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
            Button(intent: ToggleTimerIntent()) {
                PixelArt(sprite: state.running ? .c2YPause : .c2GPlay, unit: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.running ? "Duraklat" : "Devam et")
        }
    }
}

/// Çalışırken sistem saatiyle kendi kendine ilerleyen sayaç; moladayken sabit süre.
struct LiveTimer: View {
    let state: ChronieAttributes.ContentState
    let size: CGFloat
    let shadow: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            timerText
                .foregroundColor(Pal.red)
                .offset(x: shadow, y: shadow)
            timerText
                .foregroundColor(Pal.yellow)
        }
    }

    @ViewBuilder
    private var timerText: some View {
        if state.running {
            Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
                .font(.pixel(size))
                .multilineTextAlignment(.leading)
        } else {
            Text(TimeText.hmsShort(state.elapsed))
                .font(.pixel(size))
        }
    }
}

/// Dynamic Island'ın sağ tarafı: 3x5 piksel rakamlarla saat:dakika.
struct CompactTime: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        Group {
            if state.running {
                if #available(iOS 18.0, *) {
                    Text(.currentDate,
                         format: SystemFormatStyle.Stopwatch(startingAt: state.timerStart,
                                                             showsHours: true,
                                                             maxFieldCount: 2,
                                                             maxPrecision: .seconds(1)))
                        .font(.mini(15))
                } else {
                    Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
                        .font(.mini(10))
                }
            } else {
                Text(TimeText.hmShort(state.elapsed))
                    .font(.mini(15))
            }
        }
        .foregroundColor(state.running ? Pal.yellow : Pal.yellowDim)
        .multilineTextAlignment(.trailing)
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
