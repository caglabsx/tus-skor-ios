import SwiftUI

// UZAY pencereleri: koyu yeşil panel, çift çerçeve (silme pencerelerinde kırmızı), fosfor yazılar.
// Pencereler tuvalin dışında, ekranın ortasında durur; klavye açılınca yukarı kayar.

/// Kararan arka plan ve ortada yeşil panel. Boşluğa dokununca kapanır.
struct UzayDialogLayer<Content: View>: View {
    var dismissible = true
    var danger = false
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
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
                .padding(.horizontal, 16)
                .padding(.top, 20)
                .padding(.bottom, 16)
                .frame(width: 290)
                .background(UzayPal.dark.opacity(0.97))
                .overlay(UzayScanlines().allowsHitTesting(false))
                .overlay(Rectangle().strokeBorder(danger ? UzayPal.red : UzayPal.bright, lineWidth: 1))
                .overlay(Rectangle().strokeBorder(danger ? UzayPal.redDim : UzayPal.line, lineWidth: 0.67).padding(2.67))
                .shadow(color: (danger ? UzayPal.red : UzayPal.glow).opacity(0.35), radius: 8)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
    }
}

/// Pencere başlığı
struct UzayDialogTitle: View {
    let text: String
    var color: Color = UzayPal.bright

    var body: some View {
        Text(verbatim: text)
            .font(.pixel(11))
            .foregroundColor(color)
            .multilineTextAlignment(.center)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .uzayGlow(color, radius: 2.5)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Pencerede ortalanmış satır
struct UzayDialogLine: View {
    let text: String
    var color: Color = UzayPal.text
    var size: CGFloat = 12

    var body: some View {
        Text(verbatim: text)
            .font(UzayPal.vt(size))
            .foregroundColor(color)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Pencerenin altındaki iki düğme
struct UzayDialogButtons: View {
    let cancel: String
    let confirm: String
    var danger = false
    var confirmEnabled = true
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(cancel, action: onCancel)
                .buttonStyle(UzayButtonStyle(kind: .normal, height: 32))
            Button(confirm, action: onConfirm)
                .buttonStyle(UzayButtonStyle(kind: danger ? .danger : .bright, height: 32))
                .disabled(!confirmEnabled)
        }
    }
}

/// Tek düğme (TAMAM, DEVAM)
struct UzayDialogOK: View {
    var label = "TAMAM"
    let action: () -> Void

    var body: some View {
        Button(label, action: action)
            .buttonStyle(UzayButtonStyle(kind: .bright, height: 32))
    }
}

// MARK: Süre

/// SÜREYİ DÜZELT ve SÜRE EKLE: saat ve dakika +/- ile seçilir; 00:00 iken kaydedilemez.
struct UzayDurationDialog: View {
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

    var body: some View {
        VStack(spacing: 12) {
            switch mode {
            case .edit(let s):
                UzayDialogTitle(text: "SÜREYİ DÜZELT")
                VStack(spacing: 3) {
                    UzayDialogLine(text: UzayFmt.dayTitle(s.day), color: UzayPal.dim, size: 11.33)
                    UzayDialogLine(text: DayFormat.sessionLabel(s).replacingOccurrences(of: "-", with: "–"), size: 13.33)
                }
                .accessibilityElement(children: .combine)
            case .add(let key):
                UzayDialogTitle(text: "SÜRE EKLE")
                VStack(spacing: 3) {
                    UzayDialogLine(text: UzayFmt.dayTitle(key), color: UzayPal.dim, size: 11.33)
                    UzayDialogLine(text: "ELLE EKLENEN", size: 13.33)
                }
                .accessibilityElement(children: .combine)
            }
            HStack(alignment: .top, spacing: 40) {
                UzaySpinner(value: h, label: "SAAT", name: "Saati",
                            onUp: { h = min(23, h + 1) }, onDown: { h = max(0, h - 1) })
                UzaySpinner(value: m, label: "DAKİKA", name: "Dakikayı",
                            onUp: { m = (m + 1) % 60 }, onDown: { m = (m + 59) % 60 })
            }
            .padding(.vertical, 4)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: primaryTitle, confirmEnabled: h > 0 || m > 0,
                              onCancel: onClose, onConfirm: save)
        }
    }

    private var primaryTitle: String {
        if case .edit = mode {
            return "KAYDET"
        }
        return "EKLE"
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

/// Bir sayı ve üstünde/altında +/- düğmeleri
struct UzaySpinner: View {
    let value: Int
    let label: String
    /// Sesli okuma için: "Saati artır"
    let name: String
    let onUp: () -> Void
    let onDown: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            UzayRepeatButton(plus: true, action: onUp)
                .accessibilityLabel("\(name) artır")
            UzaySegmentTime(text: String(format: "%02d", value))
                .frame(width: 54, height: 44)
                .accessibilityLabel("\(value) \(label.lowercased(with: UzayFmt.tr))")
            UzayRepeatButton(plus: false, action: onDown)
                .accessibilityLabel("\(name) azalt")
            Text(verbatim: label)
                .font(UzayPal.vt(10.67))
                .foregroundColor(UzayPal.dim)
        }
    }
}

/// Basılı tutunca tekrar eden düğme (dakikayı hızlıca artırmak için)
struct UzayRepeatButton: View {
    let plus: Bool
    let action: () -> Void
    @State var pressed = false
    @State var repeater: Task<Void, Never>? = nil

    var body: some View {
        ZStack {
            Rectangle()
                .fill(pressed ? UzayPal.fill2 : Color.clear)
            Rectangle()
                .strokeBorder(UzayPal.bright, lineWidth: 1)
            Rectangle()
                .fill(UzayPal.bright)
                .frame(width: 10, height: 1.67)
            if plus {
                Rectangle()
                    .fill(UzayPal.bright)
                    .frame(width: 1.67, height: 10)
            }
        }
        .frame(width: 40, height: 26)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !pressed else { return }
                    pressed = true
                    action()
                    repeater?.cancel()
                    repeater = Task {
                        try? await Task.sleep(nanoseconds: 450_000_000)
                        while !Task.isCancelled {
                            action()
                            try? await Task.sleep(nanoseconds: 90_000_000)
                        }
                    }
                }
                .onEnded { _ in
                    pressed = false
                    repeater?.cancel()
                    repeater = nil
                }
        )
        .onDisappear {
            repeater?.cancel()
        }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            action()
        }
    }
}

// MARK: Silme ve yedek

/// KAYIT SİLİNSİN Mİ?
struct UzayDeleteDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let session: StudySession
    let onClose: () -> Void

    var body: some View {
        let id = session.id
        let warn = ShopText.willRelock(engine.shopPreview { $0.sessions.removeAll { $0.id == id } })
        VStack(spacing: 12) {
            UzayDialogTitle(text: "KAYIT SİLİNSİN Mİ?", color: UzayPal.red)
            VStack(spacing: 3) {
                UzayDialogLine(text: UzayFmt.dayTitle(session.day), color: UzayPal.dim, size: 11.33)
                UzayDialogLine(text: DayFormat.sessionLabel(session).replacingOccurrences(of: "-", with: "–")
                               + " · " + UzayFmt.dur(session.dur), size: 13.33)
            }
            .accessibilityElement(children: .combine)
            if let warn {
                UzayHelp(text: warn, color: UzayPal.amber, size: 11.33, center: true)
            }
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "SİL", danger: true, onCancel: onClose) {
                engine.deleteSession(id: session.id)
                onClose()
            }
            .padding(.top, 4)
        }
    }
}

/// YEDEK YÜKLENSİN Mİ?
struct UzayRestoreDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let data: StudyData
    let onClose: () -> Void

    var body: some View {
        let days = Set(data.sessions.map { $0.day }).count
        let backup = data
        let warn = ShopText.willRelock(engine.shopPreview { $0 = StopwatchEngine.restored(backup, current: $0) })
        VStack(spacing: 12) {
            UzayDialogTitle(text: "YEDEK YÜKLENSİN Mİ?")
            VStack(spacing: 4) {
                UzayDialogLine(text: "\(data.sessions.count) OTURUM · \(days) GÜN · \(data.done?.count ?? 0) İŞ")
                UzayDialogLine(text: "TELEFONDAKİ KAYITLARIN YERİNE GEÇER.", color: UzayPal.amber)
            }
            .accessibilityElement(children: .combine)
            if let warn {
                UzayHelp(text: warn, color: UzayPal.amber, size: 11.33, center: true)
            }
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "YÜKLE", onCancel: onClose) {
                engine.replaceData(data)
                onClose()
            }
            .padding(.top, 4)
        }
    }
}

/// SIFIRLA: HER ŞEY SİLİNSİN Mİ?
struct UzayResetDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let data = engine.data
        let days = Set(data.sessions.map { $0.day }).count
        let preview = engine.resetPreview()
        let loss = preview.lost > 0 || !preview.relock.isEmpty
            ? ShopText.resetLoss(preview.lost, preview.relock)
            : "Dükkândan aldıkların silinmez. Elle eklediğin sürelerden kazandığın puanlar sıfırlanır."
        VStack(spacing: 12) {
            UzayDialogTitle(text: "HER ŞEY SİLİNSİN Mİ?", color: UzayPal.red)
            VStack(spacing: 4) {
                UzayDialogLine(text: "\(data.sessions.count) OTURUM · \(days) GÜN · \(data.done?.count ?? 0) İŞ")
                UzayDialogLine(text: "BU İŞLEM GERİ ALINAMAZ.", color: UzayPal.red)
            }
            .accessibilityElement(children: .combine)
            UzayHelp(text: loss + " Uzay yolculuğun Dünya'ya döner.", color: UzayPal.amber, size: 11.33)
            UzayHelp(text: "Önce yedek alabilirsin. Grupların ve ses ayarların kalır.", size: 11.33)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "SİL", danger: true, onCancel: onClose) {
                engine.resetAll()
                onDialog(.notice("SIFIRLANDI", "Bütün kayıtlar silindi. Kronometre sıfırdan başlıyor."))
            }
            .padding(.top, 4)
        }
    }
}

// MARK: Bitirdiklerim

/// İŞ EKLE: bugün bitirilen büyük işin adı
struct UzayAddDoneDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        let today = DayKey.key(Date())
        VStack(spacing: 12) {
            UzayDialogTitle(text: "İŞ EKLE")
            VStack(alignment: .leading, spacing: 6) {
                Text("NE BİTİRDİN?")
                    .font(.pixel(7.33))
                    .foregroundColor(UzayPal.dim)
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(UzayPal.vt(16))
                    .foregroundColor(UzayPal.bright)
                    .tint(UzayPal.bright)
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
                    .frame(height: 34)
                    .overlay(Rectangle().strokeBorder(focused ? UzayPal.bright : UzayPal.line, lineWidth: 1))
                    .accessibilityLabel("Ne bitirdin?")
                Text(verbatim: "TARİH: \(UzayFmt.dayTitle(today)) · BUGÜN")
                    .font(UzayPal.vt(10.67))
                    .foregroundColor(UzayPal.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "EKLE", confirmEnabled: !empty, onCancel: onClose,
                              onConfirm: save)
                .padding(.top, 4)
        }
        .onChange(of: text) { _, newValue in
            let up = String(newValue.uppercased(with: UzayFmt.tr).prefix(24))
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

/// İŞ SİLİNSİN Mİ?
struct UzayDeleteDoneDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let item: DoneItem
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            UzayDialogTitle(text: "İŞ SİLİNSİN Mİ?", color: UzayPal.red)
            VStack(spacing: 6) {
                UzayDialogLine(text: UzayFmt.dayTitle(DayKey.key(ms: item.at)), color: UzayPal.dim, size: 11.33)
                HStack(spacing: 6) {
                    UzayFlagIcon()
                    Text(verbatim: item.t)
                        .font(UzayPal.vt(13.33))
                        .foregroundColor(UzayPal.bright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .accessibilityElement(children: .combine)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "SİL", danger: true, onCancel: onClose) {
                engine.deleteDone(id: item.id)
                onClose()
            }
            .padding(.top, 4)
        }
    }
}

// MARK: Rozetler

/// Rozet ayrıntısı: yama, ad, koşul ve ilerleme
struct UzayBadgeDialog: View {
    let badge: BadgeStatus
    let onClose: () -> Void

    var body: some View {
        let today = DayKey.key(Date())
        VStack(spacing: 10) {
            UzayPatch(glyph: badge.shownGlyph, on: badge.earned != nil, radius: 26)
            UzayDialogTitle(text: badge.shownName)
            UzayHelp(text: badge.hidden ? "Bu rozet gizli. Nasıl kazanılacağını zamanla keşfedeceksin." : badge.def.info,
                     color: UzayPal.text, size: 12, center: true)
            if let day = badge.earned {
                UzayDialogLine(text: "KAZANDIN · " + UzayFmt.short(day, today: today), color: UzayPal.bright)
            } else if badge.hidden {
                UzayDialogLine(text: "GİZLİ ROZET", color: UzayPal.dim)
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("İLERLEME")
                            .font(.pixel(7))
                            .foregroundColor(UzayPal.dim)
                        Spacer(minLength: 6)
                        Text(verbatim: badge.progress ?? "HENÜZ KAZANILMADI")
                            .font(UzayPal.vt(11.33))
                            .foregroundColor(UzayPal.bright)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    if let f = badge.fraction {
                        UzayLED(fraction: f, color: UzayPal.bright)
                            .frame(height: 6)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            UzayDialogOK(action: onClose)
                .padding(.top, 4)
        }
    }
}

/// YENİ ROZET: rozet kazanınca
struct UzayNewBadgeDialog: View {
    let badge: BadgeStatus
    let onBadges: () -> Void
    let onClose: () -> Void

    var body: some View {
        let today = DayKey.key(Date())
        VStack(spacing: 10) {
            UzayDialogTitle(text: "YENİ ROZET!", color: UzayPal.amber)
            UzayPatch(glyph: badge.def.glyph, on: true, radius: 26)
            UzayDialogLine(text: badge.def.name, color: UzayPal.bright, size: 14)
            UzayHelp(text: BadgeCatalog.wonText(badge.def), color: UzayPal.text, size: 12, center: true)
            if let day = badge.earned {
                UzayDialogLine(text: "KAZANDIN · " + UzayFmt.short(day, today: today), color: UzayPal.dim, size: 11.33)
            }
            UzayDialogButtons(cancel: "ROZETLER", confirm: "TAMAM", onCancel: onBadges, onConfirm: onClose)
                .padding(.top, 4)
        }
    }
}

// MARK: Bilgi ve uyarılar

/// Bilgi penceresi (ör. yedek okunamadı)
struct UzayNoticeDialog: View {
    let title: String
    let text: String
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            UzayDialogTitle(text: title)
            UzayHelp(text: text, color: UzayPal.text, size: 12, center: true)
            UzayDialogOK(action: onClose)
                .padding(.top, 4)
        }
    }
}

/// YENİ REKOR: bugün önceki en iyi gün geçildi
struct UzayHighScoreDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let day: String
    let previous: Int
    let onClose: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let total = engine.dayTotals(at: context.date)[day] ?? 0
            VStack(spacing: 10) {
                UzayDialogTitle(text: "YENİ REKOR!", color: UzayPal.amber)
                UzaySegmentTime(text: TimeText.hm(total))
                    .frame(width: 140, height: 54)
                    .padding(.vertical, 4)
                    .accessibilityLabel(TimeText.hmShort(total))
                HStack(spacing: 10) {
                    Text(verbatim: "ESKİ REKOR \(TimeText.hm(previous))")
                        .foregroundColor(UzayPal.dim)
                    Text(verbatim: "+\(TimeText.hmShort(max(0, total - previous)))")
                        .foregroundColor(UzayPal.bright)
                }
                .font(UzayPal.vt(12))
                .accessibilityElement(children: .combine)
                UzayDialogOK(label: "DEVAM", action: onClose)
                    .padding(.top, 4)
            }
        }
    }
}

/// HÂLÂ ORADA MISIN?: kronometre 4 saattir hiç durmadan çalışıyor. Cevap yoksa sorunun anında molaya alınır.
struct UzayContinueDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    /// Sorunun sorulduğu an (milisaniye)
    let due: Double
    let onClose: () -> Void
    @State var left = 9

    var body: some View {
        let hours = max(4, Int((Date().ms - (due - StopwatchEngine.continueAfterMs)) / 3_600_000))
        VStack(spacing: 10) {
            UzayDialogTitle(text: "HÂLÂ ORADA MISIN?", color: UzayPal.amber)
            UzaySegmentTime(text: "\(left)", color: Color(rgb: 0xffce6e))
                .frame(width: 34, height: 54)
                .padding(.vertical, 2)
                .accessibilityLabel("\(left) saniye")
            UzayHelp(text: "\(hours) saattir hiç ara vermeden çalışıyorsun. Hâlâ masanın başında mısın?",
                     color: UzayPal.text, size: 12, center: true)
            UzayDialogButtons(cancel: "MOLA VER", confirm: "DEVAM", onCancel: {
                engine.pauseAt(due)
                onClose()
            }, onConfirm: {
                engine.continueYes()
                onClose()
            })
            .padding(.top, 2)
            UzayHelp(text: "Cevap yoksa kronometre bu anda molaya alınır.", size: 10.67, center: true)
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

/// Ayarlar'da kilitli temaya dokununca
struct UzayThemeLockedDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let itemID: String
    let onShop: () -> Void
    let onClose: () -> Void

    var body: some View {
        let t = ShopCatalog.theme(shopID: itemID)
        let balance = engine.shopBalance(at: Date())
        VStack(spacing: 12) {
            UzayDialogTitle(text: "KİLİTLİ TEMA")
            UzayHelp(text: "\(t?.osName ?? "Bu") temasını Onur Panosu'ndaki Uzay Pazarı'ndan \(t?.price ?? 0) puanla "
                     + "alabilirsin. Şu an \(balance) puanın var.", color: UzayPal.text, size: 12, center: true)
            UzayDialogButtons(cancel: "TAMAM", confirm: "PAZARA GİT", onCancel: onClose, onConfirm: onShop)
                .padding(.top, 4)
        }
    }
}

/// YENİ SÜRÜM VAR
struct UzayAppUpdateDialog: View {
    let info: AppUpdateInfo
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 12) {
            UzayDialogTitle(text: "YENİ SÜRÜM VAR")
            UzayDialogLine(text: "CHRONIE \(info.version) · APP STORE'DA", color: UzayPal.bright, size: 13.33)
            if !info.notes.isEmpty {
                UzayHelp(text: info.notes, color: UzayPal.text, size: 12, center: true)
            }
            UzayDialogButtons(cancel: "SONRA", confirm: "GÜNCELLE", onCancel: {
                AppUpdateCheck.shared.snooze(info)
                onClose()
            }, onConfirm: {
                AppUpdateCheck.shared.snooze(info)
                openURL(info.url)
                onClose()
            })
            .padding(.top, 4)
        }
    }
}
