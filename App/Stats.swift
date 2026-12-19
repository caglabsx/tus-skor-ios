import Foundation

/// Hesaplar için verinin o anki özeti: gün toplamları (süren kronometre dahil), ilk gün, izin günleri.
struct StatsSnapshot {
    let data: StudyData
    let now: Date
    let today: String
    let totals: [String: Int]
    let firstDay: String
    let izin: Set<String>

    func total(_ k: String) -> Int { totals[k] ?? 0 }

    func isIzin(_ k: String) -> Bool { izin.contains(k) }

    /// Ortalamaya giren gün: ilk günden dünkü güne kadar, izin günleri hariç
    func counted(_ k: String) -> Bool { k >= firstDay && k < today && !izin.contains(k) }

    func average(_ keys: [String]) -> Double? {
        var sum = 0
        var n = 0
        for k in keys where counted(k) {
            sum += total(k)
            n += 1
        }
        return n > 0 ? Double(sum) / Double(n) : nil
    }

    static func weekKeys(_ ws: String) -> [String] {
        (0..<7).map { DayKey.add(ws, $0) }
    }

    func weekTotal(_ ws: String) -> Int {
        Self.weekKeys(ws).reduce(0) { $0 + total($1) }
    }

    /// Kronometreyle kaydedilen oturumlar (elle eklenenler hariç)
    var stopwatchSessions: [StudySession] {
        data.sessions.filter { $0.k == "sw" }
    }
}

extension StopwatchEngine {
    func snapshot(at date: Date) -> StatsSnapshot {
        var izin = Set<String>()
        for (k, v) in data.days where v.izin == true {
            izin.insert(k)
        }
        return StatsSnapshot(data: data, now: date, today: DayKey.key(date), totals: dayTotals(at: date),
                             firstDay: firstDay(at: date), izin: izin)
    }
}

extension DayFormat {
    static let monthsShort = ["OCA", "ŞUB", "MAR", "NİS", "MAY", "HAZ", "TEM", "AĞU", "EYL", "EKİ", "KAS", "ARA"]
    static let weekdaysLong = ["PAZARTESİ", "SALI", "ÇARŞAMBA", "PERŞEMBE", "CUMA", "CUMARTESİ", "PAZAR"]

    /// 05 ARA (başka bir yılsa 05 ARA 25)
    static func short(_ key: String, today: String) -> String {
        let p = DayKey.parts(key)
        var s = String(format: "%02d ", p.d) + monthsShort[p.m - 1]
        if p.y != DayKey.parts(today).y {
            s += String(format: " %02d", p.y % 100)
        }
        return s
    }

    /// 16-22 KAS, 30 KAS-06 ARA
    static func weekRange(_ ws: String, spaced: Bool = false) -> String {
        let a = DayKey.parts(ws)
        let b = DayKey.parts(DayKey.add(ws, 6))
        let dash = spaced ? " - " : "-"
        if a.m == b.m {
            return String(format: "%02d", a.d) + dash + String(format: "%02d ", b.d) + monthsShort[b.m - 1]
        }
        return String(format: "%02d ", a.d) + monthsShort[a.m - 1] + dash + String(format: "%02d ", b.d) + monthsShort[b.m - 1]
    }

    /// Ortalama, dakikaya yuvarlanmış: 7:04
    static func avg(_ seconds: Double?) -> String {
        guard let s = seconds else { return "-:--" }
        return TimeText.hmShort(Int((s / 60).rounded()) * 60)
    }

    /// Oturum süresi: 52 DK, 1:45
    static func sessionLength(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        return m < 100 ? "\(m) DK" : TimeText.hmShort(m * 60)
    }
}

/// ANALİZ sayfasının hesapları (web sürümündekilerle aynı kurallar)
struct AnalysisModel {
    struct WeekAvg {
        let ws: String
        let avg: Double?
    }

    struct SessionCard {
        let average: Double
        let longest: Int
        let perDay: Int
    }

    /// Hafta içi ya da hafta sonu: son 4 haftada ortalamaya giren günlerin toplamı ve sayısı
    struct WeekPart {
        let total: Int
        let days: Int

        /// Günlük ortalama (saniye); hiç gün yoksa nil
        var avg: Double? {
            days > 0 ? Double(total) / Double(days) : nil
        }
    }

    /// GEÇEN HAFTA (ilk haftadaysa BU HAFTA)
    let weekStart: String
    let weekLabel: String
    let weekTotal: Int
    let weekAvg: Double?
    /// Son 8 tam hafta, eskiden yeniye
    let weeks: [WeekAvg]
    /// Verisi olan ilk ve son hafta arasındaki fark: (hafta sayısı, saniye)
    let trend: (weeks: Int, diff: Double)?
    /// Pazartesiden pazara, son 8 haftanın ortalaması
    let weekdays: [Double?]
    /// Son 4 hafta (dünden geriye 28 gün, izin günleri hariç): pazartesi-cuma ve cumartesi-pazar
    let weekdayPart: WeekPart
    let weekendPart: WeekPart
    /// Günün saatleri (00-23), son 4 haftada çalışılan saniye
    let hours: [Double]
    let session: SessionCard?

    init(_ s: StatsSnapshot) {
        let cw = DayKey.weekStart(s.today)
        var ws = DayKey.add(cw, -7)
        var label = "GEÇEN HAFTA"
        if DayKey.add(ws, 6) < s.firstDay {
            ws = cw
            label = "BU HAFTA"
        }
        weekStart = ws
        weekLabel = label
        weekTotal = s.weekTotal(ws)
        weekAvg = s.average(StatsSnapshot.weekKeys(ws))

        var w: [WeekAvg] = []
        for i in stride(from: 8, through: 1, by: -1) {
            let start = DayKey.add(cw, -7 * i)
            w.append(WeekAvg(ws: start, avg: s.average(StatsSnapshot.weekKeys(start))))
        }
        weeks = w
        let withData = w.enumerated().filter { $0.element.avg != nil }
        if let a = withData.first, let z = withData.last, withData.count >= 2 {
            trend = (weeks: z.offset - a.offset + 1, diff: (z.element.avg ?? 0) - (a.element.avg ?? 0))
        } else {
            trend = nil
        }

        var sum = [Int](repeating: 0, count: 7)
        var cnt = [Int](repeating: 0, count: 7)
        var k = max(DayKey.add(cw, -56), s.firstDay)
        while k < s.today {
            if s.counted(k) {
                let i = DayKey.weekdayIndex(k)
                sum[i] += s.total(k)
                cnt[i] += 1
            }
            k = DayKey.add(k, 1)
        }
        weekdays = (0..<7).map { cnt[$0] > 0 ? Double(sum[$0]) / Double(cnt[$0]) : nil }

        // Hafta içi / hafta sonu: son 4 hafta; bugün henüz bitmediği için sayılmaz
        var partTotal = [0, 0]
        var partDays = [0, 0]
        var d = DayKey.add(s.today, -28)
        while d < s.today {
            if s.counted(d) {
                let p = DayKey.weekdayIndex(d) < 5 ? 0 : 1
                partTotal[p] += s.total(d)
                partDays[p] += 1
            }
            d = DayKey.add(d, 1)
        }
        weekdayPart = WeekPart(total: partTotal[0], days: partDays[0])
        weekendPart = WeekPart(total: partTotal[1], days: partDays[1])

        // Son 4 hafta: kronometre oturumları saat dilimlerine yayılır
        let from = DayKey.add(s.today, -27)
        var h = [Double](repeating: 0, count: 24)
        var lengths: [Int] = []
        var perDay: [String: Int] = [:]
        for ss in s.stopwatchSessions where ss.day >= from {
            if let a = ss.s, let b = ss.e {
                AnalysisModel.spread(&h, from: a, to: b, seconds: Double(ss.dur))
            }
            lengths.append(ss.dur)
            perDay[ss.day, default: 0] += 1
        }
        if let run = s.data.run {
            for seg in run.segs {
                guard let a = seg.first ?? nil else { continue }
                let b = (seg.count > 1 ? seg[1] : nil) ?? s.now.ms
                if DayKey.key(ms: b) >= from {
                    AnalysisModel.spread(&h, from: a, to: b, seconds: (b - a) / 1000)
                }
            }
        }
        hours = h
        if lengths.isEmpty {
            session = nil
        } else {
            let avg = Double(lengths.reduce(0, +)) / Double(lengths.count)
            let days = max(1, perDay.count)
            session = SessionCard(average: avg, longest: lengths.max() ?? 0,
                                  perDay: Int((Double(lengths.count) / Double(days)).rounded()))
        }
    }

    /// Bir oturumun süresini, başlangıcıyla bitişi arasındaki saatlere oranla dağıtır.
    static func spread(_ hours: inout [Double], from a: Double, to b: Double, seconds: Double) {
        guard b > a, seconds > 0 else { return }
        let scale = seconds / ((b - a) / 1000)
        var t = a
        var steps = 0
        while t < b && steps < 400 {
            steps += 1
            let offset = Double(TimeZone.current.secondsFromGMT(for: Date(timeIntervalSince1970: t / 1000)))
            let local = t / 1000 + offset
            let slot = floor(local / 3600)
            let hour = ((Int(slot) % 24) + 24) % 24
            let next = min(b, ((slot + 1) * 3600 - offset) * 1000)
            if next <= t { break }
            hours[hour] += (next - t) / 1000 * scale
            t = next
        }
    }

    /// Hafta sonunun günlük ortalaması, hafta içininkinden ne kadar fazla (eksiyse az); ikisi de yoksa nil
    var weekendDiff: Double? {
        guard let a = weekdayPart.avg, let b = weekendPart.avg else { return nil }
        return b - a
    }

    /// En verimli 3 saat: "09-12"
    var bestWindow: String? {
        guard hours.reduce(0, +) > 0 else { return nil }
        var best = 0
        var bestSum = -1.0
        for i in 0...21 {
            let v = hours[i] + hours[i + 1] + hours[i + 2]
            if v > bestSum {
                bestSum = v
                best = i
            }
        }
        return String(format: "%02d-%02d", best, best + 3)
    }

    /// Çalışılan saatler arasındaki en zayıf saat: "18-19"
    var weakestHour: String? {
        guard let top = hours.max(), top > 0 else { return nil }
        let active = hours.indices.filter { hours[$0] >= top * 0.25 }
        guard let lo = active.first, let hi = active.last, hi - lo >= 2 else { return nil }
        var weak = lo
        for i in lo...hi where hours[i] < hours[weak] {
            weak = i
        }
        return String(format: "%02d-%02d", weak, weak + 1)
    }
}

/// REKOR sayfasının hesapları
struct RecordsModel {
    /// En iyi 10 gün (en az 1 dakika)
    let top: [(key: String, total: Int)]
    let bestWeek: (ws: String, total: Int)?
    let totalScore: Int

    init(_ s: StatsSnapshot) {
        top = s.totals
            .filter { $0.value >= 60 }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(10)
            .map { (key: $0.key, total: $0.value) }
        var best: (ws: String, total: Int)? = nil
        var ws = DayKey.weekStart(s.firstDay)
        let last = DayKey.weekStart(s.today)
        var steps = 0
        while ws <= last && steps < 2000 {
            steps += 1
            let t = s.weekTotal(ws)
            if t >= 60 && t > (best?.total ?? 0) {
                best = (ws: ws, total: t)
            }
            ws = DayKey.add(ws, 7)
        }
        bestWeek = best
        totalScore = s.totals.values.reduce(0, +)
    }
}

/// Haftalık özet hesapları
struct WeekModel {
    let ws: String
    let keys: [String]
    let total: Int
    let average: Double?
    /// Gelecek günler için nil
    let values: [Int?]
    let bestIndex: Int?
    /// Geçen haftaya göre fark (geçen hafta kayıt yoksa nil)
    let diff: Int?

    init(_ s: StatsSnapshot, weekStart: String) {
        let days = StatsSnapshot.weekKeys(weekStart)
        let vals: [Int?] = days.map { k -> Int? in k > s.today ? nil : s.total(k) }
        var bi: Int? = nil
        var best = 0
        for (i, v) in vals.enumerated() {
            if let v = v, v > best {
                best = v
                bi = i
            }
        }
        let sum = s.weekTotal(weekStart)
        let prev = DayKey.add(weekStart, -7)
        ws = weekStart
        keys = days
        total = sum
        average = s.average(days)
        values = vals
        bestIndex = bi
        diff = DayKey.add(prev, 6) >= s.firstDay ? sum - s.weekTotal(prev) : nil
    }
}
