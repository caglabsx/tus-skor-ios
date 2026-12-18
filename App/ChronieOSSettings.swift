import SwiftUI
import UniformTypeIdentifiers

// MARK: AYARLAR

/// Ses ve titreşim, tema, yedek, hakkında ve sıfırla
struct OSSettingsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onDialog: (AppDialog) -> Void
    @AppStorage(SettingsKey.sound) var soundOn = true
    @AppStorage(SettingsKey.haptics) var hapticsOn = true
    @AppStorage(SettingsKey.theme) var themeRaw = AppTheme.arcade.rawValue
    @AppStorage(SettingsKey.cursor) var cursorOn = true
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
        let today = DayKey.key(Date())
        let last = engine.data.lastBackup.map { "Son yedek: " + OSFmt.short(DayKey.key(ms: $0), today: today) }
        ScrollView {
            VStack(spacing: 10) {
                OSGroupBox(title: "Ses ve titreşim") {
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
                }
                .padding(.top, 8)
                if AppTheme.choiceEnabled {
                    OSGroupBox(title: "Tema") {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 32) {
                                OSRadio(label: "Chronie OS", on: AppTheme.effective(themeRaw) == .os) {
                                    themeRaw = AppTheme.os.rawValue
                                    Feedback.shared.tap()
                                }
                                OSRadio(label: "Arcade", on: AppTheme.effective(themeRaw) == .arcade) {
                                    themeRaw = AppTheme.arcade.rawValue
                                    Feedback.shared.tap()
                                }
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
