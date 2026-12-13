import SwiftUI

// CHRONIE OS'un uygulama ve kilit ekranı (ChronieLive) tarafından birlikte kullanılan parçaları.

// MARK: Renkler ve yazı

/// CHRONIE OS renkleri: krem masaüstü, bej pencereler, lacivert başlıklar
enum OSPal {
    static let face = Color(rgb: 0xd9d2c0)
    static let faceLight = Color(rgb: 0xeae4d6)
    static let light = Color(rgb: 0xfffcf2)
    static let lightIn = Color(rgb: 0xeae4d4)
    static let dark = Color(rgb: 0x3e392f)
    static let darkIn = Color(rgb: 0x8c8473)
    static let ink = Color(rgb: 0x1e1b16)
    static let inkDim = Color(rgb: 0x8c8473)
    static let label = Color(rgb: 0x5e574c)
    static let paper = Color(rgb: 0xf7f3e8)
    static let navy = Color(rgb: 0x1f3a6e)
    static let red = Color(rgb: 0xb83a2e)
    /// Masaüstü zemini ve üstündeki noktalar
    static let wall = Color(rgb: 0xefe7d4)
    static let wallDot = Color(rgb: 0xe2d8c0)
    /// Kareli gölge
    static let shade = Color(rgb: 0x5e574c)

    /// Pencerelerin içindeki ince piksel yazı
    static func text(_ size: CGFloat) -> Font {
        .custom("VT323-Regular", fixedSize: size)
    }
}

extension Font {
    /// CHRONIE OS'un 5x9 piksel süre rakamları (tools/make_lcd_font.py). Yazı boyu / 9 = bir piksel.
    static func lcd(_ size: CGFloat) -> Font {
        .custom("ChronieLCD-Regular", fixedSize: size)
    }
}

// MARK: Kabarık ve çökük kenarlar

/// 90'lar pencere kenarı: dışta açık ve koyu, bir nokta içeride ikinci bir ton.
/// Kabarıkta ışık sol üstten gelir; çökükte (basılı düğme, yazı alanı) tersi.
struct OSBevelEdges: View {
    let sunken: Bool

    var body: some View {
        ZStack {
            OSEdgeLines(inset: 0, topLeft: true).fill(sunken ? OSPal.darkIn : OSPal.light)
            OSEdgeLines(inset: 0, topLeft: false).fill(sunken ? OSPal.light : OSPal.dark)
            OSEdgeLines(inset: 1, topLeft: true).fill(sunken ? OSPal.dark : OSPal.lightIn)
            OSEdgeLines(inset: 1, topLeft: false).fill(sunken ? OSPal.lightIn : OSPal.darkIn)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Bir dikdörtgenin 1 noktalık üst-sol ya da alt-sağ kenarı
struct OSEdgeLines: Shape {
    let inset: CGFloat
    let topLeft: Bool

    func path(in r: CGRect) -> Path {
        let b = r.insetBy(dx: inset, dy: inset)
        var p = Path()
        guard b.width > 1, b.height > 1 else { return p }
        if topLeft {
            p.addRect(CGRect(x: b.minX, y: b.minY, width: b.width - 1, height: 1))
            p.addRect(CGRect(x: b.minX, y: b.minY, width: 1, height: b.height - 1))
        } else {
            p.addRect(CGRect(x: b.minX, y: b.maxY - 1, width: b.width, height: 1))
            p.addRect(CGRect(x: b.maxX - 1, y: b.minY, width: 1, height: b.height))
        }
        return p
    }
}

extension View {
    func osRaised() -> some View {
        overlay(OSBevelEdges(sunken: false))
    }

    func osSunken() -> some View {
        overlay(OSBevelEdges(sunken: true))
    }
}

// MARK: Şekille çizilen desenler (kilit ekranında resim döşenemediği için)

/// Masaüstü noktaları: 16 noktalık karelerde dört küçük kare (OSTiles.wallpaper ile aynı yerler)
struct OSWallDots: Shape {
    private static let spots: [CGPoint] = [CGPoint(x: 7, y: 3), CGPoint(x: 5, y: 5), CGPoint(x: 9, y: 5),
                                           CGPoint(x: 7, y: 7)]

    func path(in r: CGRect) -> Path {
        var p = Path()
        var y: CGFloat = 0
        while y < r.height {
            var x: CGFloat = 0
            while x < r.width {
                for s in Self.spots {
                    p.addRect(CGRect(x: r.minX + x + s.x, y: r.minY + y + s.y, width: 2, height: 2))
                }
                x += 16
            }
            y += 16
        }
        return p
    }
}

/// Pencerenin sağına ve altına düşen kareli gölge (bir nokta dolu, bir nokta boş).
/// Şekil pencereyle aynı boyda çizilir; gölge, dışarı taşan `depth` noktalık şerittir.
struct OSDitherShadow: Shape {
    var depth: CGFloat = 4

    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = Int(r.width.rounded())
        let h = Int(r.height.rounded())
        let d = Int(depth)
        for y in d..<(h + d) {
            for x in w..<(w + d) where (x + y) % 2 == 0 {
                p.addRect(CGRect(x: r.minX + CGFloat(x), y: r.minY + CGFloat(y), width: 1, height: 1))
            }
        }
        for y in h..<(h + d) {
            for x in d..<w where (x + y) % 2 == 0 {
                p.addRect(CGRect(x: r.minX + CGFloat(x), y: r.minY + CGFloat(y), width: 1, height: 1))
            }
        }
        return p
    }
}
