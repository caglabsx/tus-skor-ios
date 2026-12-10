import SwiftUI

/// Tasarımdaki renkler (web sürümüyle aynı).
enum Pal {
    static let yellow = Color(rgb: 0xffd400)
    static let yellowDim = Color(rgb: 0xa88a00)
    static let red = Color(rgb: 0xff3b3b)
    static let cyan = Color(rgb: 0x23d5ff)
    static let green = Color(rgb: 0x2bff6a)
    static let grey = Color(rgb: 0x8c8ca8)
    static let startLabel = Color(rgb: 0x7ff2a6)
    static let stopLabel = Color(rgb: 0xff6b6b)
    static let stopDim = Color(rgb: 0x5e2a38)
}

extension Font {
    /// Press Start 2P'nin "İ" harfi düzeltilmiş kopyası.
    static func pixel(_ size: CGFloat) -> Font {
        .custom("ChroniePixel-Regular", fixedSize: size)
    }

    /// Dynamic Island için 3x5 piksel rakamlar (boyut / 5 = bir piksel).
    static func mini(_ size: CGFloat) -> Font {
        .custom("ChronieMini-Regular", fixedSize: size)
    }
}

/// Ekranı hafifçe çizgili gösteren eski monitör efekti (3 noktada bir, 1 noktalık çizgi).
struct ScanLines: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        var y: CGFloat = 0
        while y < rect.height {
            p.addRect(CGRect(x: 0, y: y, width: rect.width, height: 1))
            y += 3
        }
        return p
    }
}
