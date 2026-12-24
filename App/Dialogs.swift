import SwiftUI

/// Açılır pencereler
enum AppDialog: Identifiable {
    case edit(StudySession)
    case add(String)
    case delete(StudySession)
    case addDone
    case deleteDone(DoneItem)
    case badge(BadgeStatus)
    case newBadge(BadgeStatus)
    case restore(StudyData)
    /// AYARLAR > SIFIRLA: bütün kayıtlar silinsin mi?
    case resetAll
    case notice(String, String)
    /// AYARLAR: SINAV TARİHİ seç
    case examDate
    /// CHRONIE OS: Görünüm > Duvar kâğıdı
    case osWallpaper
    case highScore(day: String, previous: Int)
    case continueRun(Double)
    case groupCreate
    case groupJoin(String)
    case icloud
    case groupEdit(String, GroupField)
    case groupConfirm(GroupConfirm)
    /// ÜYELER listesinde birine dokununca (grup, üyenin kaydı)
    case groupMember(String, String)
    /// Dükkân: satın alma onayı (ürün kimliği)
    case buy(String)
    /// Ayarlar'da kilitli temaya dokununca (ürün kimliği)
    case themeLocked(String)
    /// SABAH HATIRLATMASI gelsin mi (bir kez sorulur; EVET'te iPhone'un izin sorusu çıkar)
    case reminderAsk
    /// Bildirimler iPhone ayarlarında kapalı
    case reminderBlocked
    /// BİTİRDİKLERİM > DERSLER (1.4): bir ders (tur bitir, geri al, sil) ve DERS EKLE
    case course(String)
    case addCourse
    /// TAKIM HEDEFİ (1.4): grubun haftalık hedefini değiştir (grup)
    case groupGoal(String)

    var id: String {
        switch self {
        case .edit(let s): return "edit-" + s.id
        case .add(let key): return "add-" + key
        case .delete(let s): return "delete-" + s.id
        case .addDone: return "addDone"
        case .deleteDone(let it): return "deleteDone-" + it.id
        case .badge(let b): return "badge-" + b.def.id
        case .newBadge(let b): return "newBadge-" + b.def.id
        case .restore: return "restore"
        case .resetAll: return "resetAll"
        case .notice(let title, _): return "notice-" + title
        case .examDate: return "examDate"
        case .osWallpaper: return "osWallpaper"
        case .highScore(let day, _): return "highScore-" + day
        case .continueRun(let due): return "continue-\(Int(due))"
        case .groupCreate: return "groupCreate"
        case .groupJoin(let key): return "groupJoin-" + String(key.prefix(8))
        case .icloud: return "icloud"
        case .groupEdit(let g, let f): return "groupEdit-\(g)-\(f == .groupName ? "n" : "p")"
        case .groupConfirm(let c): return "groupConfirm-" + c.id
        case .groupMember(let g, let m): return "groupMember-\(g)-\(m)"
        case .buy(let item): return "buy-" + item
        case .themeLocked(let item): return "themeLocked-" + item
        case .reminderAsk: return "reminderAsk"
        case .reminderBlocked: return "reminderBlocked"
        case .course(let id): return "course-" + id
        case .addCourse: return "addCourse"
        case .groupGoal(let g): return "groupGoal-" + g
        }
    }

    /// CONTINUE? ve sabah hatırlatması sorusu cevaplanmadan kapanmaz.
    var dismissible: Bool {
        switch self {
        case .continueRun, .reminderAsk:
            return false
        default:
            return true
        }
    }

    /// UZAY: silme pencereleri kırmızı çerçeveli
    var uzayDanger: Bool {
        switch self {
        case .delete, .deleteDone, .resetAll, .groupConfirm:
            return true
        default:
            return false
        }
    }
}

/// Kararan arka plan ve sarı çerçeveli, kırmızı sert gölgeli pencere. Boşluğa dokununca kapanır.
struct DialogLayer<Content: View>: View {
    var dismissible: Bool = true
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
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
                .frame(maxWidth: .infinity)
                .padding(EdgeInsets(top: 28, leading: 22, bottom: 24, trailing: 22))
                .background(Pal.boxBG)
                .overlay(Rectangle().strokeBorder(Pal.yellow, lineWidth: 4))
                .background(Rectangle().fill(Pal.red).offset(x: 8, y: 8))
                .padding(.leading, 20)
                .padding(.trailing, 28)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
    }
}

/// Pencere başlığının altındaki tarih ve kayıt satırı
struct DialogHead: View {
    let title: String
    let titleSize: CGFloat
    let dayKey: String
    let manual: Bool
    let line: String
    var duration: String? = nil

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: title, size: titleSize, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: DayFormat.long(dayKey))
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                HStack(spacing: 10) {
                    SessionIcon(manual: manual)
                    Text(verbatim: line)
                        .font(.pixel(10))
                        .foregroundColor(.white)
                        .fixedSize()
                    if let duration = duration {
                        Text(verbatim: duration)
                            .font(.pixel(10))
                            .foregroundColor(Pal.yellow)
                            .fixedSize()
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// SÜREYİ DÜZELT ve SÜRE EKLE: saat ve dakika +/- ile seçilir; 00:00 iken kaydedilemez.
struct DurationDialog: View {
    enum Mode {
        case edit(StudySession)
        case add(String)
    }

    @EnvironmentObject var engine: StopwatchEngine
    let mode: Mode
    let onClose: () -> Void
    @State var h: Int
    @State var m: Int
    let h0: Int
    let m0: Int

    init(mode: Mode, onClose: @escaping () -> Void) {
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
        VStack(spacing: 16) {
            switch mode {
            case .edit(let s):
                DialogHead(title: "SÜREYİ DÜZELT", titleSize: 16, dayKey: s.day, manual: s.k == "man",
                           line: DayFormat.sessionLabel(s))
            case .add(let key):
                DialogHead(title: "SÜRE EKLE", titleSize: 16, dayKey: key, manual: true, line: "ELLE EKLENEN")
            }
            HStack(alignment: .top, spacing: 56) {
                SpinnerColumn(value: h, label: "SAAT", name: "Saati",
                              onUp: { h = min(23, h + 1) }, onDown: { h = max(0, h - 1) })
                SpinnerColumn(value: m, label: "DAKİKA", name: "Dakikayı",
                              onUp: { m = (m + 1) % 60 }, onDown: { m = (m + 59) % 60 })
            }
            .padding(.vertical, 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button(primaryTitle, action: save)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .disabled(h == 0 && m == 0)
            }
        }
    }

    private var primaryTitle: String {
        if case .edit = mode { return "KAYDET" }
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

/// KAYIT SİLİNSİN Mİ?
struct DeleteDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let session: StudySession
    let onClose: () -> Void

    var body: some View {
        let id = session.id
        let warn = ShopText.willRelock(engine.shopPreview { $0.sessions.removeAll { $0.id == id } })
        VStack(spacing: 16) {
            DialogHead(title: "KAYIT SİLİNSİN Mİ?", titleSize: 14, dayKey: session.day, manual: session.k == "man",
                       line: DayFormat.sessionLabel(session), duration: TimeText.hmShort(session.dur))
            if let warn {
                HelpText(text: warn)
            }
            Color.clear.frame(height: 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("SİL") {
                    engine.deleteSession(id: session.id)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .danger))
            }
        }
    }
}

/// Bir sayı ve üstünde/altında camgöbeği +/- düğmeleri
struct SpinnerColumn: View {
    let value: Int
    let label: String
    /// Sesli okuma için: "Saati artır"
    let name: String
    let onUp: () -> Void
    let onDown: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            RepeatButton(up: .c2CPlus, down: .c2CPlusDown, action: onUp)
                .accessibilityLabel("\(name) artır")
            ShadowText(text: String(format: "%02d", value), size: 38, color: Pal.yellow, shadow: Pal.red, offset: 4)
            RepeatButton(up: .c2CMinus, down: .c2CMinusDown, action: onDown)
                .accessibilityLabel("\(name) azalt")
            Text(label)
                .font(.pixel(9))
                .foregroundColor(Pal.grey)
        }
    }
}

/// Basılı tutunca tekrar eden piksel düğme (dakikayı hızlıca artırmak için).
struct RepeatButton: View {
    let up: Sprite
    let down: Sprite
    let action: () -> Void
    @State var pressed = false
    @State var repeater: Task<Void, Never>? = nil

    var body: some View {
        PixelArt(sprite: pressed ? down : up, unit: 3)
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

/// Pencere içindeki açıklama: VT323 yazı tipiyle
struct HelpText: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.custom("VT323-Regular", fixedSize: 20))
            .foregroundColor(Color(rgb: 0xb8b8d0))
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Yanıp sönen yazı (NEW)
struct BlinkText: View {
    let text: String
    let size: CGFloat
    let color: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            Text(verbatim: text)
                .font(.pixel(size))
                .foregroundColor(color)
                .opacity(Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0)
        }
        .accessibilityLabel(text)
    }
}

/// İŞ EKLE: bugün bitirilen büyük işin adı
struct AddDoneDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        VStack(spacing: 16) {
            ShadowText(text: "İŞ EKLE", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(alignment: .leading, spacing: 8) {
                Text("NE BİTİRDİN?")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(.pixel(10))
                    .foregroundColor(.white)
                    .tint(Pal.yellow)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($focused)
                    .onSubmit {
                        if !empty {
                            save()
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Color.black)
                    .overlay(Rectangle().strokeBorder(focused ? Pal.yellow : Pal.boxLine, lineWidth: 2))
                    .accessibilityLabel("Ne bitirdin?")
                Text(verbatim: "TARİH: \(DayFormat.short(DayKey.key(Date()), today: DayKey.key(Date()))) · BUGÜN")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("EKLE", action: save)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .disabled(empty)
            }
        }
        .onChange(of: text) { _, newValue in
            let up = String(newValue.uppercased(with: Locale(identifier: "tr_TR")).prefix(24))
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

/// Bitirilen işi silme onayı
struct DeleteDoneDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let item: DoneItem
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: "İŞ SİLİNSİN Mİ?", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: DayFormat.short(DayKey.key(ms: item.at), today: DayKey.key(Date())))
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                HStack(spacing: 10) {
                    PixelArt(sprite: .flag, unit: 2, tint: Pal.green)
                    Text(verbatim: item.t)
                        .font(.pixel(10))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .accessibilityElement(children: .combine)
            Color.clear.frame(height: 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("SİL") {
                    engine.deleteDone(id: item.id)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .danger))
            }
        }
    }
}

/// Rozet ayrıntısı
struct BadgeDialog: View {
    let badge: BadgeStatus
    let onClose: () -> Void

    var body: some View {
        let today = DayKey.key(Date())
        VStack(spacing: 16) {
            CoinView(glyph: badge.shownGlyph, palette: badge.palette, on: badge.earned != nil, unit: 4)
            ShadowText(text: badge.shownName, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            if !badge.hidden {
                Text(verbatim: "\(badge.def.tier.name) · \(badge.def.tier.points) PUAN")
                    .font(.pixel(8))
                    .foregroundColor(Color(rgb: badge.def.tier.palette.colors.face))
            }
            HelpText(text: badge.hidden ? "Bu rozet gizli. Nasıl kazanılacağını zamanla keşfedeceksin." : badge.def.info)
            if let day = badge.earned {
                Text(verbatim: "KAZANDIN · \(DayFormat.short(day, today: today))")
                    .font(.pixel(8))
                    .foregroundColor(Pal.green)
            } else {
                Text(verbatim: badge.hidden ? "GİZLİ ROZET" : (badge.progress ?? "HENÜZ KAZANILMADI"))
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                    .multilineTextAlignment(.center)
            }
            Button("TAMAM", action: onClose)
                .buttonStyle(PillButtonStyle(kind: .primary))
        }
    }
}

/// YENİ ROZET: rozet kazanınca
struct NewBadgeDialog: View {
    let badge: BadgeStatus
    let onBadges: () -> Void
    let onClose: () -> Void

    var body: some View {
        let today = DayKey.key(Date())
        VStack(spacing: 16) {
            ShadowText(text: "YENİ ROZET!", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
            CoinView(glyph: badge.def.glyph, palette: badge.palette, on: true, unit: 4)
            Text(verbatim: badge.def.name)
                .font(.pixel(12))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Text(verbatim: "\(badge.def.tier.name) · +\(badge.def.tier.points) PUAN")
                .font(.pixel(9))
                .foregroundColor(Color(rgb: badge.def.tier.palette.colors.face))
            HelpText(text: BadgeCatalog.wonText(badge.def))
            if let day = badge.earned {
                Text(verbatim: "KAZANDIN · \(DayFormat.short(day, today: today))")
                    .font(.pixel(8))
                    .foregroundColor(Pal.green)
            }
            HStack(spacing: 12) {
                Button("ROZETLER", action: onBadges)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("TAMAM", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}

/// Yedekten yükleme onayı
struct RestoreDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let data: StudyData
    let onClose: () -> Void

    var body: some View {
        let days = Set(data.sessions.map { $0.day }).count
        let backup = data
        let warn = ShopText.willRelock(engine.shopPreview { $0 = StopwatchEngine.restored(backup, current: $0) })
        VStack(spacing: 16) {
            ShadowText(text: "YEDEK YÜKLENSİN Mİ?", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: "\(data.sessions.count) OTURUM · \(days) GÜN · \(data.done?.count ?? 0) İŞ")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                Text(verbatim: "TELEFONDAKİ KAYITLARIN\nYERİNE GEÇER")
                    .font(.pixel(8))
                    .foregroundColor(Pal.stopLabel)
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
            }
            .accessibilityElement(children: .combine)
            if let warn {
                HelpText(text: warn)
            }
            Color.clear.frame(height: 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("YÜKLE") {
                    engine.replaceData(data)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}

/// SIFIRLA: HER ŞEY SİLİNSİN Mİ?
struct ResetDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let data = engine.data
        let days = Set(data.sessions.map { $0.day }).count
        let preview = engine.resetPreview()
        VStack(spacing: 16) {
            ShadowText(text: "HER ŞEY SİLİNSİN Mİ?", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: "\(data.sessions.count) OTURUM · \(days) GÜN · \(data.done?.count ?? 0) İŞ")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                Text(verbatim: "GERİ ALINAMAZ")
                    .font(.pixel(8))
                    .foregroundColor(Pal.stopLabel)
            }
            .accessibilityElement(children: .combine)
            HelpText(text: "Önce SAVE POINT ile yedek alabilirsin. Grup üyeliklerin, ses ayarların, dükkândan aldıkların ve kronometreyle kazandığın puanlar kalır; elle eklenen sürelerin puanı silinir.")
            if preview.lost > 0 || !preview.relock.isEmpty {
                HelpText(text: ShopText.resetLoss(preview.lost, preview.relock))
            }
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("SİL") {
                    engine.resetAll()
                    onDialog(.notice("SIFIRLANDI", "Bütün kayıtlar silindi. Kronometre sıfırdan başlıyor."))
                }
                .buttonStyle(PillButtonStyle(kind: .danger))
            }
        }
    }
}

/// Bilgi penceresi (ör. yedek okunamadı)
struct NoticeDialog: View {
    let title: String
    let text: String
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: title, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            HelpText(text: text)
            Button("TAMAM", action: onClose)
                .buttonStyle(PillButtonStyle(kind: .primary))
        }
    }
}

/// NEW HIGH SCORE!: bugün önceki en iyi gün geçildi
struct HighScoreDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let day: String
    let previous: Int
    let onClose: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let total = engine.dayTotals(at: context.date)[day] ?? 0
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    BlinkText(text: "NEW", size: 10, color: Pal.cyan)
                    ShadowText(text: "HIGH SCORE!", size: 18, color: Pal.yellow, shadow: Pal.red, offset: 3)
                }
                CoinView(glyph: "trophy", palette: .y, unit: 3)
                ShadowText(text: TimeText.hm(total), size: 32, color: Pal.yellow, shadow: Pal.red, offset: 4)
                HStack(spacing: 12) {
                    Text(verbatim: "ESKİ REKOR \(TimeText.hm(previous))")
                        .foregroundColor(Pal.grey)
                    Text(verbatim: "+\(TimeText.hmShort(max(0, total - previous)))")
                        .foregroundColor(Pal.green)
                }
                .font(.pixel(8))
                Button("DEVAM", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}

/// CONTINUE?: kronometre 4 saattir hiç durmadan çalışıyor. Cevap yoksa sorunun anında molaya alınır.
struct ContinueDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    /// Sorunun sorulduğu an (milisaniye)
    let due: Double
    let onClose: () -> Void
    @State var left = 9

    var body: some View {
        let hours = max(4, Int((Date().ms - (due - StopwatchEngine.continueAfterMs)) / 3_600_000))
        VStack(spacing: 16) {
            ShadowText(text: "CONTINUE?", size: 20, color: Pal.yellow, shadow: Pal.red, offset: 3)
            ShadowText(text: "\(left)", size: 48, color: Pal.yellow, shadow: Pal.red, offset: 5)
            HelpText(text: "\(hours) saattir hiç ara vermeden çalışıyorsun. Hâlâ masanın başında mısın?")
            HStack(spacing: 12) {
                Button("MOLA VER") {
                    engine.pauseAt(due)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("DEVAM") {
                    engine.continueYes()
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
            }
            Text(verbatim: "CEVAP YOKSA KRONOMETRE\nBU ANDA MOLAYA ALINIR")
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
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
