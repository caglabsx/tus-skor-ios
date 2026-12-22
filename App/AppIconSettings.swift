import SwiftUI

// UYGULAMA SİMGESİ (1.3): simgeler temalarıyla gelir ve AYARLAR'dan seçilir. Klasik ve Arcade herkese açık,
// Chronie OS ve Uzay simgeleri o temayı alınca açılır.

/// Simgelerin listesi ve seçimi (üç temada ortak)
@MainActor
enum AppIconPicker {
    static var items: [ShopItem] {
        ShopItems.simge
    }

    static func pick(_ it: ShopItem, onLocked: (String) -> Void) {
        if ShopChoice.usable(it) {
            ShopEffects.use(it)
        } else if let theme = AppIconChoice.theme(it.id) {
            onLocked(theme)
        }
    }
}

/// Bir simge: küçük resim ve adı; seçiliyse çerçeveli, kilitliyse soluk
private struct IconCell<Label: View>: View {
    let item: ShopItem
    let look: ShopLook
    let selected: Bool
    let usable: Bool
    let ring: Color
    let side: CGFloat
    @ViewBuilder let label: () -> Label

    var body: some View {
        VStack(spacing: 6) {
            ShopItemPreview(item: item, look: look, side: side)
                .padding(3)
                .overlay(Rectangle().strokeBorder(selected ? ring : Color.clear, lineWidth: 2))
                .opacity(usable ? 1 : 0.35)
            label()
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

// MARK: ARCADE

struct IconSettingsBox: View {
    @AppStorage(ShopChoice.key("simge")) private var choice = "simge.klasik"
    let onLocked: (String) -> Void

    init(onLocked: @escaping (String) -> Void) {
        self.onLocked = onLocked
    }

    var body: some View {
        let _ = choice
        let current = ShopChoice.current("simge")
        VStack(spacing: 10) {
            Text("UYGULAMA SİMGESİ")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            HStack(spacing: 6) {
                ForEach(AppIconPicker.items, id: \.id) { it in
                    let usable = ShopChoice.usable(it)
                    Button {
                        AppIconPicker.pick(it, onLocked: onLocked)
                    } label: {
                        IconCell(item: it, look: .arcade, selected: current == it.id, usable: usable, ring: Pal.yellow,
                                 side: 52) {
                            Text(verbatim: usable ? it.name : "KİLİTLİ")
                                .font(.pixel(6))
                                .foregroundColor(current == it.id ? Pal.yellow : Pal.grey)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(it.osName + (current == it.id ? ", seçili" : (usable ? "" : ", temasıyla açılır")))
                }
            }
            Text("Chronie OS ve Uzay simgeleri temalarıyla gelir. Simge değişince iPhone kısa bir bilgi gösterir.")
                .font(.custom("VT323-Regular", fixedSize: 20))
                .foregroundColor(Color(rgb: 0xb8b8d0))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
    }
}

// MARK: CHRONIE OS

struct OSIconSettingsBox: View {
    @AppStorage(ShopChoice.key("simge")) private var choice = "simge.klasik"
    let onLocked: (String) -> Void

    init(onLocked: @escaping (String) -> Void) {
        self.onLocked = onLocked
    }

    var body: some View {
        let _ = choice
        let current = ShopChoice.current("simge")
        OSGroupBox(title: "Uygulama simgesi") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(AppIconPicker.items, id: \.id) { it in
                        let usable = ShopChoice.usable(it)
                        Button {
                            AppIconPicker.pick(it, onLocked: onLocked)
                        } label: {
                            IconCell(item: it, look: .os, selected: current == it.id, usable: usable, ring: OSPal.navy,
                                     side: 50) {
                                Text(verbatim: usable ? it.osName : "Kilitli")
                                    .font(OSPal.text(18))
                                    .foregroundColor(current == it.id ? OSPal.navy : OSPal.label)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(it.osName + (current == it.id ? ", seçili" : (usable ? "" : ", temasıyla açılır")))
                    }
                }
                OSHelpText(text: "Chronie OS ve Uzay simgeleri temalarıyla gelir.")
            }
        }
    }
}

// MARK: UZAY

struct UzayIconSettings: View {
    @AppStorage(ShopChoice.key("simge")) private var choice = "simge.klasik"
    let onLocked: (String) -> Void

    init(onLocked: @escaping (String) -> Void) {
        self.onLocked = onLocked
    }

    var body: some View {
        let _ = choice
        let current = ShopChoice.current("simge")
        VStack(alignment: .leading, spacing: 0) {
            UzaySection(title: "UYGULAMA SİMGESİ")
                .padding(.top, 12)
            HStack(spacing: 4) {
                ForEach(AppIconPicker.items, id: \.id) { it in
                    let usable = ShopChoice.usable(it)
                    Button {
                        Feedback.shared.tap()
                        AppIconPicker.pick(it, onLocked: onLocked)
                    } label: {
                        IconCell(item: it, look: .uzay, selected: current == it.id, usable: usable,
                                 ring: UzayPal.bright, side: 42) {
                            Text(verbatim: usable ? it.name : "KİLİTLİ")
                                .font(UzayPal.vt(10.67))
                                .foregroundColor(current == it.id ? UzayPal.bright : UzayPal.dim)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(it.osName + (current == it.id ? ", seçili" : (usable ? "" : ", temasıyla açılır")))
                }
            }
            .padding(.horizontal, UzayM.box)
            .padding(.top, 6)
            UzayHelp(text: "Chronie OS ve Uzay simgeleri temalarıyla gelir.")
                .padding(.horizontal, UzayM.text)
                .padding(.top, 4)
        }
    }
}
