import SwiftUI

// MARK: DÜKKAN (CHRONIE OS)

/// Puan, bölümler ve (yalnızca TestFlight'ta) test puanı düğmesi
struct OSShopView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onThemes: () -> Void
    let onCategory: (String) -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            let week = engine.shopWeekGain(at: context.date)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    pointsField(balance: balance, week: week)
                        .padding(.top, 8)
                    OSSectionLabel(title: "Bölümler")
                        .padding(.top, 14)
                    list
                        .padding(.top, 4)
                    OSSectionLabel(title: "Puan nasıl kazanılır")
                        .padding(.top, 14)
                    rules
                        .padding(.top, 4)
                    if BuildKind.isTestFlight {
                        OSWideButton(icon: .osPlus, title: "100 test puanı ekle", height: 40) {
                            engine.addTestPoints(100)
                            Feedback.shared.tap()
                        }
                        .padding(.top, 12)
                        OSHelpText(text: "Bu düğme yalnızca TestFlight'ta görünür.", color: OSPal.inkDim, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func pointsField(balance: Int, week: Int) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Puanın")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.inkDim)
                PixelArt(sprite: OSDigits.sprite("\(balance)"), unit: 5)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 8) {
                Text(verbatim: "Rozetlerden +\(engine.badgePoints)")
                    .foregroundColor(OSPal.navy)
                Text(verbatim: "Bu hafta +\(week)")
                    .foregroundColor(OSPal.green)
            }
            .font(OSPal.text(22))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.top, 14)
        }
        .padding(EdgeInsets(top: 8, leading: 8, bottom: 10, trailing: 10))
        .frame(maxWidth: .infinity)
        .osField()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puanın \(balance). Rozetlerden \(engine.badgePoints) puan. Bu hafta \(week) puan kazandın.")
    }

    /// Puan nasıl kazanılır: günlük saat çarpanı ve rozetler
    private var rules: some View {
        VStack(spacing: 0) {
            ForEach(0..<PointRules.lines.count, id: \.self) { i in
                let line = PointRules.lines[i]
                OSLeaderRow(label: OSFmt.sentence(line.0), value: OSFmt.sentence(line.1), size: 22)
                    .frame(height: 30)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .osField()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PointRules.spoken)
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                OSHeaderCell(title: "Bölüm")
                OSHeaderCell(title: "Fiyat", alignment: .trailing)
                    .frame(width: 92)
                OSHeaderCell(title: "Alınan", alignment: .trailing)
                    .frame(width: 70)
            }
            .frame(height: 24)
            .accessibilityHidden(true)
            ForEach(ShopCatalog.categories) { cat in
                row(cat)
            }
        }
        .padding(2)
        .osField()
    }

    private func row(_ cat: ShopCatalog.Category) -> some View {
        let owned = ShopCatalog.ownedCount(cat, engine: engine)
        return Button {
            if cat.id == "temalar" {
                onThemes()
            } else {
                onCategory(cat.id)
            }
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    PixelArt(sprite: .shopIcon(cat.icon, os: true), unit: 1.5)
                        .padding(.leading, 7)
                    Text(verbatim: cat.osName)
                        .foregroundColor(cat.open ? OSPal.ink : OSPal.inkDim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.leading, 7)
                    Spacer(minLength: 4)
                    if cat.open {
                        Text(verbatim: "\(cat.price) puan")
                            .foregroundColor(OSPal.inkDim)
                            .fixedSize()
                        Text(verbatim: "\(owned)/\(cat.total)")
                            .foregroundColor(owned > 0 ? OSPal.ink : OSPal.inkDim)
                            .frame(width: 48, alignment: .trailing)
                    } else {
                        Text("Yakında")
                            .foregroundColor(OSPal.inkDim)
                            .fixedSize()
                    }
                    PixelArt(sprite: .osPlay, unit: 2, tint: cat.open ? OSPal.ink : OSPal.inkDim)
                        .padding(.leading, 8)
                        .padding(.trailing, 8)
                }
                .font(OSPal.text(21))
                .frame(height: 29)
                Rectangle().fill(OSPal.rowLine).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!cat.open)
        .accessibilityLabel(cat.open ? "\(cat.osName), \(cat.price) puan, \(owned) / \(cat.total)" as String
                                     : "\(cat.osName), yakında" as String)
    }
}

// MARK: TEMALAR (CHRONIE OS)

struct OSShopThemesView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.arcade.rawValue
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: "Puanın \(balance)")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.ink)
                        .padding(.top, 8)
                        .padding(.leading, 4)
                    ForEach(ShopCatalog.themes) { t in
                        OSGroupBox(title: t.osName) {
                            card(t, balance: balance)
                        }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ t: ShopCatalog.Theme, balance: Int) -> some View {
        let selected = AppTheme.effective(themeRaw).rawValue == t.theme
        return HStack(alignment: .top, spacing: 12) {
            Image(t.image)
                .resizable()
                .interpolation(.medium)
                .aspectRatio(contentMode: .fill)
                .frame(width: 60, height: 130)
                .clipped()
                .padding(2)
                .osSunken()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                OSHelpText(text: t.info, size: 22, color: OSPal.ink)
                Spacer(minLength: 4)
                footer(t, selected: selected, balance: balance)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 134)
    }

    @ViewBuilder
    private func footer(_ t: ShopCatalog.Theme, selected: Bool, balance: Int) -> some View {
        let owned = t.shopID.map { engine.owns($0) } ?? true
        if selected {
            HStack(spacing: 8) {
                PixelArt(sprite: .osCheck, unit: 2)
                Text("Seçili")
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.navy)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t.osName) seçili")
        } else if owned {
            OSWideButton(icon: nil, title: "Kullan", height: 36) {
                themeRaw = t.theme
                Feedback.shared.tap()
            }
            .accessibilityLabel("\(t.osName) temasını kullan")
        } else if t.soon {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "\(t.price) puan")
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                Text("Yakında")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.inkDim)
            }
            .accessibilityElement(children: .combine)
        } else if balance >= t.price, let id = t.shopID {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "\(t.price) puan")
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                OSWideButton(icon: nil, title: "Satın al…", isDefault: true, height: 36) {
                    onDialog(.buy(id))
                }
                .accessibilityLabel("\(t.osName) temasını \(t.price) puana satın al")
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "\(t.price) puan")
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                OSProgressBar(fraction: Double(balance) / Double(max(1, t.price)))
                Text(verbatim: "\(balance)/\(t.price) · \(ShopText.needed(t.price - balance, os: true))")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t.price) puan. Puanın \(balance). \(ShopText.needed(t.price - balance, os: true)) çalışınca alabilirsin.")
        }
    }
}

/// Çökük alanın içinde lacivert bloklar
struct OSProgressBar: View {
    let fraction: Double

    var body: some View {
        let on = Int((min(1, max(0, fraction)) * 16).rounded())
        HStack(spacing: 2) {
            ForEach(0..<16, id: \.self) { i in
                Rectangle()
                    .fill(i < on ? OSPal.navy : Color.clear)
                    .frame(height: 10)
            }
        }
        .padding(3)
        .osField()
        .accessibilityHidden(true)
    }
}

// MARK: Pencereler (CHRONIE OS)

struct OSBuyDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let itemID: String
    let onClose: () -> Void

    var body: some View {
        let t = ShopCatalog.theme(shopID: itemID)
        let it = ShopItems.item(itemID)
        let price = t?.price ?? it?.price ?? 0
        let balance = engine.shopBalance(at: Date())
        OSDialogWindow(title: "SATIN AL", icon: .osBag, onClose: onClose) {
            VStack(spacing: 10) {
                if t == nil, let it = it {
                    ShopItemPreview(item: it, look: .os, side: 72)
                        .background(OSPal.paper)
                        .osSunken()
                }
                if let t {
                    Image(t.image)
                        .resizable()
                        .interpolation(.medium)
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 60, height: 130)
                        .clipped()
                        .padding(2)
                        .osSunken()
                        .accessibilityHidden(true)
                }
                VStack(spacing: 2) {
                    Text(verbatim: "\(t?.osName ?? it?.osName ?? "") alınsın mı?")
                        .font(OSPal.text(28))
                        .foregroundColor(OSPal.ink)
                    Text(verbatim: t != nil ? "Tema" : (ShopCatalog.category(it?.cat ?? "")?.osName ?? ""))
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.inkDim)
                }
                .accessibilityElement(children: .combine)
                VStack(spacing: 4) {
                    OSLeaderRow(label: "Fiyat", value: "\(price) puan", size: 26)
                    OSLeaderRow(label: "Kalan puanın", value: "\(max(0, balance - price)) puan", size: 26)
                }
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: "Satın al", isDefault: true, disabled: balance < price || engine.owns(itemID), action: {
                        if engine.buy(itemID, price: price) {
                            Feedback.shared.fire(.badge)
                        }
                        onClose()
                    }),
                ])
            }
        }
    }
}
