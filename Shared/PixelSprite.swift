import SwiftUI

/// Bir piksel çiziminin tek renkli katmanı. `r`: x, y, genişlik, yükseklik dörtlüleri (birim = bir piksel).
struct SpriteLayer {
    let rgb: UInt32
    let r: [Int]

    init(_ rgb: UInt32, _ r: [Int]) {
        self.rgb = rgb
        self.r = r
    }
}

struct Sprite {
    let w: Int
    let h: Int
    let layers: [SpriteLayer]
}

extension Color {
    init(rgb: UInt32) {
        self.init(.sRGB,
                  red: Double((rgb >> 16) & 0xff) / 255,
                  green: Double((rgb >> 8) & 0xff) / 255,
                  blue: Double(rgb & 0xff) / 255,
                  opacity: 1)
    }
}

struct SpriteShape: Shape {
    let rects: [Int]
    let unit: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        var i = 0
        while i + 3 < rects.count {
            p.addRect(CGRect(x: CGFloat(rects[i]) * unit,
                             y: CGFloat(rects[i + 1]) * unit,
                             width: CGFloat(rects[i + 2]) * unit,
                             height: CGFloat(rects[i + 3]) * unit))
            i += 4
        }
        return p
    }
}

/// Piksel çizimini keskin kenarlarla gösterir: bir birim, ekranın gerçek piksellerine yuvarlanır.
struct SpriteView: View {
    let sprite: Sprite
    let unit: CGFloat
    var tint: Color? = nil

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let u = snappedUnit
        ZStack(alignment: .topLeading) {
            ForEach(0..<sprite.layers.count, id: \.self) { i in
                SpriteShape(rects: sprite.layers[i].r, unit: u)
                    .fill(tint ?? Color(rgb: sprite.layers[i].rgb))
            }
        }
        .frame(width: CGFloat(sprite.w) * u, height: CGFloat(sprite.h) * u, alignment: .topLeading)
    }

    private var snappedUnit: CGFloat {
        let s = max(displayScale, 1)
        return max(1, (unit * s).rounded()) / s
    }
}
