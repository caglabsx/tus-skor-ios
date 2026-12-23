import SwiftUI
import UIKit

// MARK: Tema seçimi

/// Görünüm teması: ARCADE (ilk tasarım) ya da CHRONIE OS (krem renkli retro masaüstü)
enum AppTheme: String {
    case arcade
    case os
    case uzay

    /// 1.1'den beri tema seçimi herkese açık (App Store sürümünde de). Yeni kullanıcı ARCADE ile başlar.
    static var choiceEnabled: Bool { true }

    /// Dükkândaki kimliği; ARCADE ücretsiz
    var shopID: String? {
        switch self {
        case .arcade: return nil
        case .os: return ShopCatalog.themeOS
        case .uzay: return ShopCatalog.themeUzay
        }
    }

    /// 1.2'den beri CHRONIE OS ve UZAY dükkândan puanla alınır; alınmadıysa ARCADE görünür.
    var unlocked: Bool {
        guard let id = shopID else { return true }
        return ShopMirror.owns(id)
    }

    static func effective(_ raw: String) -> AppTheme {
        guard choiceEnabled else { return .arcade }
        let theme = AppTheme(rawValue: raw) ?? .arcade
        return theme.unlocked ? theme : .arcade
    }

    /// Uygulama açılırken kayıtlı tema
    static var current: AppTheme {
        effective(UserDefaults.standard.string(forKey: SettingsKey.theme) ?? AppTheme.arcade.rawValue)
    }
}

// BuildKind (TestFlight mı) Shared/ShopCore.swift içinde: puan hesabı da kullanır.

// MARK: Renkler ve yazı

// OSPal (renkler ve yazı) Shared/ChronieOSCore.swift içinde: kilit ekranı da kullanır.

extension AppTab {
    var osIcon: Sprite {
        switch self {
        case .saat: return .osClock
        case .takvim: return .osCal
        case .grup: return .osGrup
        case .analiz: return .osChart
        case .rekor: return .osTrophy
        }
    }

    /// Pencere başlığı
    var osTitle: String {
        switch self {
        case .saat: return "CHRONIE.EXE"
        case .takvim: return "TAKVİM"
        case .grup: return "GRUP"
        case .analiz: return "ANALİZ"
        case .rekor: return "REKOR"
        }
    }

    var spoken: String {
        switch self {
        case .saat: return "Saat"
        case .takvim: return "Takvim"
        case .grup: return "Grup"
        case .analiz: return "Analiz"
        case .rekor: return "Rekor"
        }
    }
}

// MARK: Kabarık ve çökük kenarlar

// OSBevelEdges, osRaised() ve osSunken() Shared/ChronieOSCore.swift içinde.

/// Menülerdeki ve görev çubuğundaki oyma çizgi (koyu ve açık iki çizgi)
struct OSEtchedLine: View {
    let vertical: Bool

    var body: some View {
        if vertical {
            HStack(spacing: 0) {
                Rectangle().fill(OSPal.darkIn).frame(width: 1)
                Rectangle().fill(OSPal.light).frame(width: 1)
            }
        } else {
            VStack(spacing: 0) {
                Rectangle().fill(OSPal.darkIn).frame(height: 1)
                Rectangle().fill(OSPal.light).frame(height: 1)
            }
        }
    }
}

/// Satırlardaki noktalı çizgi (Bugün ........ 03:05:12)
struct OSDots: View {
    var body: some View {
        OSHLine()
            .stroke(OSPal.inkDim, style: StrokeStyle(lineWidth: 2, dash: [2, 2]))
            .frame(height: 2)
            .frame(maxWidth: .infinity)
    }
}

struct OSHLine: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        return p
    }
}

extension View {
    /// Pencerenin sağ altına düşen kareli (dither) gölge
    func osShadow(_ d: CGFloat = 4) -> some View {
        background(
            Image(uiImage: OSTiles.dither)
                .resizable(resizingMode: .tile)
                .interpolation(.none)
                .offset(x: d, y: d)
                .accessibilityHidden(true)
        )
    }
}

// MARK: Desenler

/// Tekrarlanan küçük desenler: bir nokta = bir piksel, büyütülürken yumuşatılmaz.
enum OSTiles {
    static let wallpaper: UIImage = tile(16) { c in
        c.setFillColor(UIColor(osRGB: 0xefe7d4).cgColor)
        c.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
        c.setFillColor(UIColor(osRGB: 0xe2d8c0).cgColor)
        c.fill(CGRect(x: 7, y: 3, width: 2, height: 2))
        c.fill(CGRect(x: 5, y: 5, width: 2, height: 2))
        c.fill(CGRect(x: 9, y: 5, width: 2, height: 2))
        c.fill(CGRect(x: 7, y: 7, width: 2, height: 2))
    }

    static let dither: UIImage = tile(2) { c in
        c.setFillColor(UIColor(osRGB: 0x5e574c).cgColor)
        c.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        c.fill(CGRect(x: 1, y: 1, width: 1, height: 1))
    }

    /// Pencere açılınca arkadaki ekranı karartan kareli örtü
    static let dim: UIImage = tile(2) { c in
        c.setFillColor(UIColor(osRGB: 0x5e574c).withAlphaComponent(0.6).cgColor)
        c.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        c.fill(CGRect(x: 1, y: 1, width: 1, height: 1))
    }

    private static func tile(_ size: Int, draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return renderer.image { ctx in
            draw(ctx.cgContext)
        }
    }
}

extension UIColor {
    convenience init(osRGB rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xff) / 255,
                  green: CGFloat((rgb >> 8) & 0xff) / 255,
                  blue: CGFloat(rgb & 0xff) / 255,
                  alpha: 1)
    }
}

/// Krem masaüstü (bütün ekranı kaplar)
struct OSWallpaper: View {
    /// Dükkândan alınan duvar kâğıdı (KREM ücretsiz)
    @AppStorage(ShopChoice.key("duvar")) var choice = "duvar.krem"

    var body: some View {
        let _ = choice
        let id = ShopChoice.current("duvar")
        if id == "duvar.krem" || id.isEmpty {
            Image(uiImage: OSTiles.wallpaper)
                .resizable(resizingMode: .tile)
                .interpolation(.none)
                .ignoresSafeArea()
                .accessibilityHidden(true)
        } else {
            Image("Duvar-" + (ShopItems.item(id)?.key ?? "krem"))
                .resizable(resizingMode: .tile)
                .interpolation(.none)
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
    }
}

// MARK: Pencere

/// Retro masaüstü penceresi: kabarık çerçeve, lacivert başlık çubuğu ve içerik
struct OSWindow<Content: View>: View {
    let title: String
    var icon: Sprite? = .osLogo
    var onClose: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            OSTitleBar(title: title, icon: icon, onClose: onClose)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(3)
        .background(OSPal.face)
        .osRaised()
        .osShadow()
    }
}

/// Arkadaki (pasif) pencere: başlık çubuğu gri (kaydırarak geri giderken)
private struct OSWindowInactiveKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var osWindowInactive: Bool {
        get { self[OSWindowInactiveKey.self] }
        set { self[OSWindowInactiveKey.self] = newValue }
    }
}

struct OSTitleBar: View {
    let title: String
    let icon: Sprite?
    let onClose: (() -> Void)?
    @Environment(\.osWindowInactive) private var inactive

    var body: some View {
        HStack(spacing: 6) {
            if let icon {
                PixelArt(sprite: icon, unit: 1)
            }
            Text(verbatim: title)
                .font(.pixel(10))
                .foregroundColor(OSPal.light)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let onClose {
                Button(action: onClose) {
                    PixelArt(sprite: .osClose, unit: 1)
                        .frame(width: 22, height: 18)
                        .background(OSPal.face)
                        .osRaised()
                        .frame(width: 48, height: 28, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Kapat")
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 3)
        .frame(height: 28)
        .background(inactive ? Color(rgb: 0x808080) : OSPal.navy)
    }
}

// MARK: Düğmeler

/// Kabarık bej düğme. Basınca çöker ve yazı bir nokta kayar.
/// Varsayılan düğmenin (Başlat / Duraklat) çevresinde ince siyah bir çerçeve olur.
struct OSButtonStyle: ButtonStyle {
    var isDefault = false

    func makeBody(configuration: Configuration) -> some View {
        OSButtonBody(isDefault: isDefault, pressed: configuration.isPressed, label: configuration.label)
    }
}

struct OSButtonBody<Label: View>: View {
    let isDefault: Bool
    let pressed: Bool
    let label: Label
    @Environment(\.isEnabled) var enabled

    var body: some View {
        let down = pressed && enabled
        label
            .foregroundColor(enabled ? OSPal.ink : OSPal.inkDim)
            .shadow(color: enabled ? Color.clear : OSPal.light, radius: 0, x: 1, y: 1)
            .offset(x: down ? 1 : 0, y: down ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(OSPal.face)
            .overlay(OSBevelEdges(sunken: down))
            .padding(1)
            .overlay {
                if isDefault {
                    Rectangle().strokeBorder(OSPal.ink, lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
    }
}

/// Görev çubuğundaki sekme düğmesi: açık olan sekme basılı (çökük) durur.
struct OSTabStyle: ButtonStyle {
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = active || configuration.isPressed
        return configuration.label
            .offset(x: down ? 1 : 0, y: down ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(active ? OSPal.faceLight : OSPal.face)
            .overlay(OSBevelEdges(sunken: down))
            .contentShape(Rectangle())
    }
}

// MARK: Görev çubuğu

/// Altta hep duran görev çubuğu: solda Chronie logosu (Ayarlar), ayraç, 5 sekme.
/// Pencere ile tuş sırası iki yanda da aynı hizadadır (8 nokta içeride).
struct OSTaskbar: View {
    let tab: AppTab
    let settingsOpen: Bool
    let onSelect: (AppTab) -> Void
    let onSettings: () -> Void

    private static let gap: CGFloat = 3
    private static let separator: CGFloat = 14
    private static let height: CGFloat = 56

    var body: some View {
        let gap = Self.gap
        let separator = Self.separator
        let height = Self.height
        return GeometryReader { geo in
            // 6 eşit tuş; artan birkaç nokta ayraca eklenir ki iki kenar da pencereyle hizalı kalsın
            let w = max(0, floor((geo.size.width - separator - gap * 4) / 6))
            let sep = max(0, geo.size.width - w * 6 - gap * 4)
            HStack(spacing: 0) {
                Button(action: onSettings) {
                    PixelArt(sprite: .osLogo, unit: 2)
                }
                .buttonStyle(OSTabStyle(active: settingsOpen))
                .frame(width: w, height: height)
                .accessibilityLabel("Ayarlar")
                .accessibilityAddTraits(settingsOpen ? AccessibilityTraits.isSelected : [])
                OSEtchedLine(vertical: true)
                    .frame(width: 2, height: height - 8)
                    .frame(width: sep)
                HStack(spacing: gap) {
                    ForEach(AppTab.allCases) { item in
                        let on = !settingsOpen && item == tab
                        Button {
                            onSelect(item)
                        } label: {
                            PixelArt(sprite: item.osIcon, unit: 2)
                        }
                        .buttonStyle(OSTabStyle(active: on))
                        .frame(width: w, height: height)
                        .accessibilityLabel(item.spoken)
                        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : [])
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: height)
        .padding(.horizontal, 8)
        .padding(.top, 7)
        .padding(.bottom, 5)
        .background(
            OSPal.face
                .overlay(alignment: .top) {
                    VStack(spacing: 0) {
                        Rectangle().fill(OSPal.lightIn).frame(height: 1)
                        Rectangle().fill(OSPal.light).frame(height: 1)
                    }
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: Açılır menü

enum OSMenu: Hashable {
    case dosya, gorunum, yardim
}

struct OSMenuItem: Identifiable {
    let id = UUID()
    let title: String
    var checked = false
    var danger = false
    var separatorBefore = false
    let action: () -> Void
}

/// Menü başlıklarının yeri (açılan listeyi başlığın altına koymak için)
struct OSMenuBoundsKey: PreferenceKey {
    static let defaultValue: [OSMenu: Anchor<CGRect>] = [:]

    static func reduce(value: inout [OSMenu: Anchor<CGRect>], nextValue: () -> [OSMenu: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

struct OSDropdown: View {
    static let width: CGFloat = 240

    let items: [OSMenuItem]
    let onPick: (OSMenuItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                if item.separatorBefore {
                    OSEtchedLine(vertical: false)
                        .frame(height: 2)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 2)
                }
                Button(item.title) {
                    onPick(item)
                }
                .buttonStyle(OSMenuItemStyle(checked: item.checked, danger: item.danger))
            }
        }
        .padding(3)
        .frame(width: Self.width)
        .background(OSPal.face)
        .osRaised()
        .osShadow(3)
    }
}

/// Menü satırı: parmak değince lacivert olur; seçili olanın yanında işaret durur.
struct OSMenuItemStyle: ButtonStyle {
    let checked: Bool
    let danger: Bool

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isPressed
        let ink = on ? OSPal.light : (danger ? OSPal.red : OSPal.ink)
        return HStack(spacing: 8) {
            PixelArt(sprite: .osCheck, unit: 2, tint: ink)
                .opacity(checked ? 1 : 0)
            configuration.label
                .foregroundColor(ink)
            Spacer(minLength: 0)
        }
        .font(OSPal.text(23))
        .padding(.horizontal, 8)
        .frame(height: 38)
        .background(on ? OSPal.navy : Color.clear)
        .contentShape(Rectangle())
    }
}

// MARK: Büyük rakamlar

/// Kronometrenin büyük piksel rakamları (5x9; iki nokta üst üste 2x9)
enum OSDigits {
    private static let glyphs: [Character: [String]] = [
        "0": [".###.", "#...#", "#...#", "#..##", "#.#.#", "##..#", "#...#", "#...#", ".###."],
        "1": ["..#..", ".##..", "#.#..", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
        "2": [".###.", "#...#", "....#", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
        "3": [".###.", "#...#", "....#", "....#", "..##.", "....#", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#..#.", "#####", "...#.", "...#.", "...#."],
        "5": ["#####", "#....", "#....", "####.", "....#", "....#", "....#", "#...#", ".###."],
        "6": [".###.", "#...#", "#....", "#....", "####.", "#...#", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "....#", "...#.", "..#..", "..#..", ".#...", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", "#...#", ".###.", "#...#", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", "#...#", ".####", "....#", "....#", "#...#", ".###."],
        ":": ["..", "..", "##", "##", "..", "##", "##", "..", ".."],
    ]

    /// "01:24:36" gibi bir yazıyı tek renkli piksel çizime çevirir
    static func sprite(_ text: String, rgb: UInt32 = 0x1e1b16) -> Sprite {
        var rows = Array(repeating: "", count: 9)
        var first = true
        for ch in text {
            guard let g = glyphs[ch] else { continue }
            for y in 0..<9 {
                rows[y] += (first ? "" : ".") + g[y]
            }
            first = false
        }
        var rects: [Int] = []
        for (y, row) in rows.enumerated() {
            let cells = Array(row)
            var x = 0
            while x < cells.count {
                if cells[x] == "#" {
                    var x2 = x
                    while x2 + 1 < cells.count && cells[x2 + 1] == "#" {
                        x2 += 1
                    }
                    rects += [x, y, x2 - x + 1, 1]
                    x = x2 + 1
                } else {
                    x += 1
                }
            }
        }
        return Sprite(w: rows[0].count, h: 9, layers: [SpriteLayer(rgb, rects)])
    }
}

/// Durum çubuğundaki tarih: "Cmt 12.12.2026"
enum OSDate {
    static let days = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]

    static func today(_ date: Date) -> String {
        let key = DayKey.key(date)
        let p = DayKey.parts(key)
        return days[DayKey.weekdayIndex(key)] + " " + String(format: "%02d.%02d.%d", p.d, p.m, p.y)
    }
}

// MARK: Süre yazısı

/// Toplam süreler saniyesiz yazılır ki kronometreyle karışmasın: "1 sa 24 dk", "35 dk"
enum OSDuration {
    static func text(_ seconds: Int) -> String {
        let minutes = max(0, seconds) / 60
        let hours = minutes / 60
        if hours > 0 {
            return "\(hours) sa " + String(format: "%02d", minutes % 60) + " dk"
        }
        return "\(minutes) dk"
    }

    /// Sesli okuma için: "1 saat 24 dakika"
    static func spoken(_ seconds: Int) -> String {
        let minutes = max(0, seconds) / 60
        let hours = minutes / 60
        if hours > 0 {
            return minutes % 60 > 0 ? "\(hours) saat \(minutes % 60) dakika" : "\(hours) saat"
        }
        return "\(minutes) dakika"
    }
}

// MARK: Açılış ekranı

/// "Chronie OS yükleniyor": en fazla 1 saniye, yalnızca uygulama sıfırdan açılırken. Dokununca geçer.
struct OSBootScreen: View {
    let onDone: () -> Void
    @State private var filled = 0
    @State private var finished = false

    private static let segments = 14

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        ZStack {
            OSWallpaper()
            VStack(spacing: 14) {
                PixelArt(sprite: .osLogo, unit: 4)
                ZStack(alignment: .topLeading) {
                    Text(verbatim: "CHRONIE OS")
                        .font(.pixel(16))
                        .foregroundColor(OSPal.light)
                        .offset(x: 2, y: 2)
                    Text(verbatim: "CHRONIE OS")
                        .font(.pixel(16))
                        .foregroundColor(OSPal.navy)
                }
                .fixedSize()
                Text(verbatim: "Sürüm \(version)")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.label)
                HStack(spacing: 2) {
                    ForEach(0..<Self.segments, id: \.self) { i in
                        Rectangle()
                            .fill(i < filled ? OSPal.navy : Color.clear)
                    }
                }
                .padding(3)
                .frame(width: 224, height: 24)
                .background(OSPal.paper)
                .osSunken()
                Text(verbatim: "Yükleniyor…")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.ink)
            }
            .padding(.vertical, 22)
            .frame(width: 284)
            .background(OSPal.face)
            .osRaised()
            .osShadow()
            VStack {
                Spacer()
                Text(verbatim: "Geçmek için ekrana dokun")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.inkDim)
                    .padding(.bottom, 28)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            finish()
        }
        .task { @MainActor in
            for i in 1...Self.segments {
                try? await Task.sleep(nanoseconds: 55_000_000)
                filled = i
            }
            try? await Task.sleep(nanoseconds: 150_000_000)
            finish()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Chronie OS yükleniyor")
        .accessibilityAddTraits(.isButton)
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onDone()
    }
}

// MARK: Ayarlar'daki TEMA kutusu (ARCADE görünümünde)

/// TEMA: ARCADE, CHRONIE OS ya da UZAY. Alınmamış tema kilitli görünür; dokununca dükkâna yönlendiren pencere açılır.
struct ThemeSettingsBox: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.arcade.rawValue
    /// Kilitli temaya dokununca (dükkân kimliği)
    let onLocked: (String) -> Void

    init(onLocked: @escaping (String) -> Void) {
        self.onLocked = onLocked
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("TEMA")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .padding(.bottom, 6)
            row(.arcade, label: "ARCADE", spoken: "Arcade teması")
            Rectangle()
                .fill(Pal.rowLine)
                .frame(height: 2)
            row(.os, label: "CHRONIE OS", spoken: "Chronie OS teması")
            Rectangle()
                .fill(Pal.rowLine)
                .frame(height: 2)
            row(.uzay, label: "UZAY", spoken: "Uzay teması")
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
    }

    private func row(_ theme: AppTheme, label: String, spoken: String) -> some View {
        let on = AppTheme.effective(themeRaw) == theme
        let locked = theme.shopID.map { !engine.owns($0) } ?? false
        let price = theme.shopID.flatMap { ShopCatalog.theme(shopID: $0)?.price } ?? 0
        return Button {
            if locked, let id = theme.shopID {
                onLocked(id)
            } else {
                themeRaw = theme.rawValue
            }
            Feedback.shared.tap()
        } label: {
            HStack(spacing: 10) {
                PixelArt(sprite: .icFwd, unit: 2, tint: on ? Pal.yellow : Color.clear)
                Text(verbatim: label)
                    .font(.pixel(9))
                    .foregroundColor(on ? Pal.yellow : (locked ? Pal.grey : .white))
                Spacer()
                if locked {
                    Text(verbatim: "\(price) PUAN")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                    PixelArt(sprite: .shopIcon("lock", os: false), unit: 1.5)
                }
            }
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locked ? "\(spoken), kilitli, \(price) puan" : spoken)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : [])
    }
}
