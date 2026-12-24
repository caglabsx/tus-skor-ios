import ActivityKit
import Foundation

/// Kilit ekranı ve Dynamic Island'daki canlı etkinliğin verisi.
struct ChronieAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Kronometre çalışıyor mu (değilse molada)
        var running: Bool
        /// Çalışırken sayacın sıfır noktası: şimdi - toplam çalışma süresi
        var timerStart: Date
        /// Son güncellemedeki toplam çalışma süresi (saniye)
        var elapsed: Int
        /// Görünüm: "os" CHRONIE OS, "uzay" UZAY, değilse ARCADE. Eski sürümlerin verisinde yok (ARCADE sayılır).
        var theme: String? = nil
        /// UZAY: en iyi günün süresi (saniye), Dynamic Island'daki REKOR
        var record: Int? = nil
        /// UZAY: sıradaki durak ("TİTAN'A"); Andromeda'ya varınca yok. ARCADE (1.4): rakip satırındaki ad ("HEDEF")
        var target: String? = nil
        /// UZAY: güncellendiği anda sıradaki durağa kalan süre (saniye). Çalışırken kilit ekranı bununla geri sayar.
        var remaining: Int? = nil
    }

    var player: String
}

/// Ayarlar > KİLİT EKRANINDA GÖSTER (başta açık). Kapalıyken kronometre kilit ekranında ve
/// Dynamic Island'da görünmez; süre yine sayar.
enum LiveActivitySetting {
    static let key = "ayar.kilitEkrani"

    static var enabled: Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? true
    }
}

/// Kilit ekranının hangi temada çizileceği. Uygulama, geçerli temayı her açılışta ve tema
/// değişince buraya yazar; kilit ekranı düğmesi uygulamayı arkada açtığında da buradan okunur.
enum LiveTheme {
    static let key = "ayar.tema.kilit"

    static var current: String {
        UserDefaults.standard.string(forKey: key) ?? "arcade"
    }

    static func set(_ raw: String) {
        UserDefaults.standard.set(raw, forKey: key)
    }
}
