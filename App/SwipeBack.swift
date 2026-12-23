import SwiftUI

// KAYDIRARAK GERİ (1.4): alt sayfa açıkken önceki sayfa arkada çizili kalır (kaydırma konumu da korunur).
// Ekranın sol kenarından sağa kaydırınca üstteki sayfa parmağı takip eder, arkadaki sayfa hafif karanlıktan
// aydınlanarak yerine kayar. Yeterince kaydırıp bırakınca sayfa kapanır, az kaydırınca yerine döner.
// Düğmelerle açılıp kapanırken animasyon yok.

/// Temaya göre kaydırma: ARCADE iPhone gibi (arkadaki sayfa soldan kayar ve aydınlanır), CHRONIE OS'ta pencere
/// elle kenara çekilir (arkadaki pencere kımıldamaz, başlığı gri), UZAY'da üstteki sayfa fosfor gibi söner,
/// arkadaki ekran açılır gibi parlar ve bırakınca kısa bir CRT titremesi olur.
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
    /// Üstteki sayfanın arka planı (arkadaki sayfa görünmesin diye)
    var backdrop: AnyView = AnyView(Color.black)
    var style: NavStyle = .slide
    @State private var flash = false
    let base: Base
    let top: Top
    @State private var drag: CGFloat = 0
    @State private var closing = false

    init(open: Bool, swipe: Bool = true, inset: CGFloat = 20, edgeOut: CGFloat? = nil,
         backdrop: AnyView = AnyView(Color.black), style: NavStyle = .slide, onBack: @escaping () -> Void,
         @ViewBuilder base: () -> Base, @ViewBuilder top: () -> Top) {
        self.style = style
        self.open = open
        self.swipe = swipe
        self.inset = inset
        self.edgeOut = edgeOut ?? inset
        self.backdrop = backdrop
        self.onBack = onBack
        self.base = base()
        self.top = top()
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width + max(inset, edgeOut)
            let p = min(1, max(0, drag / w))
            let peeking = open && drag > 0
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
                        .offset(x: drag)
                }
                if flash {
                    UzayPal.bright
                        .opacity(0.14)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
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
            .contentShape(Rectangle())
            .offset(x: -edgeOut)
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .onChanged { v in
                        guard !closing else { return }
                        drag = max(0, v.translation.width)
                    }
                    .onEnded { v in
                        guard !closing else { return }
                        let go = v.translation.width > w * 0.35 || v.predictedEndTranslation.width > w * 0.7
                        if go {
                            closing = true
                            withAnimation(.easeOut(duration: 0.18)) {
                                drag = w
                            } completion: {
                                var t = Transaction()
                                t.disablesAnimations = true
                                withTransaction(t) {
                                    onBack()
                                    drag = 0
                                    closing = false
                                    flash = style == .crt
                                }
                                if style == .crt {
                                    // Kısa CRT titremesi
                                    withAnimation(.easeOut(duration: 0.22).delay(0.05)) {
                                        flash = false
                                    }
                                }
                                Feedback.shared.tap()
                            }
                        } else {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                drag = 0
                            }
                        }
                    }
            )
            .accessibilityHidden(true)
    }
}
