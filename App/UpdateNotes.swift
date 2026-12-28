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

    /// 1.4: SABAH HATIRLATMASI yeni kurulumlarda kapalı başlar. Daha önce kurulmuş ve bu ayara hiç dokunulmamışsa
    /// eskisi gibi açık kalsın diye "açık" olarak yazılır. Uygulama açılırken her şeyden önce çağrılır.
    static func keepReminderForExisting(engine: StopwatchEngine) {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: SettingsKey.reminder) == nil else { return }
        let d = engine.data
        let installedBefore = defaults.string(forKey: seenKey) != nil || defaults.bool(forKey: "tanitim.goruldu")
            || !d.sessions.isEmpty || d.run != nil || !(d.groups ?? []).isEmpty
        if installedBefore {
            defaults.set(true, forKey: SettingsKey.reminder)
        }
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
        // 1.4'e geçenlere bir kez
        if hadData, previous != currentVersion, (previous ?? "0").compare("1.4", options: .numeric) == .orderedAscending,
           currentVersion.compare("1.4", options: .numeric) != .orderedAscending {
            pending = ("1.4'TE NELER YENİ", whatsNew14)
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

    // 1.4'te yapılanlar da 1.3 olarak çıktı (1.3 hiç yayınlanmadı); hepsi bu pencerede
    // 1.4'ün yenilikleri (App Store'daki "Bu sürümdeki yenilikler" yazısıyla aynı: fastlane/metadata/tr/release_notes.txt)
    static let whatsNew14 = """
- Apple Watch: Saatten tek dokunuşla kronometreyi başlat ve molaya al. Süren saatte görünür.
- Widget'lar: Ana ekrana ve kilit ekranına Chronie widget'ı ekle, süren canlı saysın. Her temada kendi görünüşü.
- Düello (Arcade): Grubundan birini bir gün için düelloya çağır. O gün en çok çalışan kazanır. Yeni düellocu rozetleri.
- Profil (Arcade): Gruptaki birinin adına dokun: rekoru, haftası, vitrini ve şampiyonlukları.
- 16 yeni kazanılan unvan.
- Kilit ekranındaki süre ile uygulamadaki sürenin farklı görünmesi düzeltildi.
- Takvim ve grup sayfası sadeleşti.
- Chronie'nin yayına çıktığı 12 Aralık 2026'dan önceki deneme kayıtları silindi.
"""

    static let whatsNew13 = """
        • Günlük hedef ve hedef serileri; istersen akşam 21:00 hatırlatması.
        • SIRADAKİ: geçeceğin bir sonraki hedef kronometrede ve kilit ekranında.
        • Grup ortak hedefi: her hafta bir BOSS, ayın son haftası BIG BOSS.
        • BİTİRDİKLERİM'de dersler ve turlar. ANALİZ kartlarını DÜZENLE ile seç.
        • Yeni unvanlar. Sol kenardan kaydırarak geri dönebilirsin.
        • Haftalık grup sonuçları, sınav geri sayımı ve mola sayacı.
        • Aylık özet, yıllık harita; rozet kademeleri ve 14 yeni rozet.
        • Yeni puan kuralı; temalı simgeler, profil simgeleri ve çerçeveler.
        """

    static func takePending() -> (title: String, text: String)? {
        let p = pending
        pending = nil
        return p
    }
}
