import SwiftUI

// Dükkân bölümlerinin sayfaları (ARCADE, CHRONIE OS, UZAY).

/// Ürün kartlarının ortak hesapları
@MainActor
enum ShopPage {
    /// Seçili mi. Uygulama simgesi de seçim kaydından okunur: iPhone simgeyi biraz geç değiştirdiği için
    /// SEÇİLİ yazısı KULLAN'a basınca hemen görünsün.
    static func selected(_ it: ShopItem) -> Bool {
        guard let slot = it.slot else { return false }
        return ShopChoice.current(slot) == it.id
    }

    static func owned(_ it: ShopItem, engine: StopwatchEngine) -> Bool {
        it.free || engine.owns(it.id)
    }

    /// "HER BİRİ 150 PUAN"
    static func subtitle(_ cat: String, os: Bool) -> String {
        let price = ShopCatalog.category(cat)?.price ?? ""
        let s = price == "0" ? "Chronie OS'la bedava" : "Her biri \(price) puan"
        return os ? s : s.uppercased(with: Locale(identifier: "tr_TR"))
    }

    /// Bölümün altındaki not
    static func note(_ cat: String) -> String? {
        switch cat {
        case "simge": return "Simge değişince iPhone kısa bir bilgi gösterir."
        case "profil", "cerceve": return "Gruplarda adının yanında herkes görür."
        case "unvan": return "Gruplarda adının altında herkes görür."
        default: return nil
        }
    }
}

// MARK: ARCADE

struct ShopItemsScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let category: String
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var refresh = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            let _ = refresh
            ScrollView {
                VStack(spacing: 12) {
                    HStack {
                        BackLink(label: "ÖDÜL DÜKKANI", action: onBack)
                        Spacer()
                    }
                    VStack(spacing: 10) {
                        ShadowText(text: ShopCatalog.category(category)?.name ?? "", size: 14, color: Pal.yellow,
                                   shadow: Pal.red, offset: 2)
                        Text(verbatim: "PUANIN \(balance) · " + ShopPage.subtitle(category, os: false))
                            .font(.pixel(8))
                            .foregroundColor(Pal.cyan)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.bottom, 2)
                    ForEach(ShopItems.items(category)) { it in
                        card(it, balance: balance)
                    }
                    if let note = ShopPage.note(category) {
                        ArcadeNote(text: note)
                            .padding(.horizontal, 4)
                    }
                    if category == "unvan" {
                        EarnedTitlesBox(onChange: { refresh += 1 })
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ it: ShopItem, balance: Int) -> some View {
        let selected = ShopPage.selected(it)
        return HStack(alignment: .top, spacing: 12) {
            ShopItemPreview(item: it, look: .arcade)
                .frame(width: 60, height: 60)
                .background(Color(rgb: 0x05050e))
                .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 2))
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: it.name)
                    .font(.pixel(10))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: it.info)
                    .font(.custom("VT323-Regular", fixedSize: 19))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .fixedSize(horizontal: false, vertical: true)
                footer(it, selected: selected, balance: balance)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8), line: selected ? Pal.yellow : Pal.boxLine)
    }

    @ViewBuilder
    private func footer(_ it: ShopItem, selected: Bool, balance: Int) -> some View {
        let owned = ShopPage.owned(it, engine: engine)
        HStack(spacing: 10) {
            if selected {
                HStack(spacing: 8) {
                    PixelArt(sprite: .shopCheck, unit: 2)
                    Text("SEÇİLİ")
                        .font(.pixel(9))
                        .foregroundColor(Pal.green)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(it.osName) seçili")
            } else if owned && it.slot != nil {
                Button("KULLAN") {
                    ShopEffects.use(it)
                    refresh += 1
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .accessibilityLabel("\(it.osName) kullan")
            } else if owned {
                Text(it.free ? "ÜCRETSİZ" : "ALINDI")
                    .font(.pixel(9))
                    .foregroundColor(Pal.green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if balance >= it.price {
                Text(verbatim: "\(it.price) P")
                    .font(.pixel(10))
                    .foregroundColor(Pal.yellow)
                    .fixedSize()
                Button("SATIN AL") {
                    onDialog(.buy(it.id))
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .accessibilityLabel("\(it.osName), \(it.price) puana satın al")
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: "\(it.price) PUAN")
                        .font(.pixel(9))
                        .foregroundColor(Pal.yellow)
                    ProgressCells(fraction: Double(balance) / Double(max(1, it.price)))
                    Text(verbatim: ShopText.needed(it.price - balance, os: false))
                        .font(.pixel(7))
                        .foregroundColor(Pal.grey)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(it.price) puan. \(ShopText.needed(it.price - balance, os: true)) çalışınca alabilirsin.")
            }
        }
    }
}

// MARK: CHRONIE OS

struct OSShopItemsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let category: String
    let onDialog: (AppDialog) -> Void
    @State var refresh = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            let _ = refresh
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: "Puanın \(balance) · " + ShopPage.subtitle(category, os: true))
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.ink)
                        .padding(.top, 8)
                        .padding(.leading, 4)
                    ForEach(ShopItems.items(category)) { it in
                        OSGroupBox(title: it.osName) {
                            card(it, balance: balance)
                        }
                    }
                    if let note = ShopPage.note(category) {
                        OSHelpText(text: note)
                            .padding(.horizontal, 4)
                    }
                    if category == "unvan" {
                        OSEarnedTitlesBox(onChange: { refresh += 1 })
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ it: ShopItem, balance: Int) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ShopItemPreview(item: it, look: .os)
                .frame(width: 60, height: 60)
                .background(OSPal.paper)
                .osSunken()
            VStack(alignment: .leading, spacing: 6) {
                OSHelpText(text: it.info, size: 21, color: OSPal.ink)
                footer(it, balance: balance)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func footer(_ it: ShopItem, balance: Int) -> some View {
        let owned = ShopPage.owned(it, engine: engine)
        HStack(spacing: 8) {
            if ShopPage.selected(it) {
                HStack(spacing: 8) {
                    PixelArt(sprite: .osCheck, unit: 2)
                    Text("Seçili")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.navy)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(it.osName) seçili")
            } else if owned && it.slot != nil {
                OSWideButton(icon: nil, title: "Kullan", height: 34) {
                    ShopEffects.use(it)
                    refresh += 1
                }
            } else if owned {
                Text(it.free ? "Ücretsiz" : "Alındı")
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.navy)
            } else if balance >= it.price {
                Text(verbatim: "\(it.price) puan")
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
                    .fixedSize()
                OSWideButton(icon: nil, title: "Satın al…", isDefault: true, height: 34) {
                    onDialog(.buy(it.id))
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "\(it.price) puan · \(ShopText.needed(it.price - balance, os: true))")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    OSProgressBar(fraction: Double(balance) / Double(max(1, it.price)))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(it.price) puan. \(ShopText.needed(it.price - balance, os: true)) çalışınca alabilirsin.")
            }
        }
    }
}

// MARK: UZAY

struct UzayShopItemsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let category: String
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var refresh = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            let _ = refresh
            ZStack(alignment: .topLeading) {
                UzayScrollArea(top: UzayPageHeader.tallHeight) {
                    content(balance: balance)
                }
                UzayPageHeader(back: "UZAY PAZARI", title: ShopCatalog.category(category)?.name ?? "",
                               subtitle: "PUANIN \(balance)", onBack: onBack)
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        }
    }

    private func content(balance: Int) -> some View {
        VStack(alignment: .leading, spacing: 6.67) {
            UzayHelp(text: ShopPage.subtitle(category, os: true), size: 10)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 2.33)
            ForEach(ShopItems.items(category)) { it in
                row(it, balance: balance)
            }
            if let note = ShopPage.note(category) {
                UzayHelp(text: note, size: 10)
                    .padding(.horizontal, UzayM.text)
            }
            if category == "unvan" {
                UzayEarnedTitles(onChange: { refresh += 1 })
            }
            Color.clear.frame(height: 10)
        }
        .frame(width: UzayM.w, alignment: .leading)
    }

    private func row(_ it: ShopItem, balance: Int) -> some View {
        let selected = ShopPage.selected(it)
        return HStack(alignment: .top, spacing: 6.67) {
            ShopItemPreview(item: it, look: .uzay, side: 38)
                .frame(width: 38, height: 38)
                .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
            VStack(alignment: .leading, spacing: 3.33) {
                Text(verbatim: it.name)
                    .font(UzayPal.vt(13.33))
                    .foregroundColor(selected ? UzayPal.bright : UzayPal.text)
                    .lineLimit(1)
                UzayHelp(text: it.info, size: 10)
                footer(it, selected: selected, balance: balance)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(5.33)
        .overlay(Rectangle().strokeBorder(selected ? UzayPal.bright : UzayPal.line, lineWidth: selected ? 1 : 0.67))
        .padding(.horizontal, UzayM.box)
    }

    @ViewBuilder
    private func footer(_ it: ShopItem, selected: Bool, balance: Int) -> some View {
        let owned = ShopPage.owned(it, engine: engine)
        HStack(spacing: 5.33) {
            if selected {
                HStack(spacing: 4) {
                    UzayCheckMark()
                        .stroke(UzayPal.bright, style: StrokeStyle(lineWidth: 1.33, lineCap: .square))
                        .frame(width: 8, height: 6)
                    Text("SEÇİLİ")
                        .font(UzayPal.vt(12))
                        .foregroundColor(UzayPal.bright)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(it.osName) seçili")
            } else if owned && it.slot != nil {
                Button("KULLAN") {
                    ShopEffects.use(it)
                    refresh += 1
                }
                .buttonStyle(UzayButtonStyle(height: 22))
            } else if owned {
                Text(it.free ? "ÜCRETSİZ" : "ALINDI")
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.bright)
            } else if balance >= it.price {
                Text(verbatim: "\(it.price) PUAN")
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.amber)
                    .fixedSize()
                Button("SATIN AL") {
                    onDialog(.buy(it.id))
                }
                .buttonStyle(UzayButtonStyle(height: 22))
            } else {
                VStack(alignment: .leading, spacing: 2.67) {
                    Text(verbatim: "\(it.price) PUAN · " + ShopText.needed(it.price - balance, os: false))
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(UzayPal.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    UzayLED(fraction: Double(balance) / Double(max(1, it.price)), color: UzayPal.fill3, seg: 2, gap: 1)
                        .frame(height: 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(it.price) puan. \(ShopText.needed(it.price - balance, os: true)) çalışınca alabilirsin.")
            }
        }
    }
}
