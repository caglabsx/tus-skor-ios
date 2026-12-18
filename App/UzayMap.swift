import SwiftUI

/// UZAY: Yolculuk haritası. 29 durak aşağıdan yukarı dizilir (Dünya en altta, Andromeda en üstte);
/// gemi "ŞU AN BURADASIN" satırındadır. Açılınca o satıra kayar. Monitörün ekranına çizilir.
struct UzayMapView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    /// TestFlight: sıradaki durağa atlayınca (ana ekrana dönüp kutlamayı göstermek için)
    let onTestJump: () -> Void

    private static let row: CGFloat = 20
    private static let pad: CGFloat = 6.67
    /// Rota çizgisi ve simgelerin ortası
    private static let rx: CGFloat = 21.33
    /// Kayan bölümün üstü
    private static let listTop: CGFloat = 54

    @State private var offset: CGFloat = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 30)) { context in
            let seconds = UzayJourney.seconds(engine.data, now: context.date.ms)
            GeometryReader { geo in
                page(seconds: seconds, size: geo.size)
            }
        }
    }

    private enum Row: Hashable {
        case stop(Int)
        case here(Int)
    }

    /// Yukarıdan aşağı satırlar
    private func rows(_ k: Int) -> [Row] {
        var up: [Row] = []
        for i in 0...UzayJourney.last {
            up.append(.stop(i))
            if i == k && k < UzayJourney.last {
                up.append(.here(k))
            }
        }
        return up.reversed()
    }

    private func page(seconds: Int, size: CGSize) -> some View {
        let k = UzayJourney.position(seconds).index
        let list = rows(k)
        let w = size.width
        let viewH = size.height - Self.listTop
        let contentH = CGFloat(list.count) * Self.row + 2 * Self.pad
        return ZStack(alignment: .topLeading) {
            header(k: k, seconds: seconds, width: w)
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    rowsView(list, k: k, seconds: seconds, width: w, height: contentH)
                        .onGeometryChange(for: CGFloat.self) { g in
                            -g.frame(in: .named("uzayHarita")).minY
                        } action: { v in
                            offset = v
                        }
                }
                .scrollIndicators(.hidden)
                .coordinateSpace(.named("uzayHarita"))
                .mask {
                    fadeMask(viewH: viewH, contentH: contentH)
                }
                .task { @MainActor in
                    try? await Task.sleep(nanoseconds: 60_000_000)
                    proxy.scrollTo(k < UzayJourney.last ? Row.here(k) : Row.stop(k), anchor: .center)
                }
            }
            .frame(width: w, height: viewH)
            .offset(y: Self.listTop)
            scrollBar(viewH: viewH, contentH: contentH, width: w)
        }
        .frame(width: w, height: size.height, alignment: .topLeading)
    }

    // MARK: Üst kısım

    private func header(k: Int, seconds: Int, width w: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Button(action: onBack) {
                HStack(spacing: 5.3) {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 4.67))
                        p.addLine(to: CGPoint(x: 6.67, y: 0))
                        p.addLine(to: CGPoint(x: 6.67, y: 9.33))
                        p.closeSubpath()
                    }
                    .fill(UzayPal.dim)
                    .frame(width: 6.67, height: 9.33)
                    Text("ONUR PANOSU")
                        .font(.pixel(8))
                        .foregroundColor(UzayPal.dim)
                }
                .padding(.leading, 6.67)
                .frame(height: 30, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(y: -6)
            .accessibilityLabel("Onur panosuna dön")
            if BuildKind.isTestFlight {
                Text("TEST: +DURAK")
                    .font(.pixel(8))
                    .foregroundColor(UzayPal.amber)
                    .padding(.trailing, 8)
                    .frame(height: 30)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        UzayJourney.testJump(engine.data, now: Date().ms)
                        Feedback.shared.tap()
                        onTestJump()
                    }
                    .onLongPressGesture(minimumDuration: 1) {
                        UzayJourney.testReset()
                        Feedback.shared.notify(.warning)
                    }
                    .frame(width: w, alignment: .trailing)
                    .offset(y: -6)
                    .accessibilityLabel("Test: sıradaki durağa git")
            }
            Text("YOLCULUK HARİTASI")
                .font(.pixel(10))
                .foregroundColor(UzayPal.bright)
                .uzayGlow(radius: 2.5)
                .position(x: w / 2, y: 28.67)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: "VARILAN DURAK \(k)/\(UzayJourney.last) · \(UzayJourney.mapDuration(seconds))")
                .font(UzayPal.vt(10.7))
                .foregroundColor(UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .uzayGlow(radius: 1.5)
                .frame(width: w - 16)
                .position(x: w / 2, y: 42.67)
            Rectangle()
                .fill(UzayPal.line)
                .frame(width: w - 9.33, height: 0.67)
                .position(x: w / 2, y: 51.33)
        }
        .frame(width: w, height: Self.listTop, alignment: .topLeading)
    }

    // MARK: Satırlar

    private func rowsView(_ list: [Row], k: Int, seconds: Int, width w: CGFloat, height: CGFloat) -> some View {
        let hereIndex = list.firstIndex { (r: Row) -> Bool in
            if case .here = r {
                return true
            }
            return false
        }
        return ZStack(alignment: .topLeading) {
            route(count: list.count, here: hereIndex)
                .frame(width: w, height: height)
            VStack(spacing: 0) {
                ForEach(list, id: \.self) { r in
                    switch r {
                    case .stop(let i):
                        stopRow(i, k: k, width: w)
                            .id(r)
                    case .here(let i):
                        hereRow(i, seconds: seconds, width: w)
                            .id(r)
                    }
                }
            }
            .padding(.vertical, Self.pad)
        }
        .frame(width: w, height: height, alignment: .topLeading)
    }

    /// Rota: simgelerin arasındaki boşluklarda; gemiye kadar düz çizgi, sonrası noktalı
    private func route(count n: Int, here: Int?) -> some View {
        let pad = Self.pad
        let row = Self.row
        let rx = Self.rx
        let solidColor = UzayPal.text
        let dotColor = UzayPal.dim
        return Canvas { ctx, _ in
            for t in 0..<max(0, n - 1) {
                let upper = pad + (CGFloat(t) + 0.5) * row
                let y0 = upper + 8.33
                let y1 = upper + row - 8.33
                // gemiden aşağısı (geçilen yol) düz
                let solid = here.map { t >= $0 } ?? true
                if solid {
                    ctx.fill(Path(CGRect(x: rx - 0.5, y: y0, width: 1, height: y1 - y0)), with: .color(solidColor))
                } else {
                    var y = y0
                    while y < y1 {
                        ctx.fill(Path(CGRect(x: rx - 0.33, y: y, width: 1.33, height: 2)), with: .color(dotColor))
                        y += 4
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func stopRow(_ i: Int, k: Int, width w: CGFloat) -> some View {
        let stop = UzayJourney.stops[i]
        let seen = i <= k
        let next = i == k + 1
        let size = UzayIcons.sizes[stop.icon] ?? (15, 15, 1)
        let right = i == 0 ? "BAŞLANGIÇ" : UzayJourney.hoursText(stop.hours)
        let nameColor = next ? UzayPal.bright : (seen ? UzayPal.text : UzayPal.dim)
        let rightColor = next ? UzayPal.bright : (seen ? UzayPal.dim : UzayPal.faint)
        return ZStack(alignment: .topLeading) {
            Image("UzayIkon-\(stop.icon)-\(seen ? "a" : "d")")
                .resizable()
                .interpolation(.none)
                .frame(width: CGFloat(size.w) * size.unit, height: CGFloat(size.h) * size.unit)
                .position(x: Self.rx, y: Self.row / 2)
            if i > 0 {
                Text(verbatim: "\(i)")
                    .font(UzayPal.vt(9.33))
                    .foregroundColor(seen || next ? UzayPal.dim : UzayPal.faint)
                    .fixedSize()
                    .frame(width: 14, alignment: .leading)
                    .position(x: 37.33 + 7, y: Self.row / 2 + 0.33)
            }
            HStack(spacing: 0) {
                Text(verbatim: stop.name)
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(nameColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .uzayGlow(next ? UzayPal.glow : .clear, radius: 1.5)
                Spacer(minLength: 6)
                if seen && i > 0 {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 5))
                        p.addLine(to: CGPoint(x: 2, y: 7.33))
                        p.addLine(to: CGPoint(x: 6, y: 2.33))
                    }
                    .stroke(UzayPal.text, lineWidth: 1.33)
                    .frame(width: 6, height: 9)
                    .padding(.trailing, 5.33)
                }
                Text(verbatim: right)
                    .font(UzayPal.vt(10))
                    .foregroundColor(rightColor)
                    .fixedSize()
            }
            .frame(width: w - 50.67 - 8, height: Self.row)
            .offset(x: 50.67, y: 0.33)
        }
        .frame(width: w, height: Self.row, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(stopSpoken(i, k: k))
    }

    private func stopSpoken(_ i: Int, k: Int) -> String {
        let stop = UzayJourney.stops[i]
        if i == 0 {
            return "\(stop.name), başlangıç"
        }
        let state = i <= k ? "varıldı" : (i == k + 1 ? "sıradaki durak" : "henüz varılmadı")
        return "\(i). durak, \(stop.name), \(stop.hours) saat, \(state)"
    }

    private func hereRow(_ i: Int, seconds: Int, width w: CGFloat) -> some View {
        let next = UzayJourney.stops[min(i + 1, UzayJourney.last)]
        let rem = UzayJourney.remaining(seconds) ?? 0
        let goal = "\(next.dative) \(UzayJourney.mapDuration(rem, roundUp: true))"
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .strokeBorder(UzayPal.dim, lineWidth: 0.67)
                .frame(width: w - 5.33, height: 17.33)
                .position(x: w / 2, y: Self.row / 2)
            PixelArt(sprite: .uzayShip, unit: 0.6667)
                .frame(width: 4.67, height: 13.33)
                .position(x: Self.rx, y: Self.row / 2 - 1.67)
            HStack(spacing: 6) {
                Text("ŞU AN BURADASIN")
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(UzayPal.bright)
                    .lineLimit(1)
                    .uzayGlow(radius: 1.5)
                Spacer(minLength: 4)
                Text(verbatim: goal)
                    .font(UzayPal.vt(10))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: w - 37.33 - 8, height: Self.row)
            .offset(x: 37.33, y: 0.33)
        }
        .frame(width: w, height: Self.row, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Şu an buradasın. \(goal.lowercased(with: Locale(identifier: "tr_TR"))) kaldı")
    }

    // MARK: Kaydırma

    /// Kaydırılınca üst ve alt kenarlar yumuşakça kaybolur
    private func fadeMask(viewH: CGFloat, contentH: CGFloat) -> some View {
        let fade: CGFloat = 13.33
        let top = offset > 0.5 ? fade : 0
        let bottom = offset < contentH - viewH - 0.5 ? fade : 0
        return VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: top)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: bottom)
        }
    }

    private func scrollBar(viewH: CGFloat, contentH: CGFloat, width w: CGFloat) -> some View {
        let track = viewH - 4
        let shown = min(1, viewH / max(contentH, 1))
        let start = min(max(0, offset / max(contentH, 1)), 1 - shown)
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(UzayPal.line)
                .frame(width: 1, height: track)
                .offset(x: w + 5.33, y: Self.listTop + 2)
            Rectangle()
                .fill(UzayPal.dim)
                .frame(width: 3, height: track * shown)
                .offset(x: w + 4.33, y: Self.listTop + 2 + track * start)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
