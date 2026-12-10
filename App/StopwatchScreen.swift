import SwiftUI

/// Tasarımdaki piksel birimi: kronometre rakamlarındaki bir piksel (38 / 8).
private let unitU: CGFloat = 4.75

struct StopwatchScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onOpen: (AppTab) -> Void
    let onSettings: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            screen(now: context.date)
        }
        .overlay(alignment: .topTrailing) {
            // Ayarlar: sağ üstte atari kolu
            Button(action: onSettings) {
                PixelArt(sprite: .joystick, unit: 2)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ayarlar")
            .offset(x: 12, y: -11)
        }
    }

    private func screen(now: Date) -> some View {
        let phase = engine.phase
        return VStack(spacing: 18) {
            HStack(alignment: .top, spacing: 56) {
                HudItem(label: "BUGÜN", value: TimeText.hm(engine.todayTotal(at: now))) { onOpen(.takvim) }
                HudItem(label: "HI-SCORE", value: TimeText.hm(engine.hiScore(at: now))) { onOpen(.rekor) }
            }
            VStack(spacing: 24) {
                Text("PLAYER 1")
                    .font(.pixel(10))
                    .foregroundColor(Pal.cyan)
                ShadowText(text: TimeText.hms(engine.activeSeconds(at: now)), size: 38,
                           color: Pal.yellow, shadow: Pal.red, offset: 4)
                StatusLine(phase: phase)
            }
            .frame(maxHeight: .infinity)
            ControlButtons(phase: phase, engine: engine)
                .padding(.bottom, 16)
        }
    }
}

struct HudItem: View {
    let label: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                        .fixedSize()
                    PixelArt(sprite: .chevron, unit: 1, tint: Pal.red)
                }
                .padding(.leading, 9)
                Text(value)
                    .font(.pixel(14))
                    .foregroundColor(.white)
                    .fixedSize()
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label) \(value)")
    }
}

struct StatusLine: View {
    let phase: TimerPhase

    var body: some View {
        switch phase {
        case .running:
            Text("ÇALIŞIYOR").font(.pixel(11)).foregroundColor(Pal.green)
        case .paused:
            Text("MOLA").font(.pixel(11)).foregroundColor(Pal.yellow)
        case .idle:
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                Text("PRESS START")
                    .font(.pixel(11))
                    .foregroundColor(Pal.cyan)
                    .opacity(Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0)
            }
        }
    }
}

struct ControlButtons: View {
    let phase: TimerPhase
    let engine: StopwatchEngine

    var body: some View {
        HStack(alignment: .bottom, spacing: 44) {
            if phase == .running {
                Button { engine.pause() } label: { EmptyView() }
                    .buttonStyle(PixelButtonStyle(up: .c2YPause, down: .c2YPauseDown, label: "PAUSE", color: Pal.yellow))
                    .accessibilityLabel("Duraklat")
            } else {
                Button { engine.start() } label: { EmptyView() }
                    .buttonStyle(PixelButtonStyle(up: .c2GPlay, down: .c2GPlayDown, label: "START", color: Pal.startLabel))
                    .accessibilityLabel("Başlat")
            }
            if phase == .idle {
                VStack(spacing: 14) {
                    PixelArt(sprite: .c2RsStop, unit: unitU)
                    Text("STOP").font(.pixel(10)).foregroundColor(Pal.stopDim)
                }
                .accessibilityHidden(true)
            } else {
                Button { engine.stop() } label: { EmptyView() }
                    .buttonStyle(PixelButtonStyle(up: .c2RStop, down: .c2RStopDown, label: "STOP", color: Pal.stopLabel))
                    .accessibilityLabel("Bitir")
            }
        }
    }
}

/// Basılınca gölgesiz "basılı" çizime geçen piksel düğme.
struct PixelButtonStyle: ButtonStyle {
    let up: Sprite
    let down: Sprite
    let label: String
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 14) {
            PixelArt(sprite: configuration.isPressed ? down : up, unit: unitU)
            Text(label)
                .font(.pixel(10))
                .foregroundColor(color)
        }
        .contentShape(Rectangle())
    }
}
