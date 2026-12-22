import SwiftUI

// MARK: ÖDÜL DÜKKANI (ARCADE)

/// ÖDÜL DÜKKANI: puan, bölümler ve (yalnızca TestFlight'ta) +100 test puanı
struct ShopScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onThemes: () -> Void
    /// Diğer bölümler (ortam sesleri, profil simgeleri...)
    let onCategory: (String) -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            let week = engine.shopWeekGain(at: context.date)
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        BackLink(label: "REKOR", action: onBack)
                        Spacer()
                    }
                    VStack(spacing: 10) {
                        ShadowText(text: "ÖDÜL DÜKKANI", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                        Text("ÇALIŞTIKÇA PUAN KAZAN")
                            .font(.pixel(8))
                            .foregroundColor(Pal.cyan)
                    }
                    pointsBox(balance: balance, week: week)
                    categoryList
                    rulesBox
                    if BuildKind.isTestFlight {
                        testButton
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func pointsBox(balance: Int, week: Int) -> some View {
        HStack(spacing: 14) {
            CoinView(glyph: "P", palette: .y, unit: 2)
            VStack(alignment: .leading, spacing: 10) {
                Text("PUANIN")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                ShadowText(text: "\(balance)", size: 22, color: Pal.yellow, shadow: Pal.red, offset: 3)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 8) {
                Text("ROZETLERDEN")
                    .foregroundColor(Pal.grey)
                Text(verbatim: "+\(engine.badgePoints)")
                    .foregroundColor(Pal.cyan)
                Text(verbatim: "BU HAFTA +\(week)")
                    .foregroundColor(Pal.green)
                    .padding(.top, 6)
            }
            .font(.pixel(8))
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 14, leading: 13, bottom: 14, trailing: 11))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puanın \(balance). Rozetlerden \(engine.badgePoints) puan. Bu hafta \(week) puan kazandın.")
    }

    /// PUAN NASIL KAZANILIR: günlük saat çarpanı ve rozetler
    private var rulesBox: some View {
        VStack(spacing: 8) {
            Text("PUAN NASIL KAZANILIR")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 2)
            ForEach(0..<PointRules.lines.count, id: \.self) { i in
                let line = PointRules.lines[i]
                HStack {
                    Text(verbatim: line.0)
                        .foregroundColor(.white)
                    Spacer()
                    Text(verbatim: line.1)
                        .foregroundColor(Pal.yellow)
                }
                .font(.pixel(8))
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PointRules.spoken)
    }

    private var categoryList: some View {
        VStack(spacing: 0) {
            HStack {
                Text("BÖLÜMLER")
                    .foregroundColor(Pal.red)
                Spacer()
                Text("FİYAT · ALDIKLARIN")
                    .foregroundColor(Pal.grey)
            }
            .font(.pixel(8))
            .padding(EdgeInsets(top: 12, leading: 12, bottom: 10, trailing: 12))
            .accessibilityHidden(true)
            ForEach(ShopCatalog.categories) { cat in
                Rectangle()
                    .fill(Pal.rowLine)
                    .frame(height: 2)
                categoryRow(cat)
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets())
    }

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
            if cat.id == "temalar" {
                onThemes()
            } else {
                onCategory(cat.id)
            }
        } label: {
            HStack(spacing: 8) {
                PixelArt(sprite: .shopIcon(needsOS ? "lock" : cat.icon, os: false), unit: 1.5)
                Text(verbatim: cat.name)
                    .font(.pixel(9))
                    .foregroundColor(active ? .white : Pal.grey)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Group {
                    if needsOS {
                        Text("ÖNCE OS")
                            .foregroundColor(Pal.grey)
                    } else if !cat.open {
                        Text("YAKINDA")
                            .foregroundColor(Pal.grey)
                    } else {
                        HStack(spacing: 8) {
                            Text(verbatim: "\(cat.price) P")
                                .foregroundColor(Pal.grey)
                                .frame(width: 52, alignment: .trailing)
                            Text(verbatim: "\(owned)/\(cat.total)")
                                .foregroundColor(owned > 0 ? Pal.yellow : Pal.grey)
                                .frame(width: 36, alignment: .trailing)
                        }
                    }
                }
                .font(.pixel(8))
                .fixedSize()
                PixelArt(sprite: .playS, unit: 2, tint: active ? Pal.grey : Pal.boxLine)
            }
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!active)
        .accessibilityLabel(spoken)
    }

    private var testButton: some View {
        Button {
            engine.addTestPoints(100)
            Feedback.shared.tap()
        } label: {
            HStack(spacing: 12) {
                Text("+100 TEST PUANI")
                    .font(.pixel(9))
                    .foregroundColor(Pal.yellow)
                Text("YALNIZCA TESTFLIGHT")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .overlay(Rectangle().strokeBorder(Pal.yellow, style: StrokeStyle(lineWidth: 3, dash: [9, 6])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Yüz test puanı ekle. Yalnızca TestFlight'ta.")
    }
}

// MARK: TEMALAR (ARCADE)

/// Temalar: önizleme, açıklama ve durum (SEÇİLİ, KULLAN, SATIN AL, kalan puan, YAKINDA)
struct ShopThemesScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.arcade.rawValue
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let balance = engine.shopBalance(at: context.date)
            ScrollView {
                VStack(spacing: 12) {
                    HStack {
                        BackLink(label: "ÖDÜL DÜKKANI", action: onBack)
                        Spacer()
                    }
                    VStack(spacing: 10) {
                        ShadowText(text: "TEMALAR", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                        Text(verbatim: "PUANIN \(balance)")
                            .font(.pixel(8))
                            .foregroundColor(Pal.cyan)
                    }
                    .padding(.bottom, 2)
                    ForEach(ShopCatalog.themes) { t in
                        card(t, balance: balance)
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ t: ShopCatalog.Theme, balance: Int) -> some View {
        let selected = AppTheme.effective(themeRaw).rawValue == t.theme
        return HStack(alignment: .top, spacing: 14) {
            Image(t.image)
                .resizable()
                .interpolation(.medium)
                .aspectRatio(contentMode: .fill)
                .frame(width: 66, height: 143)
                .clipped()
                .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 2))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: t.name)
                    .font(.pixel(11))
                    .foregroundColor(.white)
                Text(verbatim: t.info)
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .lineSpacing(1)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                footer(t, selected: selected, balance: balance)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 143)
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 7, leading: 7, bottom: 7, trailing: 7), line: selected ? Pal.yellow : Pal.boxLine)
    }

    @ViewBuilder
    private func footer(_ t: ShopCatalog.Theme, selected: Bool, balance: Int) -> some View {
        let owned = t.shopID.map { engine.owns($0) } ?? true
        if selected {
            HStack(spacing: 8) {
                PixelArt(sprite: .shopCheck, unit: 2)
                Text("SEÇİLİ")
                    .font(.pixel(9))
                    .foregroundColor(Pal.green)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t.osName) seçili")
        } else if owned {
            Button("KULLAN") {
                themeRaw = t.theme
                Feedback.shared.tap()
            }
            .buttonStyle(PillButtonStyle(kind: .primary))
            .accessibilityLabel("\(t.osName) temasını kullan")
        } else if t.soon {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: "\(t.price) PUAN")
                    .font(.pixel(11))
                    .foregroundColor(Pal.yellow)
                Text("YAKINDA")
                    .font(.pixel(9))
                    .foregroundColor(Pal.grey)
            }
            .accessibilityElement(children: .combine)
        } else if balance >= t.price, let id = t.shopID {
            HStack(spacing: 12) {
                Text(verbatim: "\(t.price) PUAN")
                    .font(.pixel(11))
                    .foregroundColor(Pal.yellow)
                    .fixedSize()
                Button("SATIN AL") {
                    onDialog(.buy(id))
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .accessibilityLabel("\(t.osName) temasını \(t.price) puana satın al")
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "\(t.price) PUAN")
                    .font(.pixel(11))
                    .foregroundColor(Pal.yellow)
                ProgressCells(fraction: Double(balance) / Double(max(1, t.price)))
                Text(verbatim: "\(balance)/\(t.price) · \(ShopText.needed(t.price - balance, os: false))")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t.price) puan. Puanın \(balance). \(ShopText.needed(t.price - balance, os: true)) çalışınca alabilirsin.")
        }
    }
}

/// 20 parçalı ilerleme çubuğu
struct ProgressCells: View {
    let fraction: Double
    var color: Color = Pal.cyan

    var body: some View {
        let on = Int((min(1, max(0, fraction)) * 20).rounded())
        HStack(spacing: 2) {
            ForEach(0..<20, id: \.self) { i in
                Rectangle()
                    .fill(i < on ? color : Color(rgb: 0x1b1b30))
                    .frame(height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Noktalı ara çizgi: "FİYAT ........ 300 PUAN"
struct ArcadeLeader: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Text(verbatim: label)
                .foregroundColor(.white)
                .fixedSize()
            DotLine()
                .stroke(Color(rgb: 0x4a4a6a), style: StrokeStyle(lineWidth: 2, dash: [2, 3]))
                .frame(height: 2)
                .padding(.bottom, 2)
            Text(verbatim: value)
                .foregroundColor(Pal.yellow)
                .fixedSize()
        }
        .font(.pixel(9))
        .accessibilityElement(children: .combine)
    }
}

struct DotLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

// MARK: Pencereler (ARCADE)

/// CHRONIE OS ALINSIN MI?
struct BuyDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let itemID: String
    let onClose: () -> Void

    var body: some View {
        let t = ShopCatalog.theme(shopID: itemID)
        let it = ShopItems.item(itemID)
        let price = t?.price ?? it?.price ?? 0
        let balance = engine.shopBalance(at: Date())
        VStack(spacing: 16) {
            VStack(spacing: 10) {
                ShadowText(text: t?.name ?? it?.name ?? "", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
                ShadowText(text: "ALINSIN MI?", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            }
            if t == nil, let it = it {
                ShopItemPreview(item: it, look: .arcade, side: 72)
                    .background(Color(rgb: 0x05050e))
                    .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 2))
            }
            if let t {
                Image(t.image)
                    .resizable()
                    .interpolation(.medium)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 60, height: 130)
                    .clipped()
                    .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 2))
                    .accessibilityHidden(true)
            }
            VStack(spacing: 14) {
                ArcadeLeader(label: "FİYAT", value: "\(price) PUAN")
                ArcadeLeader(label: "KALAN PUANIN", value: "\(max(0, balance - price)) PUAN")
            }
            .padding(.top, 4)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("SATIN AL") {
                    if engine.buy(itemID, price: price) {
                        Feedback.shared.fire(.badge)
                    }
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .disabled(balance < price || engine.owns(itemID))
            }
            .padding(.top, 4)
        }
    }
}

/// Ayarlar'da kilitli temaya dokununca
struct ThemeLockedDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let itemID: String
    let onShop: () -> Void
    let onClose: () -> Void

    var body: some View {
        let t = ShopCatalog.theme(shopID: itemID)
        let balance = engine.shopBalance(at: Date())
        VStack(spacing: 16) {
            ShadowText(text: "KİLİTLİ TEMA", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            HelpText(text: "\(t?.osName ?? "Bu") temasını REKOR sekmesindeki ÖDÜL DÜKKANI'ndan \(t?.price ?? 0) puanla alabilirsin. Şu an \(balance) puanın var.")
            HStack(spacing: 12) {
                Button("TAMAM", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("DÜKKANA GİT", action: onShop)
                    .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}
