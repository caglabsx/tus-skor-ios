import SwiftUI
import UIKit

// MARK: Yeni sürüm uyarısı

/// App Store'daki yeni sürüm
struct AppUpdateInfo: Equatable {
    let version: String
    /// "Bu sürümdeki yenilikler" metninin ilk satırları
    let notes: String
    /// Chronie'nin App Store sayfası
    let url: URL

    /// TestFlight'ta pencereyi görmek için örnek (gerçek uyarı TestFlight'ta çıkmaz)
    static var sample: AppUpdateInfo {
        let parts = AppUpdateCheck.currentVersion.split(separator: ".").map { Int($0) ?? 0 }
        let next = "\(parts.first ?? 1).\((parts.count > 1 ? parts[1] : 0) + 1)"
        return AppUpdateInfo(version: next,
                             notes: "Örnek: App Store'a yazdığın \"Bu sürümdeki yenilikler\" metninin ilk satırları burada görünür.",
                             url: URL(string: "https://apps.apple.com/tr/app/id6845659304")!)
    }
}

/// Açılışta, günde en fazla bir kez App Store'a en yeni sürümü sorar (Apple'ın kendi bilgisi; kişisel bilgi gitmez).
/// Yeni sürüm varsa bir kez pencere çıkar; SONRA ya da GÜNCELLE'den sonra aynı sürüm için 3 gün sorulmaz.
@MainActor
final class AppUpdateCheck {
    static let shared = AppUpdateCheck()

    private enum Key {
        static let lastCheck = "guncelleme.sonDenetim"
        static let snoozedVersion = "guncelleme.ertelenenSurum"
        static let snoozedUntil = "guncelleme.ertelemeBitisi"
    }

    private var pending: AppUpdateInfo?
    private var running = false

    nonisolated static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    func run() async {
        // TestFlight sürümü App Store'dakinden yeni olur; orada sorulmaz.
        guard !BuildKind.isTestFlight, !running else { return }
        let defaults = UserDefaults.standard
        let now = Date().timeIntervalSince1970
        guard now - defaults.double(forKey: Key.lastCheck) >= 20 * 3600 else { return }
        running = true
        defer { running = false }
        guard let info = await Self.fetch() else { return }
        defaults.set(now, forKey: Key.lastCheck)
        guard Self.isNewer(info.version, than: Self.currentVersion) else { return }
        if defaults.string(forKey: Key.snoozedVersion) == info.version && now < defaults.double(forKey: Key.snoozedUntil) {
            return
        }
        pending = info
    }

    /// Gösterilecek uyarıyı bir kez verir
    func takePending() -> AppUpdateInfo? {
        let p = pending
        pending = nil
        return p
    }

    /// Aynı sürüm için 3 gün sorma
    func snooze(_ info: AppUpdateInfo) {
        let defaults = UserDefaults.standard
        defaults.set(info.version, forKey: Key.snoozedVersion)
        defaults.set(Date().timeIntervalSince1970 + 3 * 86_400, forKey: Key.snoozedUntil)
    }

    private struct Lookup: Decodable {
        struct Result: Decodable {
            let version: String
            let releaseNotes: String?
            let trackViewUrl: String?
            let trackId: Int?
        }

        let results: [Result]
    }

    private static func fetch() async -> AppUpdateInfo? {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let url = URL(string: "https://itunes.apple.com/lookup?bundleId=\(bundleID)&country=tr") else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let lookup = try JSONDecoder().decode(Lookup.self, from: data)
            guard let r = lookup.results.first else { return nil }
            var link = r.trackViewUrl.flatMap { URL(string: $0) }
            if link == nil, let id = r.trackId {
                link = URL(string: "https://apps.apple.com/tr/app/id\(id)")
            }
            guard let link else { return nil }
            return AppUpdateInfo(version: r.version, notes: shortNotes(r.releaseNotes ?? ""), url: link)
        } catch {
            return nil
        }
    }

    /// İlk üç dolu satır, en fazla 180 harf
    static func shortNotes(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        var s = lines.prefix(3).joined(separator: "\n")
        if lines.count > 3 || s.count > 180 {
            s = String(s.prefix(178)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
        }
        return s
    }

    /// "1.10" > "1.9"
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0
            let q = i < y.count ? y[i] : 0
            if p != q {
                return p > q
            }
        }
        return false
    }
}

// MARK: Güncellemeden sonraki bilgi penceresi

/// Yeni bir sürüm ilk açıldığında bir kez gösterilen yenilikler
@MainActor
enum UpdateNotes {
    private static let seenKey = "surum.goruldu"
    private static var pending: (title: String, text: String)?

    /// Uygulama açılırken. `shopStarted`: puanlar bu açılışta başladı (1.2'ye geçiş ya da yeni kurulum).
    static func prepare(engine: StopwatchEngine, shopStarted: Bool) {
        let defaults = UserDefaults.standard
        defaults.set(AppUpdateCheck.currentVersion, forKey: seenKey)
        guard shopStarted else { return }
        let data = engine.data
        let existing = !data.sessions.isEmpty || data.run != nil || !(data.groups ?? []).isEmpty
            || defaults.object(forKey: SettingsKey.theme) != nil
        // 1.1'de CHRONIE OS kullananlar: tema artık dükkânda, ARCADE'e dönülür
        let wasOS = defaults.string(forKey: SettingsKey.theme) == AppTheme.os.rawValue
        if wasOS {
            defaults.set(AppTheme.arcade.rawValue, forKey: SettingsKey.theme)
        }
        guard existing else { return }
        if wasOS {
            pending = ("YENİ: PUAN VE DÜKKAN",
                       "Chronie OS artık dükkânda: 300 puanla yeniden açabilirsin. O zamana kadar Arcade'desin.\n\n"
                       + "Çalıştıkça puan kazanırsın: 1 saat = 10 puan. Puanlar bugünden itibaren sayılır. "
                       + "Dükkân, REKOR sekmesinde.")
        } else {
            pending = ("YENİ: PUAN VE DÜKKAN",
                       "Artık çalıştıkça puan kazanıyorsun: 1 saat = 10 puan. Puanlar bugünden itibaren sayılır.\n\n"
                       + "Puanlarınla REKOR sekmesindeki ÖDÜL DÜKKANI'ndan yeni temalar alabilirsin. Chronie OS 300 puan.")
        }
    }

    static func takePending() -> (title: String, text: String)? {
        let p = pending
        pending = nil
        return p
    }
}

// MARK: Pencereler

/// YENİ SÜRÜM VAR (ARCADE)
struct AppUpdateDialog: View {
    let info: AppUpdateInfo
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: "YENİ SÜRÜM VAR", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: "CHRONIE \(info.version)")
                    .font(.pixel(10))
                    .foregroundColor(.white)
                Text("APP STORE'DA")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            .accessibilityElement(children: .combine)
            if !info.notes.isEmpty {
                HelpText(text: info.notes)
            }
            HStack(spacing: 12) {
                Button("SONRA") {
                    AppUpdateCheck.shared.snooze(info)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("GÜNCELLE") {
                    AppUpdateCheck.shared.snooze(info)
                    openURL(info.url)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}

/// YENİ SÜRÜM VAR (CHRONIE OS)
struct OSAppUpdateDialog: View {
    let info: AppUpdateInfo
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    private var lines: [(String, Color)] {
        var l: [(String, Color)] = [("Chronie \(info.version) App Store'da.", OSPal.ink)]
        if !info.notes.isEmpty {
            l.append((info.notes, OSPal.label))
        }
        return l
    }

    var body: some View {
        OSDialogWindow(title: "YENİ SÜRÜM VAR", onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                OSDialogMessage(icon: .osInfo, lines: lines)
                OSDialogButtons(items: [
                    .init(title: "Sonra", action: {
                        AppUpdateCheck.shared.snooze(info)
                        onClose()
                    }),
                    .init(title: "Güncelle", isDefault: true, action: {
                        AppUpdateCheck.shared.snooze(info)
                        openURL(info.url)
                        onClose()
                    }),
                ])
            }
        }
    }
}
