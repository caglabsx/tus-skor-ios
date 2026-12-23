import SwiftUI

// KAYDIRARAK GERİ (1.4): alt sayfa açıkken önceki sayfa arkada çizili kalır (kaydırma konumu da korunur).
// Ekranın sol kenarından sağa kaydırınca üstteki sayfa parmağı takip eder, arkadaki sayfa hafif karanlıktan
// aydınlanarak yerine kayar. Yeterince kaydırıp bırakınca sayfa kapanır, az kaydırınca yerine döner.
// Düğmelerle açılıp kapanırken animasyon yok.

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
    let base: Base
    let top: Top
    @State private var drag: CGFloat = 0
    @State private var closing = false

    init(open: Bool, swipe: Bool = true, inset: CGFloat = 20, edgeOut: CGFloat? = nil,
         backdrop: AnyView = AnyView(Color.black), onBack: @escaping () -> Void,
         @ViewBuilder base: () -> Base, @ViewBuilder top: () -> Top) {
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
                    .offset(x: open ? -w * 0.3 * (1 - p) : 0)
                    .overlay(
                        Color.black
                            .opacity(peeking ? 0.6 * (1 - p) : 0)
                            .padding(.horizontal, -inset)
                            .allowsHitTesting(false)
                    )
                    .opacity(open && !peeking ? 0 : 1)
                    .allowsHitTesting(!open)
                    .accessibilityHidden(open)
                if open {
                    top
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(backdrop.padding(.horizontal, -inset))
                        .overlay(alignment: .leading) {
                            if swipe {
                                edge(w)
                            }
                        }
                        .offset(x: drag)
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
