import SwiftUI

// KAYDIRARAK GERİ (1.4): alt sayfalarda ekranın sol kenarından sağa kaydırınca bir önceki sayfaya dönülür.
// Kaydırılabilir sayfalar yana hareketi kendine aldığı için hareket, ekranın en solundaki boş kenarda
// (sayfanın iç boşluğunun üstünde) duran ince, görünmez bir şeritle yakalanır.

struct SwipeBack: ViewModifier {
    let action: () -> Void
    /// Sayfanın ekran kenarına uzaklığı (ARCADE'de yan boşluk 20)
    var inset: CGFloat = 20

    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            Color.clear
                .frame(width: inset + 8)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .offset(x: -inset)
                .gesture(
                    DragGesture(minimumDistance: 12, coordinateSpace: .global)
                        .onEnded { v in
                            guard v.translation.width > 60,
                                  abs(v.translation.height) < max(60, v.translation.width) else { return }
                            Feedback.shared.tap()
                            action()
                        }
                )
                .accessibilityHidden(true)
        }
    }
}

extension View {
    func swipeBack(_ action: @escaping () -> Void) -> some View {
        modifier(SwipeBack(action: action))
    }
}
