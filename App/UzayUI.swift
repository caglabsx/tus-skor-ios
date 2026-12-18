import SwiftUI

// UZAY temasının monitör ekranlarında ortak parçalar: başlıklar, kayan alan, düğmeler, satırlar.
// Ölçüler tuvaldeki noktalardır (iPhone 14 Pro boyu); monitörün camı UzayLayout.monitor.

extension UzayPal {
    static let red = Color(rgb: 0xff705c)
    static let redDim = Color(rgb: 0x782c24)
    /// Takvim ve göstergelerin dolguları (koyudan açığa)
    static let fill1 = Color(rgb: 0x164220)
    static let fill2 = Color(rgb: 0x20682f)
    static let fill3 = Color(rgb: 0x3aa54e)
    static let fill4 = Color(rgb: 0x70e47a)
}

/// Monitör ekranının ölçüleri
enum UzayM {
    static let w: CGFloat = UzayLayout.monitor.width
    static let h: CGFloat = UzayLayout.monitor.height
    /// Yazıların kenar payı
    static let text: CGFloat = 8
    /// Kutuların kenar payı
    static let box: CGFloat = 4.67
    /// Sekme sayfalarında kayan içeriğin başı ("> BAŞLIK_" altından)
    static let tabTop: CGFloat = 21.33
    /// Alt sayfalarda kayan içeriğin başı (geri bağlantısı ve büyük başlık altından)
    static let subTop: CGFloat = 44
}

/// Türkçe büyük harf ve tarih yazıları
enum UzayFmt {
    static let tr = Locale(identifier: "tr_TR")
    static let weekdaysLong = ["PAZARTESİ", "SALI", "ÇARŞAMBA", "PERŞEMBE", "CUMA", "CUMARTESİ", "PAZAR"]

    static func up(_ s: String) -> String {
        s.uppercased(with: tr)
    }

    /// "7 SA 13 DK"
    static func dur(_ seconds: Int) -> String {
        UzayJourney.mapDuration(seconds)
    }

    /// "17 ARALIK · PERŞEMBE"
    static func dayTitle(_ key: String) -> String {
        let p = DayKey.parts(key)
        return "\(p.d) \(DayFormat.months[p.m - 1]) · \(weekdaysLong[DayKey.weekdayIndex(key)])"
    }

    /// "11 ARA", dün ve bugün için "DÜN", "BUGÜN"
    static func short(_ key: String, today: String) -> String {
        if key == today {
            return "BUGÜN"
        }
        if key == DayKey.add(today, -1) {
            return "DÜN"
        }
        let s = DayFormat.short(key, today: today)
        return s.hasPrefix("0") ? String(s.dropFirst()) : s
    }

    /// "7–13 ARALIK", ay değişirse "30 KAS–6 ARA"
    static func weekRange(_ ws: String) -> String {
        let a = DayKey.parts(ws)
        let b = DayKey.parts(DayKey.add(ws, 6))
        if a.m == b.m {
            return "\(a.d)–\(b.d) \(DayFormat.months[b.m - 1])"
        }
        let s = DayFormat.weekRange(ws).components(separatedBy: "-")
        return s.map { $0.hasPrefix("0") ? String($0.dropFirst()) : $0 }.joined(separator: "–")
    }
}

// MARK: Şekiller

/// Dolu üçgen (geri ve ileri okları)
struct UzayTriangle: Shape {
    var left = false

    func path(in r: CGRect) -> Path {
        var p = Path()
        if left {
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        } else {
            p.move(to: CGPoint(x: r.maxX, y: r.midY))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        }
        p.closeSubpath()
        return p
    }
}

/// Beş köşeli yıldız
struct UzayStar: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        let big = min(r.width, r.height) / 2
        for k in 0..<10 {
            let a = -Double.pi / 2 + Double(k) * Double.pi / 5
            let q = k % 2 == 0 ? big : big * 0.42
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * q, y: c.y + CGFloat(sin(a)) * q)
            if k == 0 {
                p.move(to: pt)
            } else {
                p.addLine(to: pt)
            }
        }
        p.closeSubpath()
        return p
    }
}

/// Noktalı çizgi (satır aralarında ve önder satırlarda)
struct UzayDots: View {
    var color: Color = UzayPal.faint
    var dot: CGFloat = 1.33
    var step: CGFloat = 4.67

    var body: some View {
        GeometryReader { g in
            Path { p in
                var x: CGFloat = 0
                while x + dot <= g.size.width {
                    p.addRect(CGRect(x: x, y: 0, width: dot, height: dot))
                    x += step
                }
            }
            .fill(color)
        }
        .frame(height: dot)
        .accessibilityHidden(true)
    }
}

/// Kesik çizgili çerçeve (izin günleri)
struct UzayDashedBox: View {
    var color: Color = UzayPal.dim

    var body: some View {
        Rectangle()
            .strokeBorder(color, style: StrokeStyle(lineWidth: 0.67, dash: [2, 2]))
            .accessibilityHidden(true)
    }
}

/// Soldan sağa LED göstergesi: önce sönük ray, üstünde yanan dilimler
struct UzayLED: View {
    let fraction: Double
    var color: Color = UzayPal.fill3
    var seg: CGFloat = 2.67
    var gap: CGFloat = 1.33

    var body: some View {
        GeometryReader { g in
            let step = seg + gap
            let total = max(0, Int(g.size.width / step))
            let want = Double(g.size.width) * min(1, max(0, fraction)) / Double(step)
            let lit = fraction <= 0 ? 0 : min(total, max(1, Int(want.rounded())))
            ZStack(alignment: .topLeading) {
                Path { p in
                    for k in 0..<total {
                        p.addRect(CGRect(x: CGFloat(k) * step, y: 0, width: seg, height: g.size.height))
                    }
                }
                .fill(UzayPal.fill1)
                Path { p in
                    for k in 0..<lit {
                        p.addRect(CGRect(x: CGFloat(k) * step, y: 0, width: seg, height: g.size.height))
                    }
                }
                .fill(color)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Başlıklar

/// Sekme sayfasının başlığı: "> SEYİR DEFTERİ_"
struct UzayTabTitle: View {
    let text: String

    var body: some View {
        Text(verbatim: "> \(text)_")
            .font(.pixel(9))
            .foregroundColor(UzayPal.dim)
            .lineLimit(1)
            .frame(width: UzayM.w)
            .position(x: UzayM.w / 2, y: 8.67)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Alt sayfanın başı: geri bağlantısı, büyük başlık ve çizgi. `subtitle` varsa başlığın altında küçük yazı
/// (çizgi aşağı kayar; kayan içerik `tallHeight`'tan başlar).
struct UzayPageHeader: View {
    let back: String
    let title: String
    var subtitle: String? = nil
    let onBack: () -> Void

    /// Alt yazılı başlığın boyu
    static let tallHeight: CGFloat = 54.67

    var body: some View {
        let lineY: CGFloat = subtitle == nil ? 40 : 51.33
        ZStack(alignment: .topLeading) {
            UzayBackLink(label: back, action: onBack)
            Text(verbatim: title)
                .font(.pixel(10))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2.5)
                .frame(width: UzayM.w - 16)
                .position(x: UzayM.w / 2, y: 28)
                .accessibilityAddTraits(.isHeader)
            if let subtitle = subtitle {
                Text(verbatim: subtitle)
                    .font(UzayPal.vt(10.67))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: UzayM.w - 16)
                    .position(x: UzayM.w / 2, y: 42.67)
            }
            Rectangle()
                .fill(UzayPal.line)
                .frame(width: UzayM.w - 9.33, height: 0.67)
                .position(x: UzayM.w / 2, y: lineY)
        }
        .frame(width: UzayM.w, height: subtitle == nil ? UzayM.subTop : Self.tallHeight, alignment: .topLeading)
    }
}

/// "◀ ONUR PANOSU"
struct UzayBackLink: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5.33) {
                UzayTriangle(left: true)
                    .fill(UzayPal.dim)
                    .frame(width: 6.67, height: 9.33)
                Text(verbatim: label)
                    .font(.pixel(8))
                    .foregroundColor(UzayPal.dim)
            }
            .padding(.leading, 6.67)
            .padding(.trailing, 12)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: -6)
        .accessibilityLabel("Geri: " + label.lowercased(with: UzayFmt.tr))
    }
}

/// Bölüm başlığı: "OTURUMLAR ────── 4 KAYIT"
struct UzaySection: View {
    let title: String
    var right: String? = nil

    var body: some View {
        HStack(spacing: 4.67) {
            Text(verbatim: title)
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
                .fixedSize()
            Rectangle()
                .fill(UzayPal.line)
                .frame(height: 0.67)
            if let right {
                Text(verbatim: right)
                    .font(UzayPal.vt(10))
                    .foregroundColor(UzayPal.dim)
                    .fixedSize()
            }
        }
        .padding(.horizontal, UzayM.text)
        .frame(height: 14)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Satırlar

/// "TOPLAM ........ 3 SA 12 DK"
struct UzayLeader: View {
    let label: String
    let value: String
    var size: CGFloat = 12
    var valueColor: Color = UzayPal.bright

    var body: some View {
        HStack(spacing: 4.67) {
            Text(verbatim: label)
                .foregroundColor(UzayPal.text)
                .fixedSize()
            UzayDots()
                .offset(y: 2)
            Text(verbatim: value)
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .font(UzayPal.vt(size))
        .padding(.horizontal, UzayM.text)
        .accessibilityElement(children: .combine)
    }
}

/// Açıklama yazısı (büyük harf, VT323)
struct UzayHelp: View {
    let text: String
    var color: Color = UzayPal.dim
    var size: CGFloat = 10
    var center = false

    var body: some View {
        Text(verbatim: UzayFmt.up(text))
            .font(UzayPal.vt(size))
            .foregroundColor(color)
            .multilineTextAlignment(center ? .center : .leading)
            .lineSpacing(1.33)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: center ? .center : .leading)
    }
}

/// Onay kutusu ve yazısı
struct UzayCheck: View {
    let label: String
    let on: Bool
    var color: Color = UzayPal.text
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7.33) {
                ZStack {
                    Rectangle()
                        .strokeBorder(color, lineWidth: 1)
                    if on {
                        Rectangle()
                            .fill(UzayPal.bright)
                            .padding(2.67)
                    }
                }
                .frame(width: 10, height: 10)
                Text(verbatim: label)
                    .font(UzayPal.vt(12.67))
                    .foregroundColor(color)
                Spacer(minLength: 0)
            }
            .padding(.leading, 8.67)
            .frame(height: 18.67)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label.lowercased(with: UzayFmt.tr))
        .accessibilityValue(on ? "açık" : "kapalı")
        .accessibilityAddTraits(.isToggle)
    }
}

/// Bağlantı satırı: "GİZLİLİK POLİTİKASI ▶"
struct UzayLinkRow: View {
    let label: String

    var body: some View {
        HStack {
            Text(verbatim: label)
                .font(UzayPal.vt(12))
                .foregroundColor(UzayPal.text)
            Spacer(minLength: 4)
            UzayTriangle()
                .fill(UzayPal.text)
                .frame(width: 4.67, height: 7.33)
        }
        .padding(.leading, 8.67)
        .padding(.trailing, 8.67)
        .frame(height: 18)
        .contentShape(Rectangle())
    }
}

// MARK: Düğmeler

enum UzayButtonKind {
    case bright, normal, danger
}

/// Çift çerçeveli düğme
struct UzayButtonStyle: ButtonStyle {
    var kind: UzayButtonKind = .bright
    var height: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        UzayButtonBody(label: configuration.label, kind: kind, height: height, pressed: configuration.isPressed)
    }
}

struct UzayButtonBody<Label: View>: View {
    let label: Label
    let kind: UzayButtonKind
    let height: CGFloat
    let pressed: Bool
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let color: Color
        let inner: Color
        switch kind {
        case .bright:
            color = UzayPal.bright
            inner = UzayPal.line
        case .normal:
            color = UzayPal.text
            inner = UzayPal.line
        case .danger:
            color = UzayPal.red
            inner = UzayPal.redDim
        }
        return label
            .font(UzayPal.vt(12))
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(pressed ? color.opacity(0.2) : Color.clear)
            .overlay(Rectangle().strokeBorder(color, lineWidth: 1))
            .overlay(Rectangle().strokeBorder(inner, lineWidth: 0.67).padding(2.33))
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.4)
    }
}

/// Onur Panosu'ndaki kapılar: simge, yazı, sağda bilgi ve ok
struct UzayDoor<Icon: View, Right: View>: View {
    let label: String
    let spoken: String
    let action: () -> Void
    @ViewBuilder let icon: () -> Icon
    @ViewBuilder let right: () -> Right

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                icon()
                    .frame(width: 20)
                    .padding(.leading, 9.33)
                Text(verbatim: label)
                    .font(UzayPal.vt(14))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.leading, 8)
                Spacer(minLength: 4)
                right()
                UzayTriangle()
                    .fill(UzayPal.text)
                    .frame(width: 6, height: 9.33)
                    .padding(.leading, 8)
                    .padding(.trailing, 9.33)
            }
            .frame(height: 30.67)
            .overlay(Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1))
            .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67).padding(2.33))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, UzayM.box)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: Kayan alan

/// Monitörde kayan içerik: kaydırınca kenarlar yumuşakça kaybolur, sağda ince kaydırma çubuğu.
/// `focus`: açılınca ortaya getirilecek satırın kimliği.
struct UzayScrollArea<Content: View>: View {
    let top: CGFloat
    var focus: String? = nil
    @ViewBuilder let content: () -> Content
    @State var offset: CGFloat = 0
    @State var contentH: CGFloat = 0

    var body: some View {
        let w = UzayM.w
        let viewH = UzayM.h - top
        return ZStack(alignment: .topLeading) {
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    content()
                        .frame(width: w, alignment: .topLeading)
                        .onGeometryChange(for: CGRect.self) { g in
                            g.frame(in: .named("uzayKayan"))
                        } action: { r in
                            offset = -r.minY
                            contentH = r.height
                        }
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .coordinateSpace(.named("uzayKayan"))
                .mask {
                    fadeMask(viewH: viewH)
                }
                .task { @MainActor in
                    guard let target = focus else { return }
                    try? await Task.sleep(nanoseconds: 60_000_000)
                    proxy.scrollTo(target, anchor: .center)
                }
            }
            .frame(width: w, height: viewH)
            .offset(y: top)
            if contentH > viewH + 2 {
                scrollBar(viewH: viewH)
            }
        }
        .frame(width: w, height: UzayM.h, alignment: .topLeading)
    }

    private func fadeMask(viewH: CGFloat) -> some View {
        let fade: CGFloat = 13.33
        let topFade = offset > 0.5 ? fade : 0
        let bottomFade = offset < contentH - viewH - 0.5 ? fade : 0
        return VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: topFade)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: bottomFade)
        }
    }

    private func scrollBar(viewH: CGFloat) -> some View {
        let track = viewH - 4
        let shown = min(1, viewH / max(contentH, 1))
        let start = min(max(0, offset / max(contentH, 1)), 1 - shown)
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(UzayPal.line)
                .frame(width: 1, height: track)
                .offset(x: UzayM.w + 5.33, y: top + 2)
            Rectangle()
                .fill(UzayPal.dim)
                .frame(width: 3, height: track * shown)
                .offset(x: UzayM.w + 4.33, y: top + 2 + track * start)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: Rozet yaması

/// Rozet: çift halkalı yuvarlak yama, ortada rozetin piksel simgesi.
/// Kazanılan dolu ve parlak, kazanılmayan sönük.
struct UzayPatch: View {
    let glyph: String
    let on: Bool
    /// Yarıçap (nokta)
    var radius: CGFloat = 18.67

    var body: some View {
        let ink = on ? UzayPal.dark : UzayPal.faint
        let rects = CoinArt.glyphs[glyph] ?? CoinArt.glyphs["?"] ?? []
        let box = Self.bounds(rects)
        let px = radius * 3
        let unit = CGFloat(max(4, min(9, Int(px * 1.15 / CGFloat(max(box.w, box.h, 1)))))) / 3
        ZStack {
            Circle()
                .fill(on ? UzayPal.fill3 : Color(rgb: 0x0a2612))
            Circle()
                .strokeBorder(on ? UzayPal.bright : UzayPal.line, lineWidth: on ? 1.33 : 1)
            Circle()
                .strokeBorder(on ? UzayPal.fill4 : Color(rgb: 0x184022), lineWidth: 0.67)
                .padding(radius * 0.18)
            Path { p in
                var i = 0
                while i + 3 < rects.count {
                    p.addRect(CGRect(x: CGFloat(rects[i] - box.x) * unit, y: CGFloat(rects[i + 1] - box.y) * unit,
                                     width: CGFloat(rects[i + 2]) * unit, height: CGFloat(rects[i + 3]) * unit))
                    i += 4
                }
            }
            .fill(ink)
            .frame(width: CGFloat(box.w) * unit, height: CGFloat(box.h) * unit)
        }
        .frame(width: radius * 2, height: radius * 2)
        .accessibilityHidden(true)
    }

    /// Simgenin kapladığı hücreler: sol üst köşe ve boy
    static func bounds(_ r: [Int]) -> (x: Int, y: Int, w: Int, h: Int) {
        var x0 = Int.max
        var y0 = Int.max
        var x1 = Int.min
        var y1 = Int.min
        var i = 0
        while i + 3 < r.count {
            x0 = min(x0, r[i])
            y0 = min(y0, r[i + 1])
            x1 = max(x1, r[i] + r[i + 2])
            y1 = max(y1, r[i + 1] + r[i + 3])
            i += 4
        }
        if x0 == Int.max {
            return (0, 0, 1, 1)
        }
        return (x0, y0, x1 - x0, y1 - y0)
    }
}

/// Puan simgesi: yeşil yuvarlak içinde P
struct UzayPointIcon: View {
    var body: some View {
        UzayPatch(glyph: "P", on: true, radius: 9.33)
    }
}

/// Bitirdiklerim bayrağı: direk ve damalı bayrak
struct UzayFlagIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let cx = size.width / 2
            let cy = size.height / 2
            ctx.fill(Path(CGRect(x: cx - 5.33, y: cy - 7.33, width: 1.33, height: 14.67)), with: .color(UzayPal.text))
            let q: CGFloat = 2
            for r in 0..<3 {
                for c in 0..<5 {
                    let col = (r + c) % 2 == 0 ? UzayPal.bright : UzayPal.fill1
                    ctx.fill(Path(CGRect(x: cx - 3.67 + CGFloat(c) * q, y: cy - 7.33 + CGFloat(r) * q, width: q, height: q)),
                             with: .color(col))
                }
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}

/// Rozetler kapısının madalyası: kurdele, sarı yuvarlak ve yıldız
struct UzayMedalIcon: View {
    var body: some View {
        ZStack {
            Path { p in
                p.move(to: CGPoint(x: 3.67, y: 0))
                p.addLine(to: CGPoint(x: 7, y: 0))
                p.addLine(to: CGPoint(x: 9.67, y: 6))
                p.addLine(to: CGPoint(x: 6.33, y: 6))
                p.closeSubpath()
            }
            .fill(Color(rgb: 0xbe8732))
            Path { p in
                p.move(to: CGPoint(x: 12.33, y: 0))
                p.addLine(to: CGPoint(x: 9, y: 0))
                p.addLine(to: CGPoint(x: 6.33, y: 6))
                p.addLine(to: CGPoint(x: 9.67, y: 6))
                p.closeSubpath()
            }
            .fill(UzayPal.amber)
            Circle()
                .fill(UzayPal.amber)
                .frame(width: 10.67, height: 10.67)
                .position(x: 8, y: 9.33)
            UzayStar()
                .fill(UzayPal.dark)
                .frame(width: 6.67, height: 6.67)
                .position(x: 8, y: 9.33)
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}
