import SwiftUI

/// Tasarımdaki piksel birimi: kronometre rakamlarındaki bir piksel (38 / 8).
private let unitU: CGFloat = 4.75

struct StopwatchScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(ExamDate.key) private var exam = ""
    let onOpen: (AppTab) -> Void
    let onSettings: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            screen(now: context.date)
        }
        .overlayPreferenceValue(HudBoundsKey.self) { hud in
            // Ayarlar: sağ üstte atari kolu, BUGÜN / HI-SCORE satırının tam dikey ortasında
            GeometryReader { proxy in
                if let hud {
                    settingsButton
                        .position(x: proxy.size.width - 10, y: proxy[hud].midY)
                }
            }
        }
    }

    private var settingsButton: some View {
        Button(action: onSettings) {
            PixelArt(sprite: .joystick, unit: 2)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ayarlar")
    }

    private func screen(now: Date) -> some View {
        let phase = engine.phase
        return VStack(spacing: 18) {
            HStack(alignment: .top, spacing: 56) {
                HudItem(label: "BUGÜN", value: TimeText.hm(engine.todayTotal(at: now))) { onOpen(.takvim) }
                HudItem(label: "HI-SCORE", value: TimeText.hm(engine.hiScore(at: now))) { onOpen(.rekor) }
            }
            .anchorPreference(key: HudBoundsKey.self, value: .bounds) { $0 }
            if let line = ExamDate.line(exam.isEmpty ? nil : exam, now: now) {
                Text(verbatim: line)
                    .font(.pixel(9))
                    .foregroundColor(Pal.red)
                    .accessibilityLabel(line)
            }
            VStack(spacing: 24) {
                Text("PLAYER 1")
                    .font(.pixel(10))
                    .foregroundColor(Pal.cyan)
                ShadowText(text: TimeText.hms(engine.activeSeconds(at: now)), size: 38,
                           color: Pal.yellow, shadow: Pal.red, offset: 4)
                StatusLine(phase: phase, breakSeconds: engine.breakSeconds(at: now))
                    .overlay(alignment: .top) {
                        RivalLine(now: now)
                            .offset(y: 30)
                    }
            }
            .frame(maxHeight: .infinity)
            ControlButtons(phase: phase, engine: engine)
                .padding(.bottom, 16)
        }
    }
}

/// Üstteki BUGÜN / HI-SCORE satırının yeri (atari kolunu ona göre ortalamak için)
private struct HudBoundsKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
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
    /// MOLA SAYACI: molanın süresi
    var breakSeconds: Int? = nil

    var body: some View {
        switch phase {
        case .running:
            Text("ÇALIŞIYOR").font(.pixel(11)).foregroundColor(Pal.green)
        case .paused:
            Text(verbatim: breakSeconds.map { "MOLA " + TimeText.ms($0) } ?? "MOLA")
                .font(.pixel(11))
                .foregroundColor(Pal.yellow)
                .accessibilityLabel(breakSeconds.map { "Mola, \(TimeText.spoken($0))" } ?? "Mola")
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
                Button { engine.pause(); Feedback.shared.fire(.pause) } label: { EmptyView() }
                    .buttonStyle(PixelButtonStyle(up: .c2YPause, down: .c2YPauseDown, label: "PAUSE", color: Pal.yellow))
                    .accessibilityLabel("Duraklat")
            } else {
                Button { engine.start(); Feedback.shared.fire(.start) } label: { EmptyView() }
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
                Button { engine.stop(); Feedback.shared.fire(.stop) } label: { EmptyView() }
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
