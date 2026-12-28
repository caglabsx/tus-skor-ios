import Foundation

/// UYGULAMANIN ÇIKIŞI (1.4): Chronie App Store'a 12 Aralık 2026'da çıktı. Bu günden önceki kayıtlar silinir
/// (TestFlight'taki denemeler ve sonradan eski günlere elle girilenler) ve bu günden önceye kayıt girilemez.
/// Silme uygulama her açıldığında ve yedekten yüklerken yapılır; silinenler hiçbir yerde tutulmaz.
enum ReleaseCut {
    /// Kayıtların başladığı gün
    static let day = "2026-12-12"

    /// Çıkış gününün başladığı an (04:00, milisaniye)
    static var startMs: Double {
        DayKey.nextDayStartMs(DayKey.add(day, -1))
    }

    /// Grup arşivinde kalan ilk hafta: çıkış haftasının içinde önceki günler de olduğu için sonraki pazartesi
    static var firstWeek: String {
        DayKey.add(DayKey.weekStart(day), 7)
    }

    /// Bu güne kayıt girilebilir mi
    static func allows(_ key: String) -> Bool {
        key >= day
    }

    static let notice = "Chronie 12 Aralık 2026'da yayınlandı. Bu tarihten önceki günlere kayıt eklenemez."

    /// Çıkıştan önceki her şeyi siler; bir şey silindiyse true.
    static func cut(_ d: inout StudyData) -> Bool {
        let before = d
        let start = startMs
        let week = firstWeek
        d.sessions.removeAll { $0.day < day }
        d.days = d.days.filter { $0.key >= day }
        d.run = ShopMath.clampedRun(d.run, start: start)
        if let done = d.done {
            d.done = done.filter { $0.at >= start }
        }
        if let courses = d.courses {
            d.courses = courses.map { c in
                var c = c
                c.r = c.r.filter { $0 >= start }
                return c
            }
        }
        if let badges = d.groupBadges {
            d.groupBadges = badges.filter { $0.value >= day }
        }
        // "grup|pazartesi" ve "grup|gün": anahtarın sonu tarih
        if let wins = d.groupWins {
            d.groupWins = wins.filter { last($0) >= week }
        }
        if let weeks = d.groupWeeks {
            d.groupWeeks = weeks.filter { $0.w >= week }
        }
        if let days = d.groupDays {
            d.groupDays = days.filter { last($0.key) >= day }
        }
        return d != before
    }

    private static func last(_ key: String) -> String {
        key.split(separator: "|").last.map(String.init) ?? ""
    }
}
