import SwiftUI

/// Gün sayfasından açılan pencereler
enum DayDialog: Identifiable {
    case edit(StudySession)
    case add(String)
    case delete(StudySession)

    var id: String {
        switch self {
        case .edit(let s): return "edit-" + s.id
        case .add(let key): return "add-" + key
        case .delete(let s): return "delete-" + s.id
        }
    }
}

/// Kararan arka plan ve sarı çerçeveli, kırmızı sert gölgeli pencere. Boşluğa dokununca kapanır.
struct DialogLayer<Content: View>: View {
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .accessibilityLabel("Kapat")
                .accessibilityAddTraits(.isButton)
            content()
                .frame(maxWidth: .infinity)
                .padding(EdgeInsets(top: 28, leading: 22, bottom: 24, trailing: 22))
                .background(Pal.boxBG)
                .overlay(Rectangle().strokeBorder(Pal.yellow, lineWidth: 4))
                .background(Rectangle().fill(Pal.red).offset(x: 8, y: 8))
                .padding(.leading, 20)
                .padding(.trailing, 28)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
    }
}

/// Pencere başlığının altındaki tarih ve kayıt satırı
struct DialogHead: View {
    let title: String
    let titleSize: CGFloat
    let dayKey: String
    let manual: Bool
    let line: String
    var duration: String? = nil

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: title, size: titleSize, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: DayFormat.long(dayKey))
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                HStack(spacing: 10) {
                    SessionIcon(manual: manual)
                    Text(verbatim: line)
                        .font(.pixel(10))
                        .foregroundColor(.white)
                        .fixedSize()
                    if let duration = duration {
                        Text(verbatim: duration)
                            .font(.pixel(10))
                            .foregroundColor(Pal.yellow)
                            .fixedSize()
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// SÜREYİ DÜZELT ve SÜRE EKLE: saat ve dakika +/- ile seçilir; 00:00 iken kaydedilemez.
struct DurationDialog: View {
    enum Mode {
        case edit(StudySession)
        case add(String)
    }

    @EnvironmentObject var engine: StopwatchEngine
    let mode: Mode
    let onClose: () -> Void
    @State var h: Int
    @State var m: Int
    let h0: Int
    let m0: Int

    init(mode: Mode, onClose: @escaping () -> Void) {
        self.mode = mode
        self.onClose = onClose
        var hh = 0
        var mm = 0
        if case .edit(let s) = mode {
            hh = min(23, s.dur / 3600)
            mm = (s.dur % 3600) / 60
        }
        h0 = hh
        m0 = mm
        _h = State(initialValue: hh)
        _m = State(initialValue: mm)
    }

    var body: some View {
        VStack(spacing: 16) {
            switch mode {
            case .edit(let s):
                DialogHead(title: "SÜREYİ DÜZELT", titleSize: 16, dayKey: s.day, manual: s.k == "man",
                           line: DayFormat.sessionLabel(s))
            case .add(let key):
                DialogHead(title: "SÜRE EKLE", titleSize: 16, dayKey: key, manual: true, line: "ELLE EKLENEN")
            }
            HStack(alignment: .top, spacing: 56) {
                SpinnerColumn(value: h, label: "SAAT", name: "Saati",
                              onUp: { h = min(23, h + 1) }, onDown: { h = max(0, h - 1) })
                SpinnerColumn(value: m, label: "DAKİKA", name: "Dakikayı",
                              onUp: { m = (m + 1) % 60 }, onDown: { m = (m + 59) % 60 })
            }
            .padding(.vertical, 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button(primaryTitle, action: save)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .disabled(h == 0 && m == 0)
            }
        }
    }

    private var primaryTitle: String {
        if case .edit = mode { return "KAYDET" }
        return "EKLE"
    }

    private func save() {
        let seconds = h * 3600 + m * 60
        guard seconds > 0 else { return }
        switch mode {
        case .edit(let s):
            // Değiştirilmediyse saniyeler korunur
            if h != h0 || m != m0 {
                engine.setDuration(id: s.id, seconds: seconds)
            }
        case .add(let key):
            engine.addManual(day: key, seconds: seconds)
        }
        onClose()
    }
}

/// KAYIT SİLİNSİN Mİ?
struct DeleteDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let session: StudySession
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            DialogHead(title: "KAYIT SİLİNSİN Mİ?", titleSize: 14, dayKey: session.day, manual: session.k == "man",
                       line: DayFormat.sessionLabel(session), duration: TimeText.hmShort(session.dur))
            Color.clear.frame(height: 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("SİL") {
                    engine.deleteSession(id: session.id)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .danger))
            }
        }
    }
}

/// Bir sayı ve üstünde/altında camgöbeği +/- düğmeleri
struct SpinnerColumn: View {
    let value: Int
    let label: String
    /// Sesli okuma için: "Saati artır"
    let name: String
    let onUp: () -> Void
    let onDown: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            RepeatButton(up: .c2CPlus, down: .c2CPlusDown, action: onUp)
                .accessibilityLabel("\(name) artır")
            ShadowText(text: String(format: "%02d", value), size: 38, color: Pal.yellow, shadow: Pal.red, offset: 4)
            RepeatButton(up: .c2CMinus, down: .c2CMinusDown, action: onDown)
                .accessibilityLabel("\(name) azalt")
            Text(label)
                .font(.pixel(9))
                .foregroundColor(Pal.grey)
        }
    }
}

/// Basılı tutunca tekrar eden piksel düğme (dakikayı hızlıca artırmak için).
struct RepeatButton: View {
    let up: Sprite
    let down: Sprite
    let action: () -> Void
    @State var pressed = false
    @State var repeater: Task<Void, Never>? = nil

    var body: some View {
        PixelArt(sprite: pressed ? down : up, unit: 3)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        action()
                        repeater?.cancel()
                        repeater = Task {
                            try? await Task.sleep(nanoseconds: 450_000_000)
                            while !Task.isCancelled {
                                action()
                                try? await Task.sleep(nanoseconds: 90_000_000)
                            }
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        repeater?.cancel()
                        repeater = nil
                    }
            )
            .onDisappear {
                repeater?.cancel()
            }
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                action()
            }
    }
}
