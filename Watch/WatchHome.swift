import SwiftUI

/// Tasarım (A · Yuvarlak tuş): üstte kronometrenin süresi ve durum satırı, altında uygulamadaki START / PAUSE
/// tuşunun büyük hâli. Telefon bağlı değilse tuş gri olur ve basılmaz.
struct WatchHome: View {
    @EnvironmentObject var link: WatchLink

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            screen(now: context.date)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Text("CHRONIE")
                    .font(.custom("ChroniePixel-Regular", fixedSize: 7))
                    .foregroundColor(WatchPal.yellow)
            }
        }
        .background(WatchStars())
    }

    private func screen(now: Date) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let timeSize = min(20, ((w - 12) / 8).rounded(.down))
            // Tuş: 21 piksellik çizimin tam katı (keskin pikseller), ekranın genişliğine ve boşluğa sığar
            let room = min(w * 0.8, geo.size.height - timeSize - 28)
            let unit = max(4, (room / 21).rounded(.down))
            let side = unit * 21
            let off = link.offline
            VStack(spacing: 0) {
                PixelShadowText(text: WatchTime.hms(link.seconds(at: now)), size: timeSize,
                                color: timeColor(off: off), shadow: shadowColor(off: off))
                Text(verbatim: status(now: now, off: off))
                    .font(.custom("ChroniePixel-Regular", fixedSize: 8))
                    .foregroundColor(statusColor(off: off))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 7)
                Spacer(minLength: 6)
                Button {
                    link.toggle()
                } label: {
                    Color.clear
                        .frame(width: side, height: side)
                }
                .buttonStyle(BigPixelButton(sprite: sprite(off: off), side: side))
                .disabled(off)
                .accessibilityLabel(link.phase == .run ? "Duraklat" : "Başlat")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func status(now: Date, off: Bool) -> String {
        if off {
            return "TELEFON BAĞLI DEĞİL"
        }
        switch link.phase {
        case .run:
            return "ÇALIŞIYOR"
        case .pause:
            return link.breakSeconds(at: now).map { "MOLA " + WatchTime.ms($0) } ?? "MOLA"
        case .idle:
            return "PRESS START"
        }
    }

    private func statusColor(off: Bool) -> Color {
        if off {
            return WatchPal.orange
        }
        switch link.phase {
        case .run: return WatchPal.green
        case .pause: return WatchPal.soft
        case .idle: return .white
        }
    }

    private func timeColor(off: Bool) -> Color {
        if off { return WatchPal.dim }
        return link.phase == .pause ? WatchPal.yellowDim : WatchPal.yellow
    }

    private func shadowColor(off: Bool) -> Color {
        if off { return WatchPal.offShadow }
        return link.phase == .pause ? WatchPal.redDim : WatchPal.red
    }

    private func sprite(off: Bool) -> (up: String, down: String) {
        if off { return ("TusGri", "TusGri") }
        return link.phase == .run ? ("TusPause", "TusPauseBasili") : ("TusStart", "TusStartBasili")
    }
}

/// Uygulamadaki piksel tuş: basılıyken "basılı" çizimi
private struct BigPixelButton: ButtonStyle {
    let sprite: (up: String, down: String)
    let side: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        Image(configuration.isPressed ? sprite.down : sprite.up)
            .interpolation(.none)
            .resizable()
            .frame(width: side, height: side)
            .overlay(configuration.label)
            .contentShape(Circle())
    }
}

/// Sarı rakamlar, sağ altında kırmızı piksel gölge
private struct PixelShadowText: View {
    let text: String
    let size: CGFloat
    let color: Color
    let shadow: Color

    var body: some View {
        let offset = max(1, (size / 10).rounded())
        ZStack {
            Text(verbatim: text)
                .foregroundColor(shadow)
                .offset(x: offset, y: offset)
            Text(verbatim: text)
                .foregroundColor(color)
        }
        .font(.custom("ChroniePixel-Regular", fixedSize: size))
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// Arka plandaki birkaç yıldız (uygulamadaki gibi)
private struct WatchStars: View {
    var body: some View {
        Canvas { ctx, size in
            let dots: [(CGFloat, CGFloat, Color)] = [
                (0.12, 0.30, WatchPal.star), (0.86, 0.42, WatchPal.star),
                (0.08, 0.80, WatchPal.cyan), (0.90, 0.90, WatchPal.star),
            ]
            for (x, y, c) in dots {
                ctx.fill(Path(CGRect(x: (size.width * x).rounded(), y: (size.height * y).rounded(), width: 2, height: 2)),
                         with: .color(c))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

enum WatchPal {
    static let yellow = Color(red: 1, green: 212 / 255, blue: 0)
    static let yellowDim = Color(red: 201 / 255, green: 168 / 255, blue: 0)
    static let red = Color(red: 1, green: 59 / 255, blue: 59 / 255)
    static let redDim = Color(red: 122 / 255, green: 28 / 255, blue: 28 / 255)
    static let green = Color(red: 43 / 255, green: 1, blue: 106 / 255)
    static let cyan = Color(red: 35 / 255, green: 213 / 255, blue: 1)
    static let soft = Color(red: 200 / 255, green: 200 / 255, blue: 224 / 255)
    static let orange = Color(red: 1, green: 140 / 255, blue: 90 / 255)
    static let dim = Color(red: 108 / 255, green: 108 / 255, blue: 136 / 255)
    static let offShadow = Color(red: 42 / 255, green: 42 / 255, blue: 74 / 255)
    static let star = Color(red: 108 / 255, green: 108 / 255, blue: 136 / 255)
}

enum WatchTime {
    /// 05:13:05
    static func hms(_ sec: Int) -> String {
        let s = max(0, sec)
        return String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    /// MOLA: 01:35; bir saati geçince 1:02:34
    static func ms(_ sec: Int) -> String {
        let s = max(0, sec)
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
