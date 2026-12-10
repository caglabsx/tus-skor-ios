import Foundation

// Veri biçimi web sürümüyle (tus-skor) aynı tutuluyor; 4. adımda SAVE POINT yedeği doğrudan içe aktarılacak.

struct StudySession: Codable, Identifiable, Equatable {
    var id: String
    /// Günün anahtarı, "yyyy-MM-dd". Gün sabah 04:00'te biter.
    var day: String
    /// Başlangıç ve bitiş (Unix, milisaniye). Elle eklenen kayıtlarda boş.
    var s: Double?
    var e: Double?
    /// Süre (saniye)
    var dur: Int
    /// "sw" kronometre, "man" elle eklenen
    var k: String
    /// Kaydın oluşturulduğu an (milisaniye)
    var at: Double
}

struct DayInfo: Codable, Equatable {
    var note: String?
    var izin: Bool?
}

/// Süren kronometre: [başlangıç, bitiş] parçaları (milisaniye). Son parçanın bitişi boşsa kronometre çalışıyor.
struct RunState: Codable, Equatable {
    var segs: [[Double?]]
    var chk: Double?

    var isRunning: Bool {
        guard let last = segs.last else { return false }
        return last.count < 2 || last[1] == nil
    }

    var lastEnd: Double? {
        guard let last = segs.last, last.count > 1 else { return nil }
        return last[1]
    }

    func activeMs(now: Double) -> Double {
        var total: Double = 0
        for sg in segs {
            guard let a = sg.first ?? nil else { continue }
            let b = (sg.count > 1 ? sg[1] : nil) ?? now
            total += max(0, b - a)
        }
        return total
    }
}

struct StudyData: Codable, Equatable {
    var v: Int = 1
    var sessions: [StudySession] = []
    var days: [String: DayInfo] = [:]
    var run: RunState? = nil
}

extension Date {
    var ms: Double { timeIntervalSince1970 * 1000 }
}

/// Gün anahtarları: gün sabah 04:00'te başlar (gece yarısından sonraki çalışma önceki güne yazılır).
enum DayKey {
    static let dayStartHour = 4

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    static func key(_ date: Date) -> String {
        let cal = calendar
        var d = date
        if cal.component(.hour, from: date) < dayStartHour {
            d = cal.date(byAdding: .day, value: -1, to: date) ?? date
        }
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    static func key(ms: Double) -> String {
        key(Date(timeIntervalSince1970: ms / 1000))
    }

    static func parts(_ key: String) -> (y: Int, m: Int, d: Int) {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return (2000, 1, 1) }
        return (p[0], p[1], p[2])
    }

    static func make(_ y: Int, _ m: Int, _ d: Int) -> String {
        String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func noon(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var c = DateComponents()
        c.year = y
        c.month = m
        c.day = d
        c.hour = 12
        return calendar.date(from: c) ?? Date()
    }

    static func daysInMonth(y: Int, m: Int) -> Int {
        calendar.range(of: .day, in: .month, for: noon(y, m, 1))?.count ?? 30
    }

    /// Haftanın günü: 0 = pazartesi ... 6 = pazar
    static func weekdayIndex(_ key: String) -> Int {
        let p = parts(key)
        let wd = calendar.component(.weekday, from: noon(p.y, p.m, p.d))   // 1 = pazar
        return (wd + 5) % 7
    }

    /// Verilen günün bir sonraki gününün 04:00'ı (milisaniye)
    static func nextDayStartMs(_ key: String) -> Double {
        let cal = calendar
        let (y, m, d) = parts(key)
        var c = DateComponents()
        c.year = y
        c.month = m
        c.day = d
        c.hour = dayStartHour
        let start = cal.date(from: c) ?? Date()
        let next = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return next.ms
    }
}

/// Süren kronometrenin günlere bölünmüş hâli (web sürümündeki runSplit).
struct DayPart {
    var s: Double
    var e: Double
    var ms: Double
}

enum DayMath {
    static func split(_ run: RunState?, now: Double) -> [String: DayPart] {
        var out: [String: DayPart] = [:]
        guard let run = run else { return out }
        for sg in run.segs {
            guard let start = sg.first ?? nil else { continue }
            let end = (sg.count > 1 ? sg[1] : nil) ?? now
            var a = start
            var guardCount = 0
            while a < end && guardCount < 400 {
                guardCount += 1
                let k = DayKey.key(ms: a)
                let e = min(end, DayKey.nextDayStartMs(k))
                if e <= a { break }
                var p = out[k] ?? DayPart(s: a, e: e, ms: 0)
                if a < p.s { p.s = a }
                if e > p.e { p.e = e }
                p.ms += e - a
                out[k] = p
                a = e
            }
        }
        return out
    }
}

enum StudyStore {
    static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("chronie-data.json")
    }

    static func load() -> StudyData {
        guard let raw = try? Data(contentsOf: fileURL),
              let data = try? JSONDecoder().decode(StudyData.self, from: raw) else {
            return StudyData()
        }
        return data
    }

    static func save(_ data: StudyData) {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let raw = try JSONEncoder().encode(data)
            try raw.write(to: fileURL, options: [.atomic])
        } catch {
            print("Chronie: kayıt yazılamadı: \(error)")
        }
    }
}

enum TimeText {
    /// 02:12:40
    static func hms(_ sec: Int) -> String {
        let s = max(0, sec)
        return String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    /// 05:12
    static func hm(_ sec: Int) -> String {
        let s = max(0, sec)
        return String(format: "%02d:%02d", s / 3600, (s % 3600) / 60)
    }

    /// 2:12:40 (kilit ekranı)
    static func hmsShort(_ sec: Int) -> String {
        let s = max(0, sec)
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    /// 2:12 (Dynamic Island)
    static func hmShort(_ sec: Int) -> String {
        let s = max(0, sec)
        return String(format: "%d:%02d", s / 3600, (s % 3600) / 60)
    }
}
