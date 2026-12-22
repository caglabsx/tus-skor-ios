import SwiftUI

// MARK: Pencere çerçevesi

/// Arkadaki ekran kareli bir örtüyle kararır; boşluğa dokununca (kapatılabiliyorsa) kapanır.
struct OSDialogLayer<Content: View>: View {
    var dismissible: Bool = true
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Image(uiImage: OSTiles.dim)
                .resizable(resizingMode: .tile)
                .interpolation(.none)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    if dismissible {
                        onClose()
                    }
                }
                .accessibilityHidden(!dismissible)
                .accessibilityLabel("Kapat")
                .accessibilityAddTraits(.isButton)
            content()
                .frame(maxWidth: 344)
                .padding(.horizontal, 18)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
    }
}

/// Açılan pencere: lacivert başlık, bej gövde
struct OSDialogWindow<Content: View>: View {
    let title: String
    var icon: Sprite = .osLogo
    var onClose: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            OSTitleBar(title: title, icon: icon, onClose: onClose)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
        }
        .padding(3)
        .background(OSPal.face)
        .osRaised()
        .osShadow()
    }
}

/// Pencerenin altındaki düğmeler
struct OSDialogButtons: View {
    struct Item {
        let title: String
        var isDefault = false
        var danger = false
        var disabled = false
        let action: () -> Void
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<items.count, id: \.self) { i in
                let it = items[i]
                Button(action: it.action) {
                    Text(verbatim: it.title)
                        .font(OSPal.text(24))
                        .foregroundColor(it.disabled ? OSPal.inkDim : (it.danger ? OSPal.red : OSPal.ink))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, it.isDefault ? 4 : 0)
                        .overlay {
                            if it.isDefault && !it.disabled {
                                Rectangle()
                                    .stroke(OSPal.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1]))
                            }
                        }
                }
                .buttonStyle(OSButtonStyle(isDefault: it.isDefault))
                .frame(height: 40)
                .disabled(it.disabled)
            }
        }
        .padding(.top, 4)
    }
}

/// Soldaki simge ve sağındaki yazılar
struct OSDialogMessage: View {
    let icon: Sprite
    let lines: [(String, Color)]

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            PixelArt(sprite: icon, unit: 2)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(0..<lines.count, id: \.self) { i in
                    Text(verbatim: lines[i].0)
                        .font(OSPal.text(24))
                        .foregroundColor(lines[i].1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Uygunsuz ad uyarısı
struct OSBadNameText: View {
    var body: some View {
        Text("Bu ad kullanılamaz")
            .font(OSPal.text(22))
            .foregroundColor(OSPal.red)
    }
}

// MARK: Süre

/// SÜREYİ DÜZELT ve SÜRE EKLE: saat ve dakika oklarla seçilir; 0:00 iken kaydedilemez.
struct OSDurationDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let mode: DurationDialog.Mode
    let onClose: () -> Void
    @State var h: Int
    @State var m: Int
    let h0: Int
    let m0: Int

    init(mode: DurationDialog.Mode, onClose: @escaping () -> Void) {
        self.mode = mode
        self.onClose = onClose
        var hh = 0
        var mm = 0
        if case .edit(let s) = mode {
            hh = min(23, s.dur / 3600)
            mm = (s.dur % 3600) / 60
        }
        h0 = hh
        m0 = mm
        _h = State(initialValue: hh)
        _m = State(initialValue: mm)
    }

    private var info: (title: String, key: String, line: String, edit: Bool) {
        switch mode {
        case .edit(let s):
            return ("SÜREYİ DÜZELT", s.day, s.k == "man" ? "Elle eklenen" : DayFormat.sessionLabel(s), true)
        case .add(let key):
            return ("SÜRE EKLE", key, "Elle eklenen", false)
        }
    }

    var body: some View {
        let i = info
        OSDialogWindow(title: i.title, icon: .osCal, onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: "\(OSFmt.cap(DayFormat.long(i.key))) · \(i.line)")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.label)
                    .frame(maxWidth: .infinity)
                HStack(spacing: 16) {
                    OSSpinBox(label: "Saat", value: h, name: "Saati",
                              onUp: { h = min(23, h + 1) }, onDown: { h = max(0, h - 1) })
                    OSSpinBox(label: "Dakika", value: m, name: "Dakikayı",
                              onUp: { m = (m + 1) % 60 }, onDown: { m = (m + 59) % 60 })
                }
                OSHelpText(text: "Oka basılı tutarsan sayı hızla değişir.", size: 19)
                    .frame(maxWidth: .infinity)
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: i.edit ? "Kaydet" : "Ekle", isDefault: true, disabled: h == 0 && m == 0, action: save),
                ])
            }
        }
    }

    private func save() {
        let seconds = h * 3600 + m * 60
        guard seconds > 0 else { return }
        switch mode {
        case .edit(let s):
            // Değiştirilmediyse saniyeler korunur
            if h != h0 || m != m0 {
                engine.setDuration(id: s.id, seconds: seconds)
            }
        case .add(let key):
            engine.addManual(day: key, seconds: seconds)
        }
        onClose()
    }
}

// MARK: Onay ve bilgi

/// Silme ve yükleme onayları: kırmızı işaret, uyarı, Vazgeç önde
struct OSConfirmDialog: View {
    let title: String
    var icon: Sprite = .osStopSign
    let lines: [(String, Color)]
    var help: String? = nil
    let button: String
    var busy = false
    let onConfirm: () -> Void
    let onClose: () -> Void

    var body: some View {
        OSDialogWindow(title: title, onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                OSDialogMessage(icon: icon, lines: lines)
                if let help {
                    OSHelpText(text: help)
                }
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", isDefault: true, action: onClose),
                    .init(title: busy ? "…" : button, danger: true, disabled: busy, action: onConfirm),
                ])
            }
        }
    }
}

/// Bilgi penceresi
struct OSNoticeDialog: View {
    let title: String
    let text: String
    var icon: Sprite = .osInfo
    let onClose: () -> Void

    var body: some View {
        OSDialogWindow(title: title, onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                OSDialogMessage(icon: icon, lines: [(text, OSPal.ink)])
                OSDialogButtons(items: [.init(title: "Tamam", isDefault: true, action: onClose)])
            }
        }
    }
}

struct OSDeleteDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let session: StudySession
    let onClose: () -> Void

    var body: some View {
        let label = session.k == "man" ? "Elle eklenen" : DayFormat.sessionLabel(session)
        let id = session.id
        OSConfirmDialog(title: "KAYIT SİLİNSİN Mİ?",
                        lines: [(OSFmt.cap(DayFormat.long(session.day)), OSPal.label),
                                ("\(label) · \(OSDuration.text(session.dur))", OSPal.ink)],
                        help: ShopText.willRelock(engine.shopPreview { $0.sessions.removeAll { $0.id == id } }),
                        button: "Sil",
                        onConfirm: {
                            engine.deleteSession(id: session.id)
                            onClose()
                        },
                        onClose: onClose)
    }
}

struct OSDeleteDoneDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let item: DoneItem
    let onClose: () -> Void

    var body: some View {
        OSConfirmDialog(title: "İŞ SİLİNSİN Mİ?",
                        lines: [(OSFmt.sentence(item.t), OSPal.ink),
                                (OSFmt.short(DayKey.key(ms: item.at), today: DayKey.key(Date())), OSPal.label)],
                        button: "Sil",
                        onConfirm: {
                            engine.deleteDone(id: item.id)
                            onClose()
                        },
                        onClose: onClose)
    }
}

struct OSResetDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let data = engine.data
        let days = Set(data.sessions.map { $0.day }).count
        let preview = engine.resetPreview()
        let loss = preview.lost > 0 || !preview.relock.isEmpty ? " " + ShopText.resetLoss(preview.lost, preview.relock) : ""
        OSConfirmDialog(title: "HER ŞEY SİLİNSİN Mİ?",
                        lines: [("\(data.sessions.count) oturum · \(days) gün · \(data.done?.count ?? 0) iş", OSPal.ink),
                                ("Bu işlem geri alınamaz.", OSPal.red)],
                        help: "Önce Ayarlar'dan yedek alabilirsin. Grupların, ses ayarların, dükkândan aldıkların ve kronometre puanların kalır; elle eklenen sürelerin puanı silinir." + loss,
                        button: "Sil",
                        onConfirm: {
                            engine.resetAll()
                            onDialog(.notice("SIFIRLANDI", "Bütün kayıtlar silindi. Kronometre sıfırdan başlıyor."))
                        },
                        onClose: onClose)
    }
}

struct OSRestoreDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let data: StudyData
    let onClose: () -> Void

    var body: some View {
        let days = Set(data.sessions.map { $0.day }).count
        let backup = data
        OSConfirmDialog(title: "YEDEK YÜKLENSİN Mİ?",
                        icon: .osWarn,
                        lines: [("\(data.sessions.count) oturum · \(days) gün · \(data.done?.count ?? 0) iş", OSPal.ink),
                                ("Telefondaki kayıtlarının yerine geçer.", OSPal.red)],
                        help: ShopText.willRelock(engine.shopPreview { $0 = StopwatchEngine.restored(backup, current: $0) }),
                        button: "Yükle",
                        onConfirm: {
                            engine.replaceData(data)
                            onClose()
                        },
                        onClose: onClose)
    }
}

// MARK: Bitirdiklerim

/// İŞ EKLE: bugün bitirilen büyük işin adı
struct OSAddDoneDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        OSDialogWindow(title: "İŞ EKLE", icon: .osTrophy, onClose: onClose) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Ne bitirdin?")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.ink)
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                    .tint(OSPal.ink)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($focused)
                    .onSubmit {
                        if !empty {
                            save()
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 36)
                    .osField()
                    .accessibilityLabel("Ne bitirdin?")
                Text(verbatim: "Tarih: bugün, \(OSFmt.short(DayKey.key(Date()), today: DayKey.key(Date())))")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: "Ekle", isDefault: true, disabled: empty, action: save),
                ])
            }
        }
        .onChange(of: text) { _, newValue in
            let up = String(newValue.uppercased(with: OSFmt.tr).prefix(24))
            if up != newValue {
                text = up
            }
        }
        .task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            focused = true
        }
    }

    private func save() {
        engine.addDone(text)
        onClose()
    }
}

// MARK: Rozet ve rekor

struct OSBadgeDialog: View {
    let badge: BadgeStatus
    let onClose: () -> Void

    var body: some View {
        let today = DayKey.key(Date())
        OSDialogWindow(title: "ROZET", icon: .osTrophy, onClose: onClose) {
            VStack(spacing: 10) {
                OSCoinView(glyph: badge.shownGlyph, palette: badge.palette, on: badge.earned != nil, unit: 3)
                Text(verbatim: OSFmt.sentence(badge.shownName))
                    .font(OSPal.text(30))
                    .foregroundColor(OSPal.ink)
                if !badge.hidden {
                    Text(verbatim: OSFmt.sentence(badge.def.tier.name) + " · \(badge.def.tier.points) puan")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.label)
                }
                OSHelpText(text: badge.hidden ? "Bu rozet gizli. Nasıl kazanılacağını zamanla keşfedeceksin." : badge.def.info,
                           size: 22, alignment: .center)
                if let day = badge.earned {
                    Text(verbatim: "Kazandın · \(OSFmt.short(day, today: today))")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.navy)
                } else {
                    Text(verbatim: badge.hidden ? "Gizli rozet" : OSFmt.sentence(badge.progress ?? "Henüz kazanılmadı"))
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.label)
                }
                OSDialogButtons(items: [.init(title: "Tamam", isDefault: true, action: onClose)])
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct OSNewBadgeDialog: View {
    let badge: BadgeStatus
    let onBadges: () -> Void
    let onClose: () -> Void

    var body: some View {
        let today = DayKey.key(Date())
        OSDialogWindow(title: "YENİ ROZET!", icon: .osTrophy) {
            VStack(spacing: 10) {
                OSCoinView(glyph: badge.def.glyph, palette: badge.palette, on: true, unit: 3)
                Text(verbatim: OSFmt.sentence(badge.def.name))
                    .font(OSPal.text(30))
                    .foregroundColor(OSPal.ink)
                Text(verbatim: OSFmt.sentence(badge.def.tier.name) + " · +\(badge.def.tier.points) puan")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.green)
                OSHelpText(text: BadgeCatalog.wonText(badge.def), size: 22, alignment: .center)
                if let day = badge.earned {
                    Text(verbatim: "Kazandın · \(OSFmt.short(day, today: today))")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.navy)
                }
                OSDialogButtons(items: [
                    .init(title: "Rozetler", action: onBadges),
                    .init(title: "Tamam", isDefault: true, action: onClose),
                ])
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// YENİ REKOR: bugün önceki en iyi gün geçildi
struct OSHighScoreDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let day: String
    let previous: Int
    let onClose: () -> Void

    private static let confetti: [(CGFloat, CGFloat, UInt32)] = {
        var out: [(CGFloat, CGFloat, UInt32)] = []
        let colors: [UInt32] = [0xb83a2e, 0xe8b13b, 0x1f3a6e, 0x2e7d3a, 0x6d9bd1]
        var seed: UInt32 = 7
        for i in 0..<40 {
            seed = seed &* 1_103_515_245 &+ 12_345
            let x = CGFloat(seed % 1000) / 1000
            seed = seed &* 1_103_515_245 &+ 12_345
            let y = CGFloat(seed % 1000) / 1000
            out.append((x, y, colors[i % colors.count]))
        }
        return out
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let total = engine.dayTotals(at: context.date)[day] ?? 0
            OSDialogWindow(title: "YENİ REKOR!", icon: .osTrophy) {
                VStack(spacing: 10) {
                    PixelArt(sprite: .osTrophy, unit: 3)
                    PixelArt(sprite: OSDigits.sprite(TimeText.hm(total)), unit: 6)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .osField()
                    Text("Bugün en çok çalıştığın gün oldu!")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.ink)
                        .multilineTextAlignment(.center)
                    Text(verbatim: "Eski rekor \(OSDuration.text(previous))")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.label)
                    Text(verbatim: "+\(OSDuration.text(max(0, total - previous)))")
                        .font(OSPal.text(26))
                        .foregroundColor(OSPal.green)
                    OSDialogButtons(items: [.init(title: "Devam", isDefault: true, action: onClose)])
                }
                .frame(maxWidth: .infinity)
                .background(alignment: .top) {
                    GeometryReader { geo in
                        ForEach(0..<Self.confetti.count, id: \.self) { i in
                            let c = Self.confetti[i]
                            Rectangle()
                                .fill(Color(rgb: c.2))
                                .frame(width: 4, height: 4)
                                .position(x: c.0 * geo.size.width, y: c.1 * 110)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
        }
    }
}

/// DEVAM EDİYOR MUSUN?: kronometre 4 saattir hiç durmadan çalışıyor. Cevap yoksa sorunun anında molaya alınır.
struct OSContinueDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    /// Sorunun sorulduğu an (milisaniye)
    let due: Double
    let onClose: () -> Void
    @State var left = 9

    var body: some View {
        let hours = max(4, Int((Date().ms - (due - StopwatchEngine.continueAfterMs)) / 3_600_000))
        OSDialogWindow(title: "DEVAM EDİYOR MUSUN?") {
            VStack(alignment: .leading, spacing: 12) {
                OSDialogMessage(icon: .osQuestion,
                                lines: [("\(hours) saattir hiç ara vermeden çalışıyorsun. Hâlâ masanın başında mısın?", OSPal.ink)])
                HStack(spacing: 10) {
                    HStack(spacing: 2) {
                        ForEach(0..<9, id: \.self) { i in
                            Rectangle()
                                .fill(i < left ? OSPal.navy : Color.clear)
                        }
                    }
                    .padding(3)
                    .frame(height: 24)
                    .osField()
                    Text(verbatim: "\(left) sn")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.ink)
                        .frame(width: 52, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(left) saniye kaldı")
                OSHelpText(text: "Cevap gelmezse kronometre bu andan itibaren molaya alınır.")
                OSDialogButtons(items: [
                    .init(title: "Mola ver", action: {
                        engine.pauseAt(due)
                        onClose()
                    }),
                    .init(title: "Devam", isDefault: true, action: {
                        engine.continueYes()
                        onClose()
                    }),
                ])
            }
        }
        .task { @MainActor in
            while left > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                left -= 1
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if Task.isCancelled { return }
            engine.pauseAt(due)
            onClose()
        }
    }
}

// MARK: Grup

/// GRUP KURALLARI: ilk kez grup kurarken ya da gruba katılırken
struct OSGroupRulesView: View {
    let onAccept: () -> Void
    let onCancel: () -> Void

    var body: some View {
        OSDialogWindow(title: "GRUP KURALLARI", icon: .osGrup, onClose: onCancel) {
            VStack(alignment: .leading, spacing: 10) {
                OSDialogMessage(icon: .osInfo, lines: [(GroupRules.rules, OSPal.ink)])
                OSHelpText(text: GroupRules.enforcement)
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onCancel),
                    .init(title: "Kabul ediyorum", isDefault: true, action: onAccept),
                ])
            }
        }
    }
}

/// GRUP KUR
struct OSGroupCreateDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var name = ""
    @State var player = ""
    @State var busy = false
    @State var rulesOK = GroupRules.accepted
    @State var badName = false

    var body: some View {
        let ready = !name.trimmed.isEmpty && !player.trimmed.isEmpty && !busy
        Group {
            if !rulesOK {
                OSGroupRulesView(onAccept: {
                    GroupRules.accept()
                    rulesOK = true
                }, onCancel: onClose)
            } else {
                OSDialogWindow(title: "GRUP KUR", icon: .osGrup, onClose: onClose) {
                    VStack(alignment: .leading, spacing: 10) {
                        OSInputField(label: "Grup adı", text: $name, maxLength: 14, autofocus: true)
                        OSInputField(label: "Oyuncu adın", text: $player, maxLength: 10) {
                            if ready {
                                create()
                            }
                        }
                        if badName {
                            OSBadNameText()
                        } else {
                            OSHelpText(text: "Grup adı en çok 14, oyuncu adın en çok 10 harf olabilir.", size: 19)
                        }
                        OSDialogButtons(items: [
                            .init(title: "Vazgeç", action: onClose),
                            .init(title: busy ? "Kuruluyor…" : "Kur", isDefault: true, disabled: !ready, action: create),
                        ])
                    }
                }
            }
        }
        .onAppear {
            if player.isEmpty {
                player = engine.groups.last?.player ?? ""
            }
        }
        .onChange(of: name) { _, _ in
            badName = false
        }
        .onChange(of: player) { _, _ in
            badName = false
        }
    }

    private func create() {
        guard !busy else { return }
        guard NameFilter.allows(name) && NameFilter.allows(player) else {
            badName = true
            return
        }
        busy = true
        Task { @MainActor in
            do {
                try await groups.createGroup(name: name.trimmed, player: player.trimmed)
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// Davet bağlantısına dokununca: GRUP DAVETİ
struct OSGroupJoinDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let key: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var info: GroupSync.InviteInfo? = nil
    @State var player = ""
    @State var busy = false
    @State var rulesOK = GroupRules.accepted
    @State var badName = false

    var body: some View {
        Group {
            if !rulesOK {
                OSGroupRulesView(onAccept: {
                    GroupRules.accept()
                    rulesOK = true
                }, onCancel: onClose)
            } else {
                OSDialogWindow(title: "GRUP DAVETİ", icon: .osGrup, onClose: onClose) {
                    if let info = info {
                        let ready = !player.trimmed.isEmpty && !busy
                        VStack(alignment: .leading, spacing: 10) {
                            VStack(spacing: 4) {
                                PixelArt(sprite: .osGrup, unit: 3)
                                Text(verbatim: "\(info.founder) seni")
                                    .font(OSPal.text(24))
                                    .foregroundColor(OSPal.label)
                                Text(verbatim: info.name)
                                    .font(OSPal.text(34))
                                    .foregroundColor(OSPal.navy)
                                Text(verbatim: "grubuna çağırıyor · \(info.count) oyuncu")
                                    .font(OSPal.text(22))
                                    .foregroundColor(OSPal.label)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .combine)
                            OSInputField(label: "Oyuncu adın", text: $player, maxLength: 10, autofocus: true) {
                                if ready {
                                    join(info)
                                }
                            }
                            if badName {
                                OSBadNameText()
                            }
                            OSDialogButtons(items: [
                                .init(title: "Vazgeç", action: onClose),
                                .init(title: busy ? "Katılınıyor…" : "Katıl", isDefault: true, disabled: !ready,
                                      action: { join(info) }),
                            ])
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            OSDialogMessage(icon: .osInfo, lines: [("Davet yükleniyor…", OSPal.ink)])
                            OSDialogButtons(items: [.init(title: "Vazgeç", action: onClose)])
                        }
                    }
                }
            }
        }
        .task { @MainActor in
            if player.isEmpty {
                player = engine.groups.last?.player ?? ""
            }
            do {
                info = try await groups.inviteInfo(key)
            } catch {
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
        .onChange(of: player) { _, _ in
            badName = false
        }
    }

    private func join(_ info: GroupSync.InviteInfo) {
        guard !busy else { return }
        guard NameFilter.allows(player) else {
            badName = true
            return
        }
        busy = true
        Task { @MainActor in
            do {
                try await groups.join(info, player: player.trimmed)
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// GRUP ADI ya da OYUNCU ADIN değiştir
struct OSGroupEditDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let groupID: String
    let field: GroupField
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var text = ""
    @State var busy = false
    @State var badName = false

    var body: some View {
        let isGroup = field == .groupName
        let ready = !text.trimmed.isEmpty && !busy
        OSDialogWindow(title: isGroup ? "GRUP ADI" : "OYUNCU ADIN", icon: .osGrup, onClose: onClose) {
            VStack(alignment: .leading, spacing: 10) {
                OSInputField(label: isGroup ? "Yeni grup adı" : "Yeni oyuncu adın", text: $text,
                             maxLength: isGroup ? 14 : 10, autofocus: true) {
                    if ready {
                        save()
                    }
                }
                if badName {
                    OSBadNameText()
                }
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: busy ? "Kaydediliyor…" : "Kaydet", isDefault: true, disabled: !ready, action: save),
                ])
            }
        }
        .onAppear {
            let m = engine.groups.first { $0.id == groupID }
            if isGroup {
                text = groups.snapshots[groupID]?.name ?? m?.name ?? ""
            } else {
                text = m?.player ?? ""
            }
        }
        .onChange(of: text) { _, _ in
            badName = false
        }
    }

    private func save() {
        guard !busy else { return }
        guard NameFilter.allows(text) else {
            badName = true
            return
        }
        busy = true
        let value = text.trimmed
        Task { @MainActor in
            do {
                if field == .groupName {
                    try await groups.renameGroup(groupID, to: value)
                } else {
                    try await groups.renamePlayer(groupID, to: value)
                }
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// GRUPTAN ÇIKILSIN MI? / GRUP SİLİNSİN Mİ? / ÜYE ÇIKARILSIN MI? / ÜYE ENGELLENSİN Mİ?
struct OSGroupConfirmDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let kind: GroupConfirm
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var busy = false

    private var title: String {
        switch kind {
        case .leave: return "GRUPTAN ÇIKILSIN MI?"
        case .delete: return "GRUP SİLİNSİN Mİ?"
        case .kick: return "ÜYE ÇIKARILSIN MI?"
        case .ban: return "ÜYE ENGELLENSİN Mİ?"
        }
    }

    private var warning: String {
        switch kind {
        case .delete: return "Tüm oyuncular gruptan çıkar. Geri alınamaz."
        case .ban: return "Gruptan çıkar, davet bağlantısıyla da geri dönemez."
        default: return "Tekrar katılmak için davet gerekir."
        }
    }

    private var button: String {
        switch kind {
        case .leave: return "Çık"
        case .delete: return "Sil"
        case .kick: return "Çıkar"
        case .ban: return "Engelle"
        }
    }

    var body: some View {
        let gid = kind.groupID
        let name = groups.snapshots[gid]?.name ?? engine.groups.first { $0.id == gid }?.name ?? ""
        let count = groups.snapshots[gid]?.members.count ?? 0
        let detail: String
        switch kind {
        case .kick(_, _, let player), .ban(_, _, let player):
            detail = "\(player) · \(name)"
        default:
            detail = count > 0 ? "\(name) · \(count) oyuncu" : name
        }
        return OSConfirmDialog(title: title, lines: [(detail, OSPal.ink), (warning, OSPal.red)],
                               button: button, busy: busy, onConfirm: run, onClose: onClose)
    }

    private func run() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            do {
                switch kind {
                case .leave(let g):
                    try await groups.leave(g)
                case .delete(let g):
                    try await groups.deleteGroup(g)
                case .kick(let g, let member, _):
                    try await groups.kick(g, memberID: member)
                case .ban(let g, let member, _):
                    try await groups.ban(g, memberID: member)
                }
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// ÜYELER listesinde birine dokununca: Bildir, Engelle; kurucuysan Gruptan çıkar
struct OSGroupMemberDialog: View {
    @EnvironmentObject var groups: GroupSync
    @Environment(\.openURL) var openURL
    let groupID: String
    let memberID: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let snap = groups.snapshots[groupID]
        let owner = groups.memberships.first { $0.id == groupID }?.owner ?? false
        if let mem = snap?.members.first(where: { $0.id == memberID && !$0.me }) {
            let blocked = groups.blocked.contains(mem.blockKey)
            OSDialogWindow(title: "ÜYE", icon: .osGrup, onClose: onClose) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        PixelArt(sprite: .osGrup, unit: 2)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: mem.payload.n)
                                .font(OSPal.text(32))
                                .foregroundColor(OSPal.ink)
                            Text(verbatim: snap?.name ?? "")
                                .font(OSPal.text(20))
                                .foregroundColor(OSPal.label)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    OSHelpText(text: help(owner: owner, blocked: blocked))
                    VStack(spacing: 8) {
                        action("Bildir…") {
                            report(mem, groupName: snap?.name ?? "")
                        }
                        if owner {
                            action("Gruptan çıkar", danger: true) {
                                onDialog(.groupConfirm(.kick(groupID, mem.id, mem.payload.n)))
                            }
                            action("Engelle", danger: true) {
                                onDialog(.groupConfirm(.ban(groupID, mem.id, mem.payload.n)))
                            }
                        } else if !blocked {
                            action("Engelle", danger: true) {
                                groups.setBlocked(mem, true)
                                onClose()
                            }
                        }
                        if blocked {
                            action("Engeli kaldır") {
                                groups.setBlocked(mem, false)
                                onClose()
                            }
                        }
                    }
                    OSDialogButtons(items: [.init(title: "Vazgeç", isDefault: true, action: onClose)])
                }
            }
        } else {
            OSNoticeDialog(title: "ÜYE", text: "Bu oyuncu artık grupta değil.", onClose: onClose)
        }
    }

    private func action(_ title: String, danger: Bool = false, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(verbatim: title)
                .font(OSPal.text(24))
                .foregroundColor(danger ? OSPal.red : OSPal.ink)
        }
        .buttonStyle(OSButtonStyle())
        .frame(height: 38)
    }

    private func help(owner: Bool, blocked: Bool) -> String {
        let report = "Bildir: uygunsuz bir adı ya da davranışı bize bildirir."
        if owner {
            return "Çıkar: davet bağlantısıyla geri dönebilir. Engelle: bir daha katılamaz. " + report
        }
        if blocked {
            return "Bu oyuncuyu engelledin, sıralamada görmüyorsun. " + report
        }
        return "Engelle: bu oyuncuyu artık sıralamada görmezsin. " + report
    }

    private func report(_ mem: GroupSync.Member, groupName: String) {
        guard let url = GroupReport.mailURL(groupID: groupID, groupName: groupName, member: mem) else { return }
        openURL(url) { accepted in
            if accepted {
                onClose()
            } else {
                onDialog(.notice("E-POSTA AÇILAMADI",
                                 "Bildirimini \(GroupReport.address) adresine gönder. Grubun ve oyuncunun adını yazman yeterli."))
            }
        }
    }
}

/// Görünüm > Duvar kâğıdı: dokuz duvar kâğıdı, hepsi Chronie OS'la bedava. Dokununca hemen değişir.
struct OSWallpaperDialog: View {
    @AppStorage(ShopChoice.key("duvar")) private var choice = "duvar.krem"
    let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    var body: some View {
        let current = ShopChoice.current("duvar")
        OSDialogWindow(title: "Duvar kâğıdı", icon: .osLogo, onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(ShopItems.osEkleri, id: \.id) { it in
                        Button {
                            ShopChoice.select(it.id)
                            choice = it.id
                            Feedback.shared.tap()
                        } label: {
                            VStack(spacing: 4) {
                                ShopItemPreview(item: it, look: .os, side: 64)
                                    .padding(3)
                                    .overlay(Rectangle().strokeBorder(current == it.id ? OSPal.navy : Color.clear,
                                                                      lineWidth: 3))
                                Text(verbatim: it.osName)
                                    .font(OSPal.text(20))
                                    .foregroundColor(current == it.id ? OSPal.navy : OSPal.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(it.osName + (current == it.id ? ", seçili" : ""))
                    }
                }
                OSDialogButtons(items: [.init(title: "Tamam", isDefault: true, action: onClose)])
            }
        }
    }
}
