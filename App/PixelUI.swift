import SwiftUI

/// Takvim, gün sayfası ve pencerelerde ortak kullanılan renkler ve parçalar.
extension Pal {
    static let boxBG = Color(rgb: 0x0a0a1a)
    static let boxLine = Color(rgb: 0x2a2a4a)
    static let rowLine = Color(rgb: 0x1a1a32)
    static let lav = Color(rgb: 0xc9b6ff)
    static let lavBG = Color(rgb: 0x1c1638)
    static let lavLine = Color(rgb: 0x3a2d6b)
    static let arrowOff = Color(rgb: 0x4a1a26)
}

extension View {
    /// Tasarımdaki kutu: 3 noktalık çerçeve, koyu zemin. `inner`: çerçevenin içindeki boşluk.
    func pixelBox(_ inner: EdgeInsets, fill: Color = Pal.boxBG, line: Color = Pal.boxLine) -> some View {
        padding(EdgeInsets(top: inner.top + 3, leading: inner.leading + 3,
                           bottom: inner.bottom + 3, trailing: inner.trailing + 3))
            .background(fill)
            .overlay(Rectangle().strokeBorder(line, lineWidth: 3))
    }

    /// Kabarık piksel kenar: üst ve sol açık, alt ve sağ koyu.
    func bevel(_ width: CGFloat) -> some View {
        overlay(BevelEdges(width: width, lit: false).fill(Color.black.opacity(0.35)))
            .overlay(BevelEdges(width: width, lit: true).fill(Color.white.opacity(0.35)))
    }
}

struct BevelEdges: Shape {
    let width: CGFloat
    let lit: Bool

    func path(in r: CGRect) -> Path {
        var p = Path()
        if lit {
            p.addRect(CGRect(x: r.minX, y: r.minY, width: r.width, height: width))
            p.addRect(CGRect(x: r.minX, y: r.minY, width: width, height: r.height))
        } else {
            p.addRect(CGRect(x: r.minX, y: r.maxY - width, width: r.width, height: width))
            p.addRect(CGRect(x: r.maxX - width, y: r.minY, width: width, height: r.height))
        }
        return p
    }
}

/// Köşeleri iki basamakla kırpılmış dikdörtgen (piksel hap düğme).
struct SteppedRect: Shape {
    var step: CGFloat = 5

    func path(in r: CGRect) -> Path {
        let s = step
        let pts: [CGPoint] = [
            CGPoint(x: r.minX, y: r.minY + 2 * s), CGPoint(x: r.minX + s, y: r.minY + 2 * s),
            CGPoint(x: r.minX + s, y: r.minY + s), CGPoint(x: r.minX + 2 * s, y: r.minY + s),
            CGPoint(x: r.minX + 2 * s, y: r.minY), CGPoint(x: r.maxX - 2 * s, y: r.minY),
            CGPoint(x: r.maxX - 2 * s, y: r.minY + s), CGPoint(x: r.maxX - s, y: r.minY + s),
            CGPoint(x: r.maxX - s, y: r.minY + 2 * s), CGPoint(x: r.maxX, y: r.minY + 2 * s),
            CGPoint(x: r.maxX, y: r.maxY - 2 * s), CGPoint(x: r.maxX - s, y: r.maxY - 2 * s),
            CGPoint(x: r.maxX - s, y: r.maxY - s), CGPoint(x: r.maxX - 2 * s, y: r.maxY - s),
            CGPoint(x: r.maxX - 2 * s, y: r.maxY), CGPoint(x: r.minX + 2 * s, y: r.maxY),
            CGPoint(x: r.minX + 2 * s, y: r.maxY - s), CGPoint(x: r.minX + s, y: r.maxY - s),
            CGPoint(x: r.minX + s, y: r.maxY - 2 * s), CGPoint(x: r.minX, y: r.maxY - 2 * s),
        ]
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        return p
    }
}

/// Sarı (birincil), gri (vazgeç) ve kırmızı (sil) piksel hap düğmeler. Basınca 5 nokta aşağı iner.
struct PillButtonStyle: ButtonStyle {
    enum Kind {
        case primary, secondary, danger
    }

    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        PillBody(kind: kind, pressed: configuration.isPressed, content: configuration.label)
    }
}

struct PillBody<Content: View>: View {
    let kind: PillButtonStyle.Kind
    let pressed: Bool
    let content: Content
    @Environment(\.isEnabled) var enabled

    var body: some View {
        let c = colors
        ZStack(alignment: .top) {
            SteppedRect()
                .fill(c.shade)
                .frame(height: 47)
                .offset(y: 5)
            content
                .font(.pixel(9))
                .foregroundColor(c.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 47)
                .background(SteppedRect().fill(c.face))
                .offset(y: pressed && enabled ? 5 : 0)
        }
        .frame(height: 52, alignment: .top)
        .contentShape(Rectangle())
    }

    private var colors: (face: Color, shade: Color, ink: Color) {
        if !enabled {
            return (Color(rgb: 0x5c4d00), Color(rgb: 0x3a3000), Color(rgb: 0x1a1400))
        }
        switch kind {
        case .primary:
            return (Pal.yellow, Pal.yellowDim, Color(rgb: 0x2a1f00))
        case .secondary:
            return (Color(rgb: 0x38385e), Pal.rowLine, Color(rgb: 0xd8d8f0))
        case .danger:
            return (Pal.red, Color(rgb: 0xa31515), Color(rgb: 0x2a0000))
        }
    }
}

/// "‹ TAKVİM" gibi geri dönüş bağlantısı
struct BackLink: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                PixelArt(sprite: .icBack, unit: 2, tint: Pal.grey)
                Text(label)
                    .font(.pixel(9))
                    .foregroundColor(Pal.grey)
                    .fixedSize()
            }
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Geri: \(label)")
    }
}

/// Takvimde ay değiştiren kırmızı çerçeveli ok
struct ArrowButton: View {
    let forward: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        let c = enabled ? Pal.red : Pal.arrowOff
        Button(action: action) {
            PixelArt(sprite: forward ? .icFwd : .icBack, unit: 2, tint: c)
                .frame(width: 44, height: 44)
                .background(Color.black)
                .overlay(Rectangle().strokeBorder(c, lineWidth: 3))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(forward ? "Sonraki ay" : "Önceki ay")
    }
}
