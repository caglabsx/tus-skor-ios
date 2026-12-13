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
        /// Görünüm: "os" ise CHRONIE OS, değilse ARCADE. Eski sürümlerin verisinde yok (ARCADE sayılır).
        var theme: String? = nil
    }

    var player: String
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
