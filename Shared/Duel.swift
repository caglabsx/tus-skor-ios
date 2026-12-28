import Foundation

// DÜELLO (1.4): grupta bir gün için 2-6 kişilik yarış. Açan kişinin telefonunda durur ve grubun şifreli
// oyuncu kaydıyla (PlayerPayload) diğerlerine gider; davetlilerin cevapları da kendi kayıtlarıyla gelir.
// O gün (04:00'ten ertesi 04:00'e) yalnızca kronometreyle çalışılan süre sayılır; en çok çalışan kazanır.

struct Duel: Codable, Equatable, Identifiable {
    var id: String
    /// Grubun kimliği (yalnızca telefonda; grup kaydına yazılmaz)
    var g: String? = nil
    /// Düello günü ("yyyy-MM-dd")
    var day: String
    /// Davet edilenler: ENGELLE kimlikleri
    var who: [String]
    /// İptal edildi
    var x: Bool? = nil
    /// Açıldığı an (milisaniye)
    var at: Double
}

/// Biten bir düellonun telefonda kalan özeti
struct DuelLog: Codable, Equatable, Identifiable {
    var id: String
    var g: String
    var day: String
    /// Katılanlar, süreye göre sıralı
    var rows: [DuelLogRow]
    /// Sonucun: "w" kazandın, "l" kaybettin, "d" berabere
    var r: String
}

struct DuelLogRow: Codable, Equatable {
    /// Oyuncu adı
    var n: String
    /// O günkü kronometre süresi (saniye)
    var s: Int
    /// Bu telefonun sahibi mi
    var me: Bool?
    /// Profil simgesi ve çerçevesi
    var i: String?
    var f: String?
}

enum DuelRules {
    /// En çok kaç arkadaş çağrılır (seninle birlikte 6 kişi)
    static let maxInvites = 5
    /// Yarından başlayarak kaç gün ileriye
    static let daysAhead = 7
    /// Sonuç için herkesin kaydını en çok bu kadar bekle (gün bittikten sonra)
    static let resultWaitMs: Double = 24 * 3_600_000
    /// Telefonda ve grup kaydında tutulan süre (gün)
    static let keepDays = 35

    /// Günün başladığı ve bittiği an (04:00, milisaniye)
    static func span(_ day: String) -> (start: Double, end: Double) {
        (DayKey.nextDayStartMs(DayKey.add(day, -1)), DayKey.nextDayStartMs(day))
    }
}
