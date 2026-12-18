import SwiftUI
import UIKit

// MARK: Renkler ve yazı

/// UZAY: yeşil fosfor monitör renkleri
enum UzayPal {
    static let bright = Color(rgb: 0x96ff96)
    static let text = Color(rgb: 0x70e17a)
    static let dim = Color(rgb: 0x3e914e)
    static let faint = Color(rgb: 0x286236)
    static let line = Color(rgb: 0x225c2e)
    static let dark = Color(rgb: 0x061c0c)
    static let glow = Color(rgb: 0x3cdc5a)
    static let amber = Color(rgb: 0xffbe50)
    static let amberGlow = Color(rgb: 0xffa028)
    /// Tuvalin dışında kalan kenarlar (ekranı tuvalden uzun ya da geniş telefonlar)
    static let edge = Color(rgb: 0x101317)

    static func vt(_ size: CGFloat) -> Font {
        .custom("VT323-Regular", fixedSize: size)
    }
}

extension View {
    /// Fosfor parıltısı
    func uzayGlow(_ color: Color = UzayPal.glow, radius: CGFloat = 2.5) -> some View {
        shadow(color: color.opacity(0.85), radius: radius)
            .shadow(color: color.opacity(0.5), radius: radius * 2.2)
    }

    /// Tuvaldeki bir kutuya yerleştir (sol üst köşe ve boy)
    func uzayPlace(_ r: CGRect) -> some View {
        frame(width: r.width, height: r.height)
            .position(x: r.midX, y: r.midY)
    }
}

// MARK: Tuval

/// UZAY ekranları 393x852 noktalık tuvale çizilir (iPhone 14 Pro); başka boydaki telefonlarda tuval sığacak kadar
/// büyür ya da küçülür, kalan kenarlar koyu metal rengindedir.
/// Klavye açılınca (gün notu gibi) tuval, monitörün altı klavyenin üstünde kalacak kadar yukarı kayar.
struct UzayStage<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State var keyboard: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / UzayLayout.canvas.width, geo.size.height / UzayLayout.canvas.height)
            let top = (geo.size.height - UzayLayout.canvas.height * s) / 2
            let need = top + (UzayLayout.monitor.maxY + 8) * s - (geo.size.height - keyboard)
            let lift = keyboard > 0 ? max(0, need) : 0
            ZStack {
                UzayPal.edge
                content()
                    .frame(width: UzayLayout.canvas.width, height: UzayLayout.canvas.height)
                    .scaleEffect(s)
                    .frame(width: UzayLayout.canvas.width * s, height: UzayLayout.canvas.height * s)
                    .offset(y: -lift)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeOut(duration: 0.25), value: lift)
        }
        .ignoresSafeArea()
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            keyboard = frame?.height ?? 0
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboard = 0
        }
    }
}

/// Tuvalin tamamını kaplayan resim
struct UzayCanvasImage: View {
    let name: String

    var body: some View {
        Image(name)
            .resizable()
            .frame(width: UzayLayout.canvas.width, height: UzayLayout.canvas.height)
            .accessibilityHidden(true)
    }
}

/// Işıklı sekme (düğmesi yukarıda)
struct UzayTabLight: View {
    let index: Int

    var body: some View {
        Image("UzaySekme\(index)")
            .resizable()
            .uzayPlace(UzayLayout.tabLights[index])
            .accessibilityHidden(true)
    }
}

/// Sekme düğmelerinin dokunma alanları
struct UzayTabButtons: View {
    let selected: AppTab
    let onSelect: (AppTab) -> Void

    var body: some View {
        ForEach(AppTab.allCases) { tab in
            Button {
                Feedback.shared.tap()
                onSelect(tab)
            } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .uzayPlace(UzayLayout.tabs[tab.rawValue])
            .accessibilityLabel(tab.spoken)
            .accessibilityAddTraits(tab == selected ? AccessibilityTraits.isSelected : [])
        }
    }
}

/// Pencere camındaki manzara (durak)
struct UzayWindowView: View {
    let index: Int

    var body: some View {
        ZStack {
            Image(UzayJourney.viewImage(index))
                .resizable()
                .id(index)
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 1.2), value: index)
        .frame(width: UzayLayout.glass.width, height: UzayLayout.glass.height)
        .mask {
            Image("UzayCamMaske").resizable()
        }
        .uzayPlace(UzayLayout.glass)
        .accessibilityHidden(true)
    }
}

// MARK: Yedi parçalı rakamlar

/// Her rakamda yanan parçalar
private let sevenSegmentsOn: [Character: String] = [
    "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc",
    "8": "abcdefg", "9": "abcdfg",
]

/// Monitördeki 7 parçalı rakamlar. `ghost`: sönük parçalar (yanmayanlar da hafifçe görünür).
struct SevenSegmentShape: Shape {
    let text: String
    var ghost = false

    func path(in rect: CGRect) -> Path {
        // oranlar: yükseklik = 1,9 x genişlik, kalınlık = genişliğin %20'si
        let space: CGFloat = 0.28
        let unitW: CGFloat = 1
        let t: CGFloat = 0.2
        let colonW = t + space * 1.2
        var total: CGFloat = 0
        for ch in text {
            total += ch == ":" ? colonW : unitW + space
        }
        total -= space
        let k = min(rect.width / max(total, 0.01), rect.height / 1.9)
        let w = unitW * k
        let th = t * k
        let h = 1.9 * k
        let gap = 0.035 * k
        var x = rect.minX + (rect.width - total * k) / 2
        let oy = rect.minY + (rect.height - h) / 2
        var p = Path()
        for ch in text {
            if ch == ":" {
                if !ghost {
                    let s = th * 1.05
                    for fy: CGFloat in [0.32, 0.68] {
                        p.addRect(CGRect(x: x, y: oy + h * fy - s / 2, width: s, height: s))
                    }
                }
                x += colonW * k
                continue
            }
            let lit = sevenSegmentsOn[ch] ?? ""
            for name in "abcdefg" where ghost != lit.contains(name) {
                p.addLines(segment(name, ox: x, oy: oy, w: w, h: h, t: th, g: gap))
                p.closeSubpath()
            }
            x += (unitW + space) * k
        }
        return p
    }

    private func segment(_ name: Character, ox: CGFloat, oy: CGFloat, w: CGFloat, h: CGFloat, t: CGFloat,
                         g: CGFloat) -> [CGPoint] {
        func hz(_ yc: CGFloat) -> [CGPoint] {
            [CGPoint(x: ox + t / 2 + g, y: oy + yc), CGPoint(x: ox + t + g, y: oy + yc - t / 2),
             CGPoint(x: ox + w - t - g, y: oy + yc - t / 2), CGPoint(x: ox + w - t / 2 - g, y: oy + yc),
             CGPoint(x: ox + w - t - g, y: oy + yc + t / 2), CGPoint(x: ox + t + g, y: oy + yc + t / 2)]
        }
        func vt(_ xc: CGFloat, _ ys: CGFloat, _ ye: CGFloat) -> [CGPoint] {
            [CGPoint(x: ox + xc, y: oy + ys + g), CGPoint(x: ox + xc + t / 2, y: oy + ys + t / 2 + g),
             CGPoint(x: ox + xc + t / 2, y: oy + ye - t / 2 - g), CGPoint(x: ox + xc, y: oy + ye - g),
             CGPoint(x: ox + xc - t / 2, y: oy + ye - t / 2 - g), CGPoint(x: ox + xc - t / 2, y: oy + ys + t / 2 + g)]
        }
        switch name {
        case "a": return hz(t / 2)
        case "g": return hz(h / 2)
        case "d": return hz(h - t / 2)
        case "f": return vt(t / 2, t / 2, h / 2)
        case "b": return vt(w - t / 2, t / 2, h / 2)
        case "e": return vt(t / 2, h / 2, h - t / 2)
        default: return vt(w - t / 2, h / 2, h - t / 2)
        }
    }
}

/// Parlayan 7 parçalı süre: sönük parçalar, yanan parçalar ve parıltı
struct UzaySegmentTime: View {
    let text: String
    var color: Color = Color(rgb: 0x8cff8c)

    var body: some View {
        ZStack {
            SevenSegmentShape(text: text, ghost: true)
                .fill(Color(rgb: 0x1c4624).opacity(0.8))
            SevenSegmentShape(text: text)
                .fill(color)
                .uzayGlow(Color(rgb: 0x46e664), radius: 3)
        }
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

// MARK: Monitör ekranları

/// Diğer ekranların çerçevesi: üstte sekmeler, ortada büyük yeşil monitör. İçerik monitörün ekranına yerleşir.
struct UzayMonitorScreen<Content: View>: View {
    let tab: AppTab
    let onSelect: (AppTab) -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        UzayStage {
            ZStack(alignment: .topLeading) {
                UzayCanvasImage(name: "UzayEkran")
                UzayTabLight(index: tab.rawValue)
                UzayTabButtons(selected: tab, onSelect: onSelect)
                content()
                    .uzayPlace(UzayLayout.monitor)
                UzayScanlines()
                    .uzayPlace(UzayLayout.monitorGlass)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// Monitör camının tarama çizgileri
struct UzayScanlines: View {
    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = 0
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.34)), with: .color(.black.opacity(0.14)))
                y += 1
            }
        }
        .accessibilityHidden(true)
    }
}

/// Henüz UZAY görünümü yapılmamış ekranlar için: üstte UZAY sekme düğmeleri, altında ARCADE ekranı.
/// Ekranın genişliğine göre ölçeklenir.
struct UzayTabStrip: View {
    let selected: AppTab
    let onSelect: (AppTab) -> Void
    /// Sekmelerin bittiği yer (tuvalde)
    static let height: CGFloat = 226

    var body: some View {
        Color.clear
            .aspectRatio(UzayLayout.canvas.width / Self.height, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                GeometryReader { geo in
                    ZStack(alignment: .topLeading) {
                        UzayCanvasImage(name: "UzayEkran")
                        UzayTabLight(index: selected.rawValue)
                        UzayTabButtons(selected: selected, onSelect: onSelect)
                    }
                    .frame(width: UzayLayout.canvas.width, height: Self.height, alignment: .top)
                    .clipped()
                    .scaleEffect(geo.size.width / UzayLayout.canvas.width, anchor: .topLeading)
                }
            }
    }
}
