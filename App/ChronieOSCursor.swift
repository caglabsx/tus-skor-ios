import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

// MARK: CHRONIE OS fare imleci

/// Dokunulan yere kayan piksel ok; bir buçuk saniye dokunulmazsa kaybolur.
/// Grup işi (kur, katıl, yenile…) sürerken ok kum saatine döner.
/// Ayarlar > Tema > Fare imleci ile kapatılır.
@MainActor
final class OSCursorModel: ObservableObject {
    static let shared = OSCursorModel()

    /// Okun ucu (pencere koordinatı); hiç dokunulmadıysa boş
    @Published private(set) var point: CGPoint?
    @Published private(set) var visible = false
    private var hideTask: Task<Void, Never>?

    func touched(_ p: CGPoint) {
        if visible, point != nil {
            withAnimation(.easeOut(duration: 0.12)) {
                point = p
            }
        } else {
            point = p
            withAnimation(.easeOut(duration: 0.08)) {
                visible = true
            }
        }
        scheduleHide()
    }

    /// Kum saati bitince ok bir an görünür, sonra kaybolur.
    func wake() {
        guard point != nil else { return }
        visible = true
        scheduleHide()
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) {
                self?.visible = false
            }
        }
    }
}

/// Bütün ekranın üstünde, dokunuşları geçiren imleç katmanı
struct OSCursorLayer: View {
    @ObservedObject var model = OSCursorModel.shared
    @ObservedObject var groups = GroupSync.shared
    @AppStorage(SettingsKey.cursor) var enabled = true

    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            let busy = groups.busy > 0
            let p = model.point.map { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }
                ?? CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            if enabled {
                if busy {
                    OSHourglassCursor()
                        .position(x: p.x, y: p.y)
                } else if model.point != nil {
                    OSArrowCursor()
                        .position(x: p.x + OSArrowCursor.size.width / 2, y: p.y + OSArrowCursor.size.height / 2)
                        .opacity(model.visible ? 1 : 0)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: groups.busy) { _, n in
            if n == 0 {
                model.wake()
            }
        }
    }
}

/// İmleç ve kareli gölgesi; çizimin sol üst köşesi imlecin ucu. Dükkândan KALEM ya da EL seçilebilir.
struct OSArrowCursor: View {
    static let unit: CGFloat = 2
    /// En büyük imlecin (16x18) gölgesiyle boyu
    static let size = CGSize(width: 16 * unit + 2 * unit, height: 18 * unit + 2 * unit)
    @AppStorage(ShopChoice.key("imlec")) var choice = "imlec.ok"

    var body: some View {
        let _ = choice
        let s = OSCursorChoice.sprite(ShopChoice.current("imlec"))
        ZStack(alignment: .topLeading) {
            PixelArt(sprite: s.shadow, unit: Self.unit)
                .offset(x: 2 * Self.unit, y: 2 * Self.unit)
            PixelArt(sprite: s.cursor, unit: Self.unit)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }
}

/// Dönen kum saati (yarım saniyede bir ters döner)
struct OSHourglassCursor: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let flip = Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 1
            ZStack(alignment: .topLeading) {
                PixelArt(sprite: .osHourShadow, unit: 2.5)
                    .offset(x: 5, y: 5)
                PixelArt(sprite: flip ? .osHourB : .osHourA, unit: 2.5)
            }
            .frame(width: 34, height: 38, alignment: .topLeading)
        }
    }
}

// MARK: Dokunuşları izlemek

/// Pencereye eklenir: her dokunuşun yerini bildirir ama hiçbir dokunuşu durdurmaz ya da geciktirmez
/// (dokunur dokunmaz "başarısız" olur; düğmeler, kaydırma ve mola oyunu eskisi gibi çalışır).
final class OSTouchSpy: UIGestureRecognizer, UIGestureRecognizerDelegate {
    var onTouch: (@MainActor (CGPoint) -> Void)?

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let t = touches.first, let v = view {
            onTouch?(t.location(in: v))
        }
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}

/// CHRONIE OS ekranı açıkken pencereye dokunuş izleyicisini takar, tema değişince söker.
struct OSTouchSpyInstaller: UIViewRepresentable {
    func makeUIView(context: Context) -> OSTouchSpyView {
        OSTouchSpyView()
    }

    func updateUIView(_ uiView: OSTouchSpyView, context: Context) {}
}

final class OSTouchSpyView: UIView {
    private var spy: OSTouchSpy?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window = window, spy == nil else { return }
        let g = OSTouchSpy(target: nil, action: nil)
        g.onTouch = { p in
            OSCursorModel.shared.touched(p)
        }
        window.addGestureRecognizer(g)
        spy = g
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil, let g = spy {
            g.view?.removeGestureRecognizer(g)
            spy = nil
        }
    }
}
