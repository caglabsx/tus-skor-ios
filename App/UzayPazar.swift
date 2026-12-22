import SwiftUI

// UZAY: Uzay Pazarı (Onur Panosu'ndan açılan dükkân), Temalar ve satın alma penceresi.

/// UZAY: Uzay Pazarı. Puan, bu haftanın kazancı ve bölümler (bu sürümde yalnızca TEMALAR açık).
/// TestFlight'ta +100 TEST PUANI ve YENİ SÜRÜM UYARISINI GÖSTER de görünür.
struct UzayShopView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onThemes: () -> Void
    let onCategory: (String) -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            let week = engine.shopWeekGain(at: context.date)
            ZStack(alignment: .topLeading) {
                UzayScrollArea(top: UzayM.subTop) {
                    content(balance: balance, week: week)
                }
                UzayPageHeader(back: "ONUR PANOSU", title: "UZAY PAZARI", onBack: onBack)
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        }
    }

    private func content(balance: Int, week: Int) -> some View {
        let cats = ShopCatalog.categories
        return VStack(spacing: 0) {
            pointsBox(balance: balance, week: week)
                .padding(.top, 2)
            UzaySection(title: "BÖLÜMLER", right: "ALDIKLARIN")
                .padding(.top, 10)
            VStack(spacing: 0) {
                ForEach(0..<cats.count, id: \.self) { i in
                    categoryRow(cats[i])
                    if i < cats.count - 1 {
                        UzayDashLine()
                            .padding(.horizontal, UzayM.box)
                    }
                }
            }
            .padding(.top, 2)
            UzaySection(title: "PUAN NASIL KAZANILIR")
                .padding(.top, 10)
            rules
                .padding(.top, 2)
            if BuildKind.isTestFlight {
                testButton
                    .padding(.horizontal, UzayM.box)
                    .padding(.top, 8)
            }
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// PUANIN: 7 parçalı rakamlar; sağda puanın nasıl kazanıldığı ve bu haftanın kazancı
    private func pointsBox(balance: Int, week: Int) -> some View {
        let digits = String(balance)
        let padded = String(repeating: " ", count: max(0, 4 - digits.count)) + digits
        return ZStack(alignment: .topLeading) {
            Text("PUANIN")
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
                .offset(x: 8.67, y: 7.67)
            UzaySegmentTime(text: padded, color: balance > 0 ? Color(rgb: 0x8cff8c) : UzayPal.dim)
                .frame(width: 86, height: 32)
                .offset(x: 8.67, y: 20)
            VStack(alignment: .trailing, spacing: 1.33) {
                Text("ROZETLERDEN")
                    .foregroundColor(UzayPal.text)
                Text(verbatim: "+\(engine.badgePoints)")
                    .foregroundColor(UzayPal.text)
                Text(verbatim: "BU HAFTA +\(week)")
                    .foregroundColor(UzayPal.bright)
                    .padding(.top, 2.67)
            }
            .font(UzayPal.vt(10.67))
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 8.67)
            .offset(y: 13.33)
        }
        .frame(width: UzayM.w - UzayM.box * 2, height: 58, alignment: .topLeading)
        .overlay(Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1))
        .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67).padding(2.33))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puanın \(balance). Rozetlerden \(engine.badgePoints) puan. Bu hafta \(week) puan kazandın.")
    }

    /// PUAN NASIL KAZANILIR
    private var rules: some View {
        VStack(spacing: 0) {
            ForEach(0..<PointRules.lines.count, id: \.self) { i in
                let line = PointRules.lines[i]
                UzayLeader(label: line.0, value: line.1, size: 12.67)
                    .frame(height: 18)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PointRules.spoken)
    }

    /// Bölüm satırı: simge, ad, fiyat ve aldıkların; açık olmayanlar YAKINDA
    private func categoryRow(_ cat: ShopCatalog.Category) -> some View {
        let needsOS = cat.id == "osEkleri" && !engine.owns(ShopCatalog.themeOS)
        let active = cat.open && !needsOS
        let owned = ShopCatalog.ownedCount(cat, engine: engine)
        let spoken: String
        if active {
            spoken = "\(cat.osName), \(cat.price) puan, \(owned) / \(cat.total)"
        } else if needsOS {
            spoken = "\(cat.osName), önce Chronie OS gerekli"
        } else {
            spoken = "\(cat.osName), yakında"
        }
        return Button {
            Feedback.shared.tap()
            if cat.id == "temalar" {
                onThemes()
            } else {
                onCategory(cat.id)
            }
        } label: {
            HStack(spacing: 0) {
                categoryIcon(cat.icon)
                    .frame(width: 14, height: 14)
                    .opacity(active ? 1 : 0.55)
                    .padding(.leading, 6.33)
                Text(verbatim: cat.name)
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(active ? UzayPal.text : UzayPal.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.leading, 7.67)
                Spacer(minLength: 4)
                rightSide(cat, needsOS: needsOS, owned: owned)
                UzayTriangle()
                    .fill(active ? UzayPal.text : UzayPal.faint)
                    .frame(width: 4, height: 6)
                    .padding(.leading, 4)
                    .padding(.trailing, 8.67)
            }
            .frame(height: 17)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!active)
        .accessibilityLabel(spoken)
    }

    @ViewBuilder
    private func categoryIcon(_ name: String) -> some View {
        if name == "digit" {
            SevenSegmentShape(text: "8")
                .fill(UzayPal.text)
                .frame(width: 8.67, height: 16)
        } else if name == "crown" {
            PixelArt(sprite: .uzayCrown, unit: 2, tint: UzayPal.text)
        } else if let sprite = Sprite.uzayShop[name] {
            PixelArt(sprite: sprite, unit: 1)
        }
    }

    @ViewBuilder
    private func rightSide(_ cat: ShopCatalog.Category, needsOS: Bool, owned: Int) -> some View {
        if needsOS {
            HStack(spacing: 4) {
                UzayLock(color: UzayPal.dim)
                Text("ÖNCE OS")
            }
            .font(UzayPal.vt(10))
            .foregroundColor(UzayPal.dim)
        } else if !cat.open {
            Text("YAKINDA")
                .font(UzayPal.vt(10))
                .foregroundColor(UzayPal.dim)
        } else {
            HStack(spacing: 0) {
                Text(verbatim: "\(cat.price) P")
                    .foregroundColor(UzayPal.dim)
                    .frame(width: 40, alignment: .trailing)
                Text(verbatim: "\(owned)/\(cat.total)")
                    .foregroundColor(owned > 0 ? UzayPal.bright : UzayPal.dim)
                    .frame(width: 26, alignment: .trailing)
            }
            .font(UzayPal.vt(10))
        }
    }

    private var testButton: some View {
        Button {
            engine.addTestPoints(100)
            Feedback.shared.tap()
        } label: {
            Text("+100 TEST PUANI · YALNIZCA TESTFLIGHT")
                .font(UzayPal.vt(10))
                .foregroundColor(UzayPal.amber)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: 21.33)
                .overlay(alignment: .top) {
                    UzayDashLine(color: UzayPal.amber, dash: 2.67, step: 5.33)
                }
                .overlay(alignment: .bottom) {
                    UzayDashLine(color: UzayPal.amber, dash: 2.67, step: 5.33)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Yüz test puanı ekle. Yalnızca TestFlight'ta.")
    }

}

// MARK: Temalar

/// Onay işareti (SEÇİLİ)
struct UzayCheckMark: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.55))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.35, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// UZAY: Temalar. İki sütunlu kartlar: önizleme, ad ve durum (SEÇİLİ, KULLAN, fiyat düğmesi ya da kalan puan).
struct UzayShopThemesView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.arcade.rawValue
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            ZStack(alignment: .topLeading) {
                UzayScrollArea(top: UzayPageHeader.tallHeight) {
                    content(balance: balance)
                }
                UzayPageHeader(back: "UZAY PAZARI", title: "TEMALAR", subtitle: "PUANIN \(balance)", onBack: onBack)
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        }
    }

    private func content(balance: Int) -> some View {
        let themes = ShopCatalog.themes
        let cw = (UzayM.w - UzayM.box * 2 - 6.67) / 2
        return VStack(spacing: 0) {
            UzayHelp(text: "Aldığın temayı Sistem Ayarları'ndan da seçebilirsin.", size: 10)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 2.33)
            LazyVGrid(columns: [GridItem(.fixed(cw), spacing: 6.67), GridItem(.fixed(cw))], spacing: 6.67) {
                ForEach(themes) { t in
                    card(t, balance: balance)
                        .frame(width: cw, height: 140)
                }
                if themes.count % 2 == 1 {
                    soonCard
                        .frame(width: cw, height: 140)
                }
            }
            .padding(.horizontal, UzayM.box)
            .padding(.top, 11.67)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    private func card(_ t: ShopCatalog.Theme, balance: Int) -> some View {
        let selected = AppTheme.effective(themeRaw).rawValue == t.theme
        return VStack(spacing: 0) {
            Image(t.image)
                .resizable()
                .interpolation(.medium)
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 73.67)
                .clipped()
                .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                .padding(.top, 7.33)
                .accessibilityHidden(true)
            Text(verbatim: t.name)
                .font(UzayPal.vt(12.67))
                .foregroundColor(selected ? UzayPal.bright : UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 12.67)
                .padding(.top, 5.33)
            footer(t, selected: selected, balance: balance)
                .frame(height: 30)
                .padding(.top, 4.67)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(Rectangle().strokeBorder(selected ? UzayPal.bright : UzayPal.line, lineWidth: selected ? 1 : 0.67))
        .overlay(Rectangle().strokeBorder(selected ? UzayPal.line : Color.clear, lineWidth: 0.67).padding(2.33))
    }

    @ViewBuilder
    private func footer(_ t: ShopCatalog.Theme, selected: Bool, balance: Int) -> some View {
        let owned = t.shopID.map { engine.owns($0) } ?? true
        if selected {
            HStack(spacing: 4.67) {
                UzayCheckMark()
                    .stroke(UzayPal.bright, style: StrokeStyle(lineWidth: 1.33, lineCap: .square))
                    .frame(width: 8, height: 6)
                Text("SEÇİLİ")
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(UzayPal.bright)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t.osName) seçili")
        } else if owned {
            Button("KULLAN") {
                themeRaw = t.theme
                Feedback.shared.tap()
            }
            .buttonStyle(UzayButtonStyle(kind: .normal, height: 20.67))
            .padding(.horizontal, 8.67)
            .accessibilityLabel("\(t.osName) temasını kullan")
        } else if t.soon {
            VStack(spacing: 2) {
                Text(verbatim: "\(t.price) PUAN")
                    .foregroundColor(UzayPal.text)
                Text("YAKINDA")
                    .foregroundColor(UzayPal.dim)
            }
            .font(UzayPal.vt(10.67))
            .accessibilityElement(children: .combine)
        } else if balance >= t.price, let id = t.shopID {
            Button {
                onDialog(.buy(id))
            } label: {
                Text(verbatim: "\(t.price) PUAN")
            }
            .buttonStyle(UzayButtonStyle(height: 20.67))
            .padding(.horizontal, 8.67)
            .accessibilityLabel("\(t.osName) temasını \(t.price) puana satın al")
        } else {
            VStack(spacing: 3) {
                Text(verbatim: "\(t.price) PUAN")
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(UzayPal.text)
                UzayLED(fraction: Double(balance) / Double(max(1, t.price)), color: UzayPal.fill3, seg: 2, gap: 1)
                    .frame(height: 3.33)
                    .padding(.horizontal, 8.67)
                Text(verbatim: ShopText.needed(t.price - balance, os: false))
                    .font(UzayPal.vt(9.33))
                    .foregroundColor(UzayPal.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t.price) puan. Puanın \(balance). \(ShopText.needed(t.price - balance, os: true)) çalışınca alabilirsin.")
        }
    }

    /// Boş kart: yeni temalar sonra gelecek
    private var soonCard: some View {
        Text("YAKINDA")
            .font(UzayPal.vt(12.67))
            .foregroundColor(UzayPal.faint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(Rectangle().strokeBorder(UzayPal.line, style: StrokeStyle(lineWidth: 0.67, dash: [2.33, 2.33])))
            .accessibilityLabel("Yeni temalar yakında")
    }
}

// MARK: Satın alma

/// UZAY ALINSIN MI?: önizleme, fiyat ve kalan puan
struct UzayBuyDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let itemID: String
    let onClose: () -> Void

    var body: some View {
        let t = ShopCatalog.theme(shopID: itemID)
        let it = ShopItems.item(itemID)
        let price = t?.price ?? it?.price ?? 0
        let balance = engine.shopBalance(at: Date())
        VStack(spacing: 12) {
            if t == nil, let it = it {
                ShopItemPreview(item: it, look: .uzay, side: 44)
                    .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
            }
            if let t = t {
                Image(t.image)
                    .resizable()
                    .interpolation(.medium)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 30, height: 65)
                    .clipped()
                    .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                    .accessibilityHidden(true)
            }
            VStack(spacing: 4) {
                UzayDialogTitle(text: "\(t?.name ?? it?.name ?? "") ALINSIN MI?")
                UzayDialogLine(text: t != nil ? "TEMA" : (ShopCatalog.category(it?.cat ?? "")?.name ?? ""), color: UzayPal.dim,
                               size: 10.67)
            }
            VStack(spacing: 8) {
                UzayLeader(label: "FİYAT", value: "\(price) PUAN")
                UzayLeader(label: "KALAN PUANIN", value: "\(max(0, balance - price)) PUAN")
            }
            .padding(.top, 4)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "SATIN AL",
                              confirmEnabled: balance >= price && !engine.owns(itemID), onCancel: onClose) {
                if engine.buy(itemID, price: price) {
                    Feedback.shared.fire(.badge)
                }
                onClose()
            }
            .padding(.top, 4)
        }
    }
}
