import SwiftUI
import UniformTypeIdentifiers

/// UZAY: Sistem Ayarları (ana ekranda astronota dokununca). Ses ve titreşim, bildirimler, kilit ekranı, tema, yedek,
/// hakkında ve sıfırla.
struct UzaySettingsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void
    @AppStorage(SettingsKey.sound) var soundOn = true
    @AppStorage(SettingsKey.haptics) var hapticsOn = true
    @AppStorage(SettingsKey.theme) var themeRaw = AppTheme.arcade.rawValue
    @AppStorage(SettingsKey.lockScreen) var lockOn = true
    @AppStorage(SettingsKey.ambient) var ambientOn = false
    @ObservedObject var reminder = MorningReminder.shared
    @State var exporting = false
    @State var importing = false
    @State var document: BackupDocument? = nil

    private var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayM.subTop) {
                content
            }
            UzayPageHeader(back: "KOKPİT", title: "SİSTEM AYARLARI", onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private var content: some View {
        let today = DayKey.key(Date())
        let last = engine.data.lastBackup.map { UzayFmt.short(DayKey.key(ms: $0), today: today) }
        return VStack(alignment: .leading, spacing: 0) {
            UzaySection(title: "SES VE TİTREŞİM")
                .padding(.top, 4.67)
            UzayCheck(label: "SES", on: soundOn) {
                soundOn.toggle()
                if soundOn {
                    Feedback.shared.play(.baslat)   // açınca örnek ses
                }
            }
            .padding(.top, 4)
            UzayCheck(label: "TİTREŞİM", on: hapticsOn) {
                hapticsOn.toggle()
                if hapticsOn {
                    Feedback.shared.tap()   // açınca örnek titreşim
                }
            }
            UzayCheck(label: "ORTAM SESİ", on: ambientOn) {
                ambientOn.toggle()
                AmbientPlayer.shared.update()
            }
            UzaySection(title: "BİLDİRİMLER")
                .padding(.top, 12)
            UzayCheck(label: "SABAH HATIRLATMASI", on: reminder.isOn) {
                Task { @MainActor in
                    if await reminder.toggle() {
                        onDialog(.reminderBlocked)
                    }
                }
            }
            .padding(.top, 4)
            UzayHelp(text: "Bir gün her zamankinin yarısından az çalışırsan ertesi sabah 09:00'da bir hatırlatma gelir.")
                .padding(.leading, 26)
                .padding(.trailing, UzayM.text)
                .padding(.top, 1.33)
            if BuildKind.isTestFlight {
                Button {
                    Task { @MainActor in
                        if await reminder.sendTest() {
                            onDialog(.notice("TEST BİLDİRİMİ", ReminderText.testSent))
                        } else {
                            onDialog(.reminderBlocked)
                        }
                    }
                } label: {
                    Text("TEST BİLDİRİMİ GÖNDER · YALNIZCA TESTFLIGHT")
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(UzayPal.amber)
                        .underline()
                        .frame(height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, 26)
                .accessibilityLabel("Test bildirimi gönder. Yalnızca TestFlight'ta.")
            }
            UzaySection(title: "KİLİT EKRANI")
                .padding(.top, 12)
            UzayCheck(label: "KİLİT EKRANINDA GÖSTER", on: lockOn) {
                lockOn.toggle()
                engine.liveActivitySettingChanged()
            }
            .padding(.top, 4)
            UzayHelp(text: "Kapatırsan kronometre kilit ekranında ve Dynamic Island'da görünmez.")
                .padding(.leading, 26)
                .padding(.trailing, UzayM.text)
                .padding(.top, 1.33)
            UzaySection(title: "TEMA")
                .padding(.top, 12)
            themeRow(.uzay, label: "UZAY")
                .padding(.top, 4)
            themeRow(.arcade, label: "ARCADE")
            themeRow(.os, label: "CHRONİE OS")
            UzaySection(title: "YEDEK")
                .padding(.top, 12)
            UzayLeader(label: "SON YEDEK", value: last ?? "HENÜZ YOK")
                .frame(height: 18)
                .padding(.top, 4)
            UzayHelp(text: "Kayıtlarını ve dükkândan aldıklarını dosya olarak saklar. iCloud Drive'a kaydedersen "
                     + "telefonun değişse de kaybolmaz.")
                .padding(.horizontal, 8.67)
                .padding(.top, 4)
            HStack(spacing: 6.67) {
                Button("YEDEK AL") {
                    document = BackupDocument(data: engine.data)
                    exporting = true
                }
                .buttonStyle(UzayButtonStyle())
                .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                              defaultFilename: "Chronie-Yedek-\(today)") { result in
                    if case .success = result {
                        engine.markBackup()
                    }
                }
                Button("YEDEKTEN YÜKLE") {
                    importing = true
                }
                .buttonStyle(UzayButtonStyle())
                .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .plainText]) { result in
                    switch result {
                    case .success(let url):
                        do {
                            onDialog(.restore(try Backup.read(url)))
                        } catch {
                            onDialog(.notice("YEDEK OKUNAMADI", "Bu dosya bir Chronie yedeği değil ya da bozulmuş."))
                        }
                    case .failure:
                        break
                    }
                }
            }
            .padding(.horizontal, UzayM.box)
            .padding(.top, 8)
            UzaySection(title: "HAKKINDA")
                .padding(.top, 12)
            UzayLeader(label: "SÜRÜM", value: version)
                .frame(height: 18)
                .padding(.top, 4)
            Link(destination: AppLinks.privacy) {
                UzayLinkRow(label: "GİZLİLİK POLİTİKASI")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Gizlilik politikası")
            Link(destination: AppLinks.mail) {
                UzayLinkRow(label: "BİZE YAZ")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bize yaz")
            UzaySection(title: "SIFIRLA")
                .padding(.top, 12)
            UzayHelp(text: "Bütün çalışma kayıtlarını, notları, Bitirdiklerim listesini ve rozetleri siler. "
                     + "Uzay yolculuğun Dünya'ya döner. Grupların, ses ayarların ve dükkândan aldıkların kalır.")
                .padding(.horizontal, 8.67)
                .padding(.top, 4)
            Button("TÜM KAYITLARI SİL") {
                onDialog(.resetAll)
            }
            .buttonStyle(UzayButtonStyle(kind: .danger))
            .padding(.horizontal, UzayM.box)
            .padding(.top, 8)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w, alignment: .leading)
    }

    /// Tema seçeneği; alınmamış tema kilitli görünür, dokununca pazara yönlendiren pencere açılır
    private func themeRow(_ theme: AppTheme, label: String) -> some View {
        let on = AppTheme.effective(themeRaw) == theme
        let locked = theme.shopID.map { !engine.owns($0) } ?? false
        let price = theme.shopID.flatMap { ShopCatalog.theme(shopID: $0)?.price } ?? 0
        return Button {
            if locked, let id = theme.shopID {
                onDialog(.themeLocked(id))
            } else {
                themeRaw = theme.rawValue
            }
            Feedback.shared.tap()
        } label: {
            HStack(spacing: 7.33) {
                ZStack {
                    Circle()
                        .strokeBorder(locked ? UzayPal.dim : UzayPal.text, lineWidth: 1)
                    if on {
                        Circle()
                            .fill(UzayPal.bright)
                            .padding(3)
                    }
                }
                .frame(width: 10.67, height: 10.67)
                Text(verbatim: label)
                    .font(UzayPal.vt(12.67))
                    .foregroundColor(on ? UzayPal.bright : (locked ? UzayPal.dim : UzayPal.text))
                Spacer(minLength: 4)
                if locked {
                    UzayLock()
                        .frame(width: 7, height: 9)
                    Text(verbatim: "\(price) PUAN")
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(UzayPal.amber)
                    UzayTriangle()
                        .fill(UzayPal.amber)
                        .frame(width: 4, height: 6.67)
                }
            }
            .padding(.horizontal, 8.67)
            .frame(height: 18.67)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locked ? "\(label), kilitli, \(price) puan" : label)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : [])
    }
}

/// Asma kilit (sarı)
struct UzayLock: View {
    var color: Color = UzayPal.amber

    var body: some View {
        ZStack(alignment: .top) {
            Path { p in
                p.addArc(center: CGPoint(x: 3.5, y: 3.67), radius: 2.33, startAngle: .degrees(180),
                         endAngle: .degrees(360), clockwise: false)
                p.move(to: CGPoint(x: 1.17, y: 3.67))
                p.addLine(to: CGPoint(x: 1.17, y: 4.67))
                p.move(to: CGPoint(x: 5.83, y: 3.67))
                p.addLine(to: CGPoint(x: 5.83, y: 4.67))
            }
            .stroke(color, lineWidth: 1)
            Rectangle()
                .fill(color)
                .frame(width: 7, height: 5)
                .padding(.top, 4)
        }
        .frame(width: 7, height: 9, alignment: .top)
        .accessibilityHidden(true)
    }
}
