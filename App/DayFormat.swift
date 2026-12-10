import SwiftUI

/// Takvimde gösterilen ay
struct MonthRef: Equatable {
    var y: Int
    var m: Int

    var index: Int { y * 12 + (m - 1) }

    static func of(_ key: String) -> MonthRef {
        let p = DayKey.parts(key)
        return MonthRef(y: p.y, m: p.m)
    }

    func adding(_ n: Int) -> MonthRef {
        let i = index + n
        return MonthRef(y: i / 12, m: i % 12 + 1)
    }

    var keys: [String] {
        (1...DayKey.daysInMonth(y: y, m: m)).map { DayKey.make(y, m, $0) }
    }

    /// ARALIK 2026
    var title: String { "\(DayFormat.months[m - 1]) \(y)" }
}

/// Türkçe ay ve gün adları, saat biçimleri
enum DayFormat {
    static let months = ["OCAK", "ŞUBAT", "MART", "NİSAN", "MAYIS", "HAZİRAN",
                         "TEMMUZ", "AĞUSTOS", "EYLÜL", "EKİM", "KASIM", "ARALIK"]
    static let weekdays = ["PZT", "SAL", "ÇAR", "PER", "CUM", "CMT", "PAZ"]

    /// 10 ARALIK · PER
    static func long(_ key: String) -> String {
        let p = DayKey.parts(key)
        return "\(p.d) \(months[p.m - 1]) · \(weekdays[DayKey.weekdayIndex(key)])"
    }

    /// 09:06
    static func clock(_ ms: Double?) -> String {
        guard let ms = ms else { return "--:--" }
        let c = DayKey.calendar.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms / 1000))
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// Kronometre kaydı için "09:06-10:39", elle eklenen için "ELLE EKLENEN"
    static func sessionLabel(_ s: StudySession) -> String {
        s.k == "man" ? "ELLE EKLENEN" : "\(clock(s.s))-\(clock(s.e))"
    }
}

enum DayStats {
    /// Günün ay içindeki sırası (1 = ayın en iyi günü); kayıt yoksa 0.
    static func monthRank(_ key: String, totals: [String: Int]) -> Int {
        let t = totals[key] ?? 0
        guard t > 0 else { return 0 }
        let prefix = String(key.prefix(7))
        var r = 1
        for (k, v) in totals where k != key && k.hasPrefix(prefix) && v > t {
            r += 1
        }
        return r
    }

    static func rankText(_ r: Int) -> String {
        if r == 0 { return "HENÜZ SKOR YOK" }
        if r == 1 { return "AYIN EN İYİ GÜNÜ" }
        return "AYIN \(r). EN İYİ GÜNÜ"
    }
}

/// Takvim hücresinin süreye göre rengi
struct DayCategory {
    let bg: Color
    let fg: Color
    let zero: Bool
    let ring: Bool

    static func of(_ seconds: Int) -> DayCategory {
        let m = seconds / 60
        if seconds < 60 {
            return DayCategory(bg: Color(rgb: 0x14142a), fg: Pal.grey, zero: true, ring: false)
        }
        if m < 180 {
            return DayCategory(bg: Color(rgb: 0x2d5bff), fg: .white, zero: false, ring: false)
        }
        if m < 300 {
            return DayCategory(bg: Color(rgb: 0x00a6c7), fg: Color(rgb: 0x001a24), zero: false, ring: false)
        }
        if m < 420 {
            return DayCategory(bg: Color(rgb: 0x1fd65a), fg: Color(rgb: 0x002a10), zero: false, ring: false)
        }
        if m < 600 {
            return DayCategory(bg: Pal.yellow, fg: Color(rgb: 0x2a1f00), zero: false, ring: false)
        }
        return DayCategory(bg: .white, fg: Color(rgb: 0xd10000), zero: false, ring: true)
    }
}

/// Renk kutusu: 0 saat düz çerçeveli, diğerleri kabarık; 10+ saat kırmızı halkalı.
struct CategoryFill: View {
    let cat: DayCategory
    let bevelWidth: CGFloat

    var body: some View {
        if cat.zero {
            Rectangle()
                .fill(cat.bg)
                .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 2))
        } else {
            Rectangle()
                .fill(cat.bg)
                .bevel(bevelWidth)
                .overlay {
                    if cat.ring {
                        Rectangle().strokeBorder(Pal.red, lineWidth: 2).padding(-2)
                    }
                }
        }
    }
}
