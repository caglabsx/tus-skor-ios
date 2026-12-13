import SwiftUI

// MARK: Yazı biçimleri ve renkler

enum OSFmt {
    static let tr = Locale(identifier: "tr_TR")

    /// "13 ARALIK PAZAR" -> "13 Aralık Pazar"
    static func cap(_ s: String) -> String {
        s.lowercased(with: tr).capitalized(with: tr)
    }

    /// "HAFTA VE AY" -> "Hafta ve ay"
    static func sentence(_ s: String) -> String {
        let low = s.lowercased(with: tr)
        guard let first = low.first else { return low }
        return String(first).uppercased(with: tr) + low.dropFirst()
    }

    static let weekdays = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]
    static let weekdaysLong = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"]

    /// "05 ARA" -> "5 Ara"
    static func short(_ key: String, today: String) -> String {
        let s = cap(DayFormat.short(key, today: today))
        return s.hasPrefix("0") ? String(s.dropFirst()) : s
    }

    /// "07-13 ARA" -> "7–13 Ara"
    static func weekRange(_ ws: String) -> String {
        let parts = cap(DayFormat.weekRange(ws)).components(separatedBy: "-")
        return parts.map { $0.hasPrefix("0") ? String($0.dropFirst()) : $0 }.joined(separator: "–")
    }
}

extension OSPal {
    static let mustard = Color(rgb: 0xe8b13b)
    static let green = Color(rgb: 0x2e7d3a)
    static let rowLine = Color(rgb: 0xece6d8)
    static let izin = Color(rgb: 0xf1e4c6)
    static let gold = Color(rgb: 0xb8860b)
    static let silver = Color(rgb: 0x7d7d7d)
    static let bronze = Color(rgb: 0xa0522d)

    /// Süreye göre mavi tonu (takvim ve grafikler): açık maviden laciverte
    static func ramp(_ seconds: Double) -> Color {
        let m = seconds / 60
        if m < 1 { return paper }
        if m < 180 { return Color(rgb: 0xe3e9f1) }
        if m < 300 { return Color(rgb: 0xc4d3e8) }
        if m < 420 { return Color(rgb: 0x93b1da) }
        if m < 600 { return Color(rgb: 0x5b83bf) }
        return navy
    }

    /// Mavi tonun üstündeki yazı rengi
    static func rampInk(_ seconds: Double) -> Color {
        let m = seconds / 60
        if m < 1 { return inkDim }
        return m >= 420 ? light : ink
    }

    /// Sıralamada ilk üç
    static func medal(_ i: Int) -> Color {
        switch i {
        case 0: return gold
        case 1: return silver
        case 2: return bronze
        default: return ink
        }
    }
}

extension View {
    /// Çökük, kâğıt renkli alan (liste, yazı kutusu)
    func osField() -> some View {
        background(OSPal.paper).osSunken()
    }
}

// MARK: Çerçeveler

/// Oyma çizgili çerçeve (koyu çizgi ve altında açık çizgi)
struct OSEtchedFrame: View {
    var body: some View {
        ZStack {
            Rectangle()
                .strokeBorder(OSPal.light, lineWidth: 1)
                .padding(.leading, 1)
                .padding(.top, 1)
            Rectangle()
                .strokeBorder(OSPal.darkIn, lineWidth: 1)
                .padding(.trailing, 1)
                .padding(.bottom, 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Başlıklı çerçeve: sol üst köşede çizgiyi kesen başlık
struct OSGroupBox<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.top, 22)
            .padding(.bottom, 10)
            .background(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    OSEtchedFrame()
                        .padding(.top, 9)
                    Text(verbatim: title)
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                        .padding(.horizontal, 4)
                        .frame(height: 18)
                        .background(OSPal.face)
                        .padding(.leading, 8)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }
}

/// Bölüm başlığı: soluk yazı, sağda isteğe bağlı küçük bilgi
struct OSSectionLabel: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack {
            Text(verbatim: title)
                .font(OSPal.text(22))
                .foregroundColor(OSPal.label)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 6)
            if let detail {
                Text(verbatim: detail)
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.inkDim)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Liste başlığı hücresi (kabarık)
struct OSHeaderCell: View {
    let title: String
    var alignment: Alignment = .leading

    var body: some View {
        Text(verbatim: title)
            .font(OSPal.text(20))
            .foregroundColor(OSPal.ink)
            .lineLimit(1)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .background(OSPal.face)
            .osRaised()
    }
}

/// Noktalı satır: "Toplam ........ 54 sa 29 dk"
struct OSLeaderRow: View {
    let label: String
    let value: String
    var size: CGFloat = 26
    var color: Color = OSPal.ink

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: label)
            OSDots()
                .padding(.top, size * 0.4)
            Text(verbatim: value)
                .fixedSize()
        }
        .font(OSPal.text(size))
        .foregroundColor(color)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Denetimler

/// Kare işaret kutusu
struct OSCheckbox: View {
    let label: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    OSPal.paper
                    if on {
                        PixelArt(sprite: .osCheck, unit: 2)
                    }
                }
                .frame(width: 18, height: 18)
                .osSunken()
                Text(verbatim: label)
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
            }
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(on ? "açık" : "kapalı")
        .accessibilityAddTraits(.isToggle)
    }
}

/// Yuvarlak seçim düğmesi
struct OSRadio: View {
    let label: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(OSPal.paper)
                    Circle().strokeBorder(OSPal.darkIn, lineWidth: 1.5)
                    if on {
                        Circle().fill(OSPal.ink).frame(width: 7, height: 7)
                    }
                }
                .frame(width: 18, height: 18)
                Text(verbatim: label)
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
            }
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? AccessibilityTraits([.isButton, .isSelected]) : AccessibilityTraits.isButton)
    }
}

/// Küçük kabarık ok düğmesi (ay ve grup değiştirme)
struct OSArrowButton: View {
    let forward: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PixelArt(sprite: forward ? .osPlay : .osPlayL, unit: 2, tint: enabled ? OSPal.ink : OSPal.inkDim)
        }
        .buttonStyle(OSButtonStyle())
        .frame(width: 44, height: 36)
        .disabled(!enabled)
        .accessibilityLabel(forward ? "Sonraki" : "Önceki")
    }
}

/// Simgeli, tam genişlikte düğme
struct OSWideButton: View {
    let icon: Sprite?
    var iconUnit: CGFloat = 2
    let title: String
    var isDefault = false
    var color: Color = OSPal.ink
    var height: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon {
                    PixelArt(sprite: icon, unit: iconUnit)
                }
                Text(verbatim: title)
                    .font(OSPal.text(24))
                    .foregroundColor(color)
            }
        }
        .buttonStyle(OSButtonStyle(isDefault: isDefault))
        .frame(height: height)
    }
}

/// Başka bir pencereye açılan kabarık satır (Rozetler, Bitirdiklerim, Bu hafta)
struct OSDoorStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        OSButtonBody(isDefault: false, pressed: configuration.isPressed, label: configuration.label)
    }
}

/// 90'lar sekmeleri: seçili sekme alttaki panelle birleşir.
struct OSTabPanel<Content: View>: View {
    let names: [String]
    let selected: Int
    let onSelect: (Int) -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(0..<names.count, id: \.self) { i in
                    tab(i)
                }
            }
            .padding(.leading, 2)
            .zIndex(1)
            content()
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(12)
                .background(OSPal.face)
                .osRaised()
        }
    }

    private func tab(_ i: Int) -> some View {
        let on = i == selected
        return Button {
            onSelect(i)
        } label: {
            Text(verbatim: names[i])
                .font(OSPal.text(22))
                .foregroundColor(OSPal.ink)
                .padding(.horizontal, 14)
                .frame(height: on ? 31 : 27)
                .background(OSPal.face)
                .overlay(OSTabEdges())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: on ? 2 : 0)
        .accessibilityAddTraits(on ? AccessibilityTraits([.isButton, .isSelected]) : AccessibilityTraits.isButton)
    }
}

struct OSTabEdges: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                Rectangle().fill(OSPal.light).frame(width: 1)
                Spacer(minLength: 0)
                Rectangle().fill(OSPal.darkIn).frame(width: 1)
                Rectangle().fill(OSPal.dark).frame(width: 1)
            }
            VStack(spacing: 0) {
                Rectangle().fill(OSPal.light).frame(height: 1)
                Spacer(minLength: 0)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Saat ve dakika için ok düğmeli sayı kutusu. Oka basılı tutunca sayı hızla değişir.
struct OSSpinBox: View {
    let label: String
    let value: Int
    /// Sesli okuma için: "Saati"
    let name: String
    let onUp: () -> Void
    let onDown: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: label)
                .font(OSPal.text(22))
                .foregroundColor(OSPal.ink)
            HStack(spacing: 0) {
                Text(verbatim: "\(value)")
                    .font(OSPal.text(40))
                    .foregroundColor(OSPal.ink)
                    .frame(maxWidth: .infinity)
                VStack(spacing: 0) {
                    OSRepeatArrow(sprite: .osUp, action: onUp)
                        .accessibilityLabel("\(name) artır")
                    OSRepeatArrow(sprite: .osDown, action: onDown)
                        .accessibilityLabel("\(name) azalt")
                }
                .frame(width: 30)
                .padding(2)
            }
            .frame(height: 52)
            .osField()
        }
    }
}

/// Basılı tutunca tekrar eden ok
struct OSRepeatArrow: View {
    let sprite: Sprite
    let action: () -> Void
    @State var pressed = false
    @State var repeater: Task<Void, Never>? = nil

    var body: some View {
        PixelArt(sprite: sprite, unit: 2)
            .offset(x: pressed ? 1 : 0, y: pressed ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(OSPal.face)
            .overlay(OSBevelEdges(sunken: pressed))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        action()
                        repeater?.cancel()
                        repeater = Task { @MainActor in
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
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                action()
            }
    }
}

/// Yazı kutusu (grup adı, oyuncu adı, iş adı): Türkçe büyük harf, sınırlı uzunluk
struct OSInputField: View {
    let label: String
    @Binding var text: String
    let maxLength: Int
    var autofocus = false
    var onSubmit: () -> Void = {}
    @FocusState var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: label)
                .font(OSPal.text(22))
                .foregroundColor(OSPal.ink)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(OSPal.text(26))
                .foregroundColor(OSPal.ink)
                .tint(OSPal.ink)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($focused)
                .onSubmit(onSubmit)
                .padding(.horizontal, 8)
                .frame(height: 36)
                .osField()
                .accessibilityLabel(label)
        }
        .onChange(of: text) { _, newValue in
            let clean = PixelField.clean(newValue, max: maxLength)
            if clean != newValue {
                text = clean
            }
        }
        .task { @MainActor in
            if autofocus {
                try? await Task.sleep(nanoseconds: 350_000_000)
                focused = true
            }
        }
    }
}

/// Soluk açıklama yazısı
struct OSHelpText: View {
    let text: String
    var size: CGFloat = 20
    var color: Color = OSPal.label
    var alignment: TextAlignment = .leading

    var body: some View {
        Text(verbatim: text)
            .font(OSPal.text(size))
            .foregroundColor(color)
            .multilineTextAlignment(alignment)
            .lineSpacing(1)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: Grafik

/// Sütun grafiği: üstte değer, altta ad. Öne çıkan sütun sarı; izin günü sütun yerine fincan.
struct OSBarChart: View {
    struct Bar {
        let value: Double?
        let text: String
        var label: String? = nil
        var highlight = false
        var cup = false
    }

    let bars: [Bar]
    let maxHeight: CGFloat
    var barWidth: CGFloat = 22

    var body: some View {
        let top = max(1, bars.compactMap { $0.value }.max() ?? 1)
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(0..<bars.count, id: \.self) { i in
                    column(bars[i], top: top)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: maxHeight + 22, alignment: .bottom)
            Rectangle()
                .fill(OSPal.darkIn)
                .frame(height: 1)
            if bars.contains(where: { $0.label != nil }) {
                HStack(spacing: 0) {
                    ForEach(0..<bars.count, id: \.self) { i in
                        Text(verbatim: bars[i].label ?? "")
                            .font(OSPal.text(20))
                            .foregroundColor(bars[i].highlight ? OSPal.navy : OSPal.ink)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func column(_ b: Bar, top: Double) -> some View {
        if b.cup {
            PixelArt(sprite: .osCup, unit: 2)
                .padding(.bottom, 2)
        } else if let v = b.value, v > 0 {
            VStack(spacing: 2) {
                Text(verbatim: b.text)
                    .font(OSPal.text(18))
                    .foregroundColor(OSPal.ink)
                    .lineLimit(1)
                    .fixedSize()
                Rectangle()
                    .fill(b.highlight ? OSPal.mustard : OSPal.ramp(v))
                    .frame(width: barWidth, height: max(2, (v / top * maxHeight).rounded()))
                    .overlay(Rectangle().strokeBorder(OSPal.ink, lineWidth: 1))
            }
        } else {
            Color.clear.frame(height: 1)
        }
    }
}

// MARK: Rozet parası

/// Rozet parası (krem temada kazanılmamış rozetler soluk bej)
struct OSCoinView: View {
    let glyph: String
    let palette: CoinPalette
    var on: Bool = true
    var unit: CGFloat = 2

    var body: some View {
        let c: (face: UInt32, shade: UInt32, ink: UInt32) = on ? palette.colors : (0xcfc7b3, 0xa39b88, 0x8c8473)
        let sprite = Sprite(w: 21, h: 21, layers: [
            SpriteLayer(c.shade, CoinArt.shade),
            SpriteLayer(c.face, CoinArt.face),
            SpriteLayer(c.ink, CoinArt.glyphs[glyph] ?? CoinArt.glyphs["?"] ?? []),
        ])
        PixelArt(sprite: sprite, unit: unit)
            .accessibilityHidden(true)
    }
}

// MARK: Fotoğraflara kaydet

/// Fotoğraflara kaydet: görseli `make` hazırlar (OSShare.dayPNG / weekPNG)
struct OSSaveToPhotosButton: View {
    let onDialog: (AppDialog) -> Void
    let make: @MainActor () -> Data?
    @State private var busy = false

    init(onDialog: @escaping (AppDialog) -> Void, make: @escaping @MainActor () -> Data?) {
        self.onDialog = onDialog
        self.make = make
    }

    var body: some View {
        OSWideButton(icon: .osDownload, title: busy ? "Kaydediliyor…" : "Fotoğraflara kaydet", action: save)
            .disabled(busy)
            .accessibilityLabel("Fotoğraflara kaydet")
    }

    private func save() {
        guard let png = make() else {
            onDialog(.notice("KAYDEDİLEMEDİ", "Görsel hazırlanamadı. Bir daha dene."))
            return
        }
        busy = true
        Task { @MainActor in
            let outcome = await PhotoSaver.save(png: png)
            busy = false
            switch outcome {
            case .saved:
                Feedback.shared.notify(.success)
                onDialog(.notice("KAYDEDİLDİ", "Görsel Fotoğraflar'a eklendi."))
            case .denied:
                onDialog(.notice("İZİN GEREKLİ",
                                 "Görseli kaydetmek için iPhone Ayarları > Chronie > Fotoğraflar'dan izin ver."))
            case .failed:
                onDialog(.notice("KAYDEDİLEMEDİ", "Görsel kaydedilemedi. Bir daha dene."))
            }
        }
    }
}
