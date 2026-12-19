import SwiftUI
import UniformTypeIdentifiers

/// Yedek dosyası: {"app": "chronie", "v": 1, "exported": "...", "data": {...}}
struct BackupFile: Codable {
    var app: String
    var v: Int
    var exported: String
    var data: StudyData
}

enum Backup {
    static func encode(_ data: StudyData) throws -> Data {
        let file = BackupFile(app: "chronie", v: 1, exported: ISO8601DateFormatter().string(from: Date()), data: data)
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        return try enc.encode(file)
    }

    /// Chronie yedeği, web sürümünün (TUS Skor) yedeği ya da doğrudan kayıt dosyası
    static func decode(_ raw: Data) throws -> StudyData {
        let dec = JSONDecoder()
        if let file = try? dec.decode(BackupFile.self, from: raw) {
            return file.data
        }
        guard let obj = try JSONSerialization.jsonObject(with: raw) as? [String: Any], obj["sessions"] != nil else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return try dec.decode(StudyData.self, from: raw)
    }

    static func read(_ url: URL) throws -> StudyData {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try decode(Data(contentsOf: url))
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    let data: StudyData

    init(data: StudyData) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let raw = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = try Backup.decode(raw)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try Backup.encode(data))
    }
}

/// AYARLAR: ses ve titreşim, bildirimler, kilit ekranı, tema, SAVE POINT yedeği, hakkında ve SIFIRLA
struct SettingsScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void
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
        let last = engine.data.lastBackup.map { "SON YEDEK · " + DayFormat.short(DayKey.key(ms: $0), today: today) }
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "SAAT", action: onBack)
                    Spacer()
                }
                ShadowText(text: "AYARLAR", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                SoundSettingsBox()
                ReminderSettingsBox(onDialog: onDialog)
                LockScreenSettingsBox()
                if AppTheme.choiceEnabled {
                    ThemeSettingsBox(onLocked: { onDialog(.themeLocked($0)) })
                }
                VStack(spacing: 10) {
                    HStack {
                        HStack(spacing: 8) {
                            PixelArt(sprite: .disk, unit: 2, tint: Pal.yellow)
                            Text("SAVE POINT")
                                .foregroundColor(Pal.red)
                        }
                        Spacer()
                        Text(verbatim: last ?? "HENÜZ YEDEK YOK")
                            .foregroundColor(Pal.grey)
                    }
                    .font(.pixel(8))
                    .padding(.top, 4)
                    Text(verbatim: "Kayıtlarını dosya olarak saklar. iCloud Drive'a kaydedersen telefonun değişse de kaybolmaz.")
                        .font(.custom("VT323-Regular", fixedSize: 20))
                        .foregroundColor(Color(rgb: 0xb8b8d0))
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 12) {
                        Button("YEDEK AL") {
                            document = BackupDocument(data: engine.data)
                            exporting = true
                        }
                        .buttonStyle(PillButtonStyle(kind: .primary))
                        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                                      defaultFilename: "Chronie-Yedek-\(today)") { result in
                            if case .success = result {
                                engine.markBackup()
                            }
                        }
                        Button("YEDEKTEN YÜKLE") {
                            importing = true
                        }
                        .buttonStyle(PillButtonStyle(kind: .secondary))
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
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 14, trailing: 12))
                VStack(spacing: 0) {
                    Text("HAKKINDA")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                        .padding(.bottom, 6)
                    HStack {
                        Text("SÜRÜM")
                            .foregroundColor(.white)
                        Spacer()
                        Text(verbatim: version)
                            .foregroundColor(Pal.grey)
                    }
                    .font(.pixel(9))
                    .frame(height: 40)
                    .accessibilityElement(children: .combine)
                    Rectangle()
                        .fill(Pal.rowLine)
                        .frame(height: 2)
                    linkRow("GİZLİLİK POLİTİKASI", spoken: "Gizlilik politikası", url: AppLinks.privacy)
                    Rectangle()
                        .fill(Pal.rowLine)
                        .frame(height: 2)
                    linkRow("BİZE YAZ", spoken: "Bize yaz", url: AppLinks.mail)
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 2, trailing: 12))
                VStack(spacing: 10) {
                    Text("SIFIRLA")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    Text(verbatim: "Bütün çalışma kayıtlarını, notları, BİTİRDİKLERİM listesini ve rozetleri siler. Grup üyeliklerin, ses ayarların ve dükkândan aldıkların kalır.")
                        .font(.custom("VT323-Regular", fixedSize: 20))
                        .foregroundColor(Color(rgb: 0xb8b8d0))
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("TÜM KAYITLARI SİL") {
                        onDialog(.resetAll)
                    }
                    .buttonStyle(PillButtonStyle(kind: .danger))
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 14, trailing: 12))
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    /// HAKKINDA'daki bağlantı satırı: sayfa Safari'de, e-posta Mail'de açılır
    private func linkRow(_ label: String, spoken: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(label)
                    .font(.pixel(9))
                    .foregroundColor(.white)
                Spacer()
                PixelArt(sprite: .chevron, unit: 2, tint: Pal.grey)
            }
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken)
    }
}

/// Uygulamanın dışarıya açılan adresleri
enum AppLinks {
    static let privacy = URL(string: "https://\(GroupConfig.host)/gizlilik")!
    static let support = URL(string: "https://\(GroupConfig.host)/destek")!
    static let mail = URL(string: "mailto:chronielabs@gmail.com?subject=Chronie")!
}

/// SES VE TİTREŞİM: iki anahtar
struct SoundSettingsBox: View {
    @AppStorage(SettingsKey.sound) private var soundOn = true
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @AppStorage(SettingsKey.ambient) private var ambientOn = false

    init() {}

    var body: some View {
        VStack(spacing: 0) {
            Text("SES VE TİTREŞİM")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .padding(.bottom, 6)
            row("SES", spoken: "Ses", on: soundOn) {
                soundOn.toggle()
                if soundOn {
                    Feedback.shared.play(.baslat)   // açınca örnek ses
                }
            }
            Rectangle()
                .fill(Pal.rowLine)
                .frame(height: 2)
            row("TİTREŞİM", spoken: "Titreşim", on: hapticsOn) {
                hapticsOn.toggle()
                if hapticsOn {
                    Feedback.shared.tap()   // açınca örnek titreşim
                }
            }
            Rectangle()
                .fill(Pal.rowLine)
                .frame(height: 2)
            // Kronometre çalışırken dükkânda seçilen ortam sesi (YAĞMUR ücretsiz)
            row("ORTAM SESİ", spoken: "Ortam sesi", on: ambientOn) {
                ambientOn.toggle()
                AmbientPlayer.shared.update()
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
    }

    private func row(_ label: String, spoken: String, on: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            Text(label)
                .font(.pixel(9))
                .foregroundColor(.white)
                .accessibilityHidden(true)
            Spacer()
            PixelSwitch(on: on, action: action)
                .accessibilityLabel(spoken)
        }
        .frame(height: 44)
    }
}

/// Ayarlar kutusunun başlığı ve anahtarlı satırı (BİLDİRİMLER, KİLİT EKRANI)
struct ArcadeSwitchRow: View {
    let title: String
    let label: String
    let spoken: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: title)
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .padding(.bottom, 6)
            HStack {
                Text(verbatim: label)
                    .font(.pixel(9))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                PixelSwitch(on: on, action: action)
                    .accessibilityLabel(spoken)
            }
            .frame(height: 44)
        }
    }
}

/// Ayarlar'daki açıklama yazısı
struct ArcadeNote: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.custom("VT323-Regular", fixedSize: 20))
            .foregroundColor(Color(rgb: 0xb8b8d0))
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// BİLDİRİMLER: SABAH HATIRLATMASI (TestFlight'ta deneme bildirimi)
struct ReminderSettingsBox: View {
    @ObservedObject var reminder = MorningReminder.shared
    let onDialog: (AppDialog) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ArcadeSwitchRow(title: "BİLDİRİMLER", label: "SABAH HATIRLATMASI", spoken: "Sabah hatırlatması",
                            on: reminder.isOn) {
                Task { @MainActor in
                    if await reminder.toggle() {
                        onDialog(.reminderBlocked)
                    }
                }
            }
            ArcadeNote(text: "Bir gün her zamankinin yarısından az çalışırsan ertesi sabah 09:00'da bir hatırlatma gelir.")
                .padding(.bottom, BuildKind.isTestFlight ? 0 : 8)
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
                    Text("TEST BİLDİRİMİ GÖNDER")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                        .underline()
                        .frame(height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Test bildirimi gönder. Yalnızca TestFlight'ta.")
            }
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 6, trailing: 12))
    }
}

/// KİLİT EKRANI: kronometre kilit ekranında ve Dynamic Island'da görünsün mü
struct LockScreenSettingsBox: View {
    @AppStorage(SettingsKey.lockScreen) private var lockOn = true

    init() {}

    var body: some View {
        VStack(spacing: 0) {
            ArcadeSwitchRow(title: "KİLİT EKRANI", label: "KİLİT EKRANINDA GÖSTER", spoken: "Kilit ekranında göster",
                            on: lockOn) {
                lockOn.toggle()
                StopwatchEngine.shared.liveActivitySettingChanged()
            }
            ArcadeNote(text: "Kapatırsan kronometre kilit ekranında ve Dynamic Island'da görünmez.")
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 6, trailing: 12))
    }
}
