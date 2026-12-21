import SwiftUI

// MARK: Güncellemeden sonraki bilgi penceresi

/// Yeni bir sürüm ilk açıldığında bir kez gösterilen yenilikler
@MainActor
enum UpdateNotes {
    private static let seenKey = "surum.goruldu"
    private static var pending: (title: String, text: String)?

    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// Uygulama açılırken. `shopStarted`: puanlar bu açılışta başladı (1.2'ye geçiş ya da yeni kurulum).
    static func prepare(engine: StopwatchEngine, shopStarted: Bool) {
        let defaults = UserDefaults.standard
        defaults.set(currentVersion, forKey: seenKey)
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
