import SwiftUI

// KAYDIRARAK GERİ (1.4): alt sayfa açıkken önceki sayfa arkada çizili kalır (kaydırma konumu da korunur).
// Ekranın sol kenarından sağa kaydırınca sayfa temaya göre geri gider. Yeterince kaydırıp bırakınca sayfa
// kapanır, az kaydırınca yerine döner. Düğmelerle açılıp kapanırken animasyon yok.

/// Temaya göre kaydırma:
/// - ARCADE: iPhone gibi; üstteki sayfa parmağı takip eder, arkadaki sayfa soldan kayar ve aydınlanır.
/// - CHRONIE OS: klasik Mac gibi; pencere yerinde durur, parmağı noktalı bir "hayalet çerçeve" takip eder.
///   Bırakınca pencere küçülen çizgilerle kapanır.
/// - UZAY: üstteki sayfa monitörün içinde hafifçe kayıp fosfor gibi söner, arkadaki ekran parlar,
///   kapanınca kısa bir CRT titremesi olur. Hiçbir şey monitörün dışına taşmaz.
enum NavStyle {
    case slide, window, crt
}

struct NavLayer<Base: View, Top: View>: View {
    let open: Bool
    let onBack: () -> Void
    /// Üstteki sayfanın kendi içinde başka bir alt sayfa açıksa kenar şeridi o sayfaya bırakılır
    var swipe: Bool = true
    /// Sayfanın ekran kenarına uzaklığı (ARCADE'de yan boşluk 20): arka plan ve karartma bu kadar taşar
    var inset: CGFloat = 20
    /// Kenar şeridinin sayfanın dışına taşan kısmı
    var edgeOut: CGFloat = 20
    /// Kenar şeridinin sayfanın üstüne ve altına taşan kısmı (UZAY'da monitörün yanındaki çerçeve)
    var edgeExtend: (top: CGFloat, bottom: CGFloat) = (0, 0)
    /// Üstteki sayfanın arka planı (arkadaki sayfa görünmesin diye)
    var backdrop: AnyView = AnyView(Color.black)
    var style: NavStyle = .slide
    let base: Base
    let top: Top
    @State private var drag: CGFloat = 0
    @State private var closing = false
    /// Kapanma sırası: kapanma tamamlanınca (ya da güvenlik süresi dolunca) yalnızca bir kez onBack çağrılır
    @State private var closeID = 0
    @State private var flash = false
    /// CHRONIE OS: pencere kapanırken küçülen çizgilerin başladığı kayma
    @State private var zoom: CGFloat?

    init(open: Bool, swipe: Bool = true, inset: CGFloat = 20, edgeOut: CGFloat? = nil,
         edgeExtend: (top: CGFloat, bottom: CGFloat) = (0, 0),
         backdrop: AnyView = AnyView(Color.black), style: NavStyle = .slide, onBack: @escaping () -> Void,
         @ViewBuilder base: () -> Base, @ViewBuilder top: () -> Top) {
        self.style = style
        self.open = open
        self.swipe = swipe
        self.inset = inset
        self.edgeOut = edgeOut ?? inset
        self.edgeExtend = edgeExtend
        self.backdrop = backdrop
        self.onBack = onBack
        self.base = base()
        self.top = top()
    }

    /// Üstteki sayfanın parmakla kayması
    private var topShift: CGFloat {
        switch style {
        case .slide: drag
        case .window: 0
        case .crt: drag * 0.25
        }
    }

    var body: some View {
        GeometryReader { g in
            // Kapanma mesafesi sayfanın genişliğine göre; geniş kenar şeridi kaydırmayı zorlaştırmaz
            let w = g.size.width + max(inset, min(edgeOut, 20))
            let p = min(1, max(0, drag / w))
            let peeking = open && drag > 0 && style != .window
            ZStack {
                base
                    .offset(x: open && style == .slide ? -w * 0.3 * (1 - p) : 0)
                    .overlay(
                        Color.black
                            .opacity(peeking && style == .slide ? 0.6 * (1 - p) : 0)
                            .padding(.horizontal, -inset)
                            .allowsHitTesting(false)
                    )
                    .opacity(open && !peeking ? 0 : (open && style == .crt ? 0.25 + 0.75 * p : 1))
                    .environment(\.osWindowInactive, open && style == .window)
                    .allowsHitTesting(!open)
                    .accessibilityHidden(open)
                if open {
                    top
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(backdrop.padding(.horizontal, -inset))
                        .opacity(style == .crt ? 1 - 0.85 * p : 1)
                        .overlay(alignment: .leading) {
                            if swipe {
                                edge(w)
                            }
                        }
                        .offset(x: topShift)
                }
                if style == .window && open && drag > 0 {
                    OSDragOutline()
                        .offset(x: drag)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if let z = zoom {
                    OSZoomRects(shift: z)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if flash {
                    UzayPal.bright
                        .opacity(0.14)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .clippedIf(style == .crt)
        }
        .onChange(of: open) { _, _ in
            drag = 0
            closing = false
        }
    }

    private func edge(_ w: CGFloat) -> some View {
        Color.clear
            .frame(width: edgeOut + 12)
            .frame(maxHeight: .infinity)
            .padding(.top, -edgeExtend.top)
            .padding(.bottom, -edgeExtend.bottom)
            .contentShape(Rectangle())
            .offset(x: -edgeOut)
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .onChanged { v in
                        guard !closing else { return }
                        drag = min(w, max(0, v.translation.width))
                    }
                    .onEnded { v in
                        guard !closing else { return }
                        let go = v.translation.width > w * 0.35 || v.predictedEndTranslation.width > w * 0.7
                        if go {
                            close(w)
                        } else {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                drag = 0
                            }
                        }
                    }
            )
            .accessibilityHidden(true)
    }

    private func close(_ w: CGFloat) {
        closing = true
        closeID += 1
        let id = closeID
        if style == .window {
            // Pencere yerinde; çerçevenin bırakıldığı yerden küçülen çizgilerle kapanır
            let at = drag
            finish(id, zoomFrom: at)
            return
        }
        withAnimation(.easeOut(duration: 0.18)) {
            drag = w
        } completion: {
            finish(id)
        }
        // Güvenlik: animasyonun bitişi herhangi bir sebeple bildirilmezse sayfa yine kapanır
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            finish(id)
        }
    }

    private func finish(_ id: Int, zoomFrom: CGFloat? = nil) {
        guard closing, closeID == id else { return }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            onBack()
            drag = 0
            closing = false
            flash = style == .crt
            zoom = zoomFrom
        }
        if style == .crt {
            // Kısa CRT titremesi
            withAnimation(.easeOut(duration: 0.22).delay(0.05)) {
                flash = false
            }
        }
        if zoomFrom != nil {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(320))
                if zoom == zoomFrom {
                    zoom = nil
                }
            }
        }
        Feedback.shared.tap()
    }
}

private extension View {
    @ViewBuilder
    func clippedIf(_ on: Bool) -> some View {
        if on {
            clipped()
        } else {
            self
        }
    }
}

/// CHRONIE OS: sürüklenen pencerenin noktalı hayalet çerçevesi (klasik Mac'te pencere böyle sürüklenirdi)
struct OSDragOutline: View {
    var body: some View {
        ZStack {
            Rectangle()
                .strokeBorder(Color.black, style: StrokeStyle(lineWidth: 2, dash: [2, 2]))
            Rectangle()
                .strokeBorder(Color.white, style: StrokeStyle(lineWidth: 2, dash: [2, 2], dashPhase: 2))
        }
    }
}

/// CHRONIE OS: pencere kapanırken çerçeveden ortaya doğru küçülen çizgiler
struct OSZoomRects: View {
    let shift: CGFloat
    @State private var start = Date()
    private let duration = 0.26

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = min(1, timeline.date.timeIntervalSince(start) / duration)
            Canvas { ctx, size in
                let r = CGRect(origin: .zero, size: size).offsetBy(dx: shift, dy: 0)
                for i in 0..<4 {
                    let s = 1 - CGFloat(t) - CGFloat(i) * 0.14
                    guard s > 0.05, s <= 1 else { continue }
                    let rect = CGRect(x: r.midX - r.width * s / 2, y: r.midY - r.height * s / 2,
                                      width: r.width * s, height: r.height * s)
                    ctx.stroke(Path(rect), with: .color(.black),
                               style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                }
            }
        }
    }
}
