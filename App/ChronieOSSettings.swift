import SwiftUI
import UniformTypeIdentifiers

// MARK: AYARLAR

/// Ses ve titreşim, bildirimler, kilit ekranı, tema, yedek, hakkında ve sıfırla
struct OSSettingsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onDialog: (AppDialog) -> Void
    @AppStorage(SettingsKey.sound) var soundOn = true
    @AppStorage(SettingsKey.haptics) var hapticsOn = true
    @AppStorage(SettingsKey.theme) var themeRaw = AppTheme.arcade.rawValue
    @AppStorage(SettingsKey.cursor) var cursorOn = true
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

    /// Tema seçeneği; alınmamış tema kilitli görünür, dokununca dükkâna yönlendiren pencere açılır
    private func themeRadio(_ theme: AppTheme, label: String) -> some View {
        let locked = theme.shopID.map { !engine.owns($0) } ?? false
        let price = theme.shopID.flatMap { ShopCatalog.theme(shopID: $0)?.price } ?? 0
        return HStack(spacing: 10) {
            OSRadio(label: label, on: AppTheme.effective(themeRaw) == theme) {
                if locked, let id = theme.shopID {
                    onDialog(.themeLocked(id))
                } else {
                    themeRaw = theme.rawValue
                }
                Feedback.shared.tap()
            }
            .accessibilityLabel(locked ? "\(label), kilitli, \(price) puan" : label)
            if locked {
                PixelArt(sprite: .shopIcon("lock", os: true), unit: 1.5)
                    .accessibilityHidden(true)
                Text(verbatim: "\(price) puan")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.inkDim)
                    .accessibilityHidden(true)
            }
        }
    }

    var body: some View {
        let today = DayKey.key(Date())
        let last = engine.data.lastBackup.map { "Son yedek: " + OSFmt.short(DayKey.key(ms: $0), today: today) }
        ScrollView {
            VStack(spacing: 10) {
                OSGroupBox(title: "Ses ve titreşim") {
                    VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 32) {
                        OSCheckbox(label: "Ses", on: soundOn) {
                            soundOn.toggle()
                            if soundOn {
                                Feedback.shared.play(.baslat)
                            }
                        }
                        OSCheckbox(label: "Titreşim", on: hapticsOn) {
                            hapticsOn.toggle()
                            if hapticsOn {
                                Feedback.shared.tap()
                            }
                        }
                    }
                    OSCheckbox(label: "Ortam sesi (kronometre çalışırken)", on: ambientOn) {
                        ambientOn.toggle()
                        AmbientPlayer.shared.update()
                    }
                    }
                }
                .padding(.top, 8)
                OSGroupBox(title: "Bildirimler") {
                    VStack(alignment: .leading, spacing: 8) {
                        OSCheckbox(label: "Sabah hatırlatması", on: reminder.isOn) {
                            Task { @MainActor in
                                if await reminder.toggle() {
                                    onDialog(.reminderBlocked)
                                }
                            }
                        }
                        OSHelpText(text: "Bir gün her zamankinin yarısından az çalışırsan ertesi sabah 09:00'da bir hatırlatma gelir.")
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
                                Text("Test bildirimi gönder (yalnızca TestFlight)")
                                    .font(OSPal.text(22))
                                    .foregroundColor(OSPal.navy)
                                    .underline()
                                    .frame(height: 30)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                OSGroupBox(title: "Kilit ekranı") {
                    VStack(alignment: .leading, spacing: 8) {
                        OSCheckbox(label: "Kilit ekranında göster", on: lockOn) {
                            lockOn.toggle()
                            engine.liveActivitySettingChanged()
                        }
                        OSHelpText(text: "Kapatırsan kronometre kilit ekranında ve Dynamic Island'da görünmez.")
                    }
                }
                if AppTheme.choiceEnabled {
                    OSGroupBox(title: "Tema") {
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                themeRadio(.os, label: "Chronie OS")
                                themeRadio(.arcade, label: "Arcade")
                                themeRadio(.uzay, label: "Uzay")
                            }
                            // Dokunulan yere giden ok; grup işi sürerken kum saati
                            OSCheckbox(label: "Fare imleci", on: cursorOn) {
                                cursorOn.toggle()
                                Feedback.shared.tap()
                            }
                        }
                    }
                }
                OSGroupBox(title: "Yedek") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            PixelArt(sprite: .osDisk, unit: 2)
                            Text(verbatim: last ?? "Henüz yedek yok")
                                .font(OSPal.text(24))
                                .foregroundColor(OSPal.ink)
                        }
                        OSHelpText(text: "Kayıtlarını dosya olarak saklar. iCloud Drive'a kaydedersen telefonun değişse de kaybolmaz.")
                        HStack(spacing: 10) {
                            Button {
                                document = BackupDocument(data: engine.data)
                                exporting = true
                            } label: {
                                HStack(spacing: 6) {
                                    PixelArt(sprite: .osDownload, unit: 2)
                                    Text("Yedek al…")
                                        .font(OSPal.text(21))
                                }
                            }
                            .buttonStyle(OSButtonStyle())
                            .frame(height: 34)
                            Button {
                                importing = true
                            } label: {
                                HStack(spacing: 6) {
                                    PixelArt(sprite: .osUpload, unit: 2)
                                    Text("Yedekten yükle…")
                                        .font(OSPal.text(21))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                }
                            }
                            .buttonStyle(OSButtonStyle())
                            .frame(height: 34)
                        }
                    }
                }
                .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                              defaultFilename: "Chronie-Yedek-\(today)") { result in
                    if case .success = result {
                        engine.markBackup()
                    }
                }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .plainText]) { result in
                    if case .success(let url) = result {
                        do {
                            onDialog(.restore(try Backup.read(url)))
                        } catch {
                            onDialog(.notice("YEDEK OKUNAMADI", "Bu dosya bir Chronie yedeği değil ya da bozulmuş."))
                        }
                    }
                }
                OSGroupBox(title: "Hakkında") {
                    VStack(alignment: .leading, spacing: 4) {
                        OSLeaderRow(label: "Sürüm", value: version, size: 24)
                        linkRow("Gizlilik politikası", url: AppLinks.privacy)
                        linkRow("Bize yaz", url: AppLinks.mail)
                    }
                }
                OSGroupBox(title: "Sıfırla") {
                    VStack(alignment: .leading, spacing: 8) {
                        OSHelpText(text: "Bütün çalışma kayıtlarını, notları, Bitirdiklerim listesini ve rozetleri siler. Grupların, ses ayarların ve dükkândan aldıkların kalır.")
                        OSWideButton(icon: nil, title: "Tüm kayıtları sil…", color: OSPal.red, height: 36) {
                            onDialog(.resetAll)
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func linkRow(_ title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(verbatim: title)
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.navy)
                    .underline()
                Spacer()
                PixelArt(sprite: .osPlay, unit: 2, tint: OSPal.inkDim)
            }
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
    }
}
