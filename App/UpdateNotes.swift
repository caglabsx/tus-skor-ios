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
        let previous = defaults.string(forKey: seenKey)
        defaults.set(currentVersion, forKey: seenKey)
        let data0 = engine.data
        let hadData = !data0.sessions.isEmpty || data0.run != nil || !(data0.groups ?? []).isEmpty
        // 1.3'e geçenlere bir kez: yenilikler
        if hadData, previous != currentVersion, (previous ?? "0").compare("1.3", options: .numeric) == .orderedAscending,
           currentVersion.compare("1.3", options: .numeric) != .orderedAscending {
            pending = ("1.3'TE NELER YENİ", whatsNew13)
            return
        }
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

    static let whatsNew13 = """
        • Haftalık sonuçlar: her pazartesi grubunun geçen haftası; GRUP'ta GEÇMİŞ HAFTALAR.
        • Sınav tarihini Ayarlar'dan seç; ana ekranda sınava kalan gün yazar.
        • Mola sayacı: molada süre işler, günün sayfasında molaların görünür.
        • Yeni puan kuralı: çok çalıştığın günler daha çok puan; 10 saate ulaşırsan +100.
        • Rozetler bronz, gümüş, altın ve elmas; her rozet puan kazandırır. 14 yeni rozet.
        • Aylık özet ve yıllık harita ANALİZ'de.
        • Uygulama simgeleri temalarıyla gelir (Ayarlar). Yeni profil simgeleri ve çerçeveler.
        """

    static func takePending() -> (title: String, text: String)? {
        let p = pending
        pending = nil
        return p
    }
}
