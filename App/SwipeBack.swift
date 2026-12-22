import SwiftUI

// KAYDIRARAK GERİ (1.4): alt sayfalarda ekranın sol kenarından sağa kaydırınca bir önceki sayfaya dönülür.

struct SwipeBack: ViewModifier {
    let action: () -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global)
                .onEnded { v in
                    // Sol kenardan başlayan, belirgin biçimde sağa giden kaydırma
                    guard v.startLocation.x < 50, v.translation.width > 80,
                          abs(v.translation.height) < v.translation.width * 0.6 else { return }
                    Feedback.shared.tap()
                    action()
                }
        )
    }
}

extension View {
    func swipeBack(_ action: @escaping () -> Void) -> some View {
        modifier(SwipeBack(action: action))
    }
}
