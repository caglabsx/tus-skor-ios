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
    }

    var player: String
}
