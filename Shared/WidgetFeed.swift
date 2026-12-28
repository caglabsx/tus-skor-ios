import Foundation
import WidgetKit

// ANA EKRAN WİDGET'I (1.4): uygulama, widget'ın göstereceği her şeyi bu özete yazar ve ortak alana
// (App Group) bırakır. Widget kendi başına kayıtlara bakamaz; yalnızca bu özeti okur.
// Kronometre çalışırken süre widget'ta sistem saatiyle kendi kendine ilerler; özet ancak bir şey değişince
// (başlat, mola, bitir, hedef, tema…) yeniden yazılır.

struct WidgetFeed: Codable, Equatable {
    /// RAKİP SATIRI basamağı: "ORTALAMA", "HEDEF", "ELİF"… ve ulaşılacak günlük toplam (saniye)
    struct Rung: Codable, Equatable {
        var name: String
        var title: String
        var target: Int
    }

    /// Özetin günü ("yyyy-MM-dd"; gün 04:00'te başlar)
    var day: String
    /// O gün biten çalışma (saniye); şu an süren bölüm hariç
    var done: Int
    /// Kronometre çalışıyorsa süren bölümün o güne düşen başlangıcı
    var since: Date?
    /// Oturum açık ama molada
    var paused: Bool
    /// "arcade", "os", "uzay"
    var theme: String
    /// Günlük hedef: hafta içi / hafta sonu (saniye; 0 = yok)
    var goalWd: Int
    var goalWe: Int
    /// Özetin günü izin günü mü (o gün hedef yok)
    var izin: Bool
    /// Çalışma serisi (gün)
    var streak: Int
    /// Sınav günü ("yyyy-MM-dd"); seçilmediyse yok
    var exam: String?
    /// Özetin gününe ait RAKİP SATIRI basamakları (satır kapalıysa boş)
    var rungs: [Rung]
    /// HI-SCORE: özetin günü dışındaki en iyi gün (saniye). Eski özetlerde yok.
    var best: Int?
    /// UZAY yolculuğu: şu an süren bölüm hariç yolculuğa sayılan süre (saniye, dakikaya yuvarlı).
    /// Uzay teması alınmadıysa yok.
    var journey: Int?

    static let appGroup = "group.com.caglartezcan.chronie"
    static let storeKey = "widget.feed"
    static let kind = "ChronieToday"

    private static var store: UserDefaults? {
        UserDefaults(suiteName: appGroup)
    }

    static func load() -> WidgetFeed? {
        guard let raw = store?.data(forKey: storeKey) else { return nil }
        return try? JSONDecoder().decode(WidgetFeed.self, from: raw)
    }

    /// Özet değiştiyse yazar ve widget'ları tazeler
    static func save(_ feed: WidgetFeed) {
        guard let store, let raw = try? JSONEncoder().encode(feed) else { return }
        if store.data(forKey: storeKey) == raw { return }
        store.set(raw, forKey: storeKey)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }

    /// Günün başladığı an (04:00)
    static func dayStart(_ key: String) -> Date {
        let p = DayKey.parts(key)
        var c = DateComponents()
        c.year = p.y
        c.month = p.m
        c.day = p.d
        c.hour = DayKey.dayStartHour
        return DayKey.calendar.date(from: c) ?? Date()
    }

    /// Bir sonraki günün başladığı an
    static func nextDayStart(after date: Date) -> Date {
        dayStart(DayKey.add(DayKey.key(date), 1))
    }

    /// Widget'ın belli bir anda göstereceği hâl. Gün değiştiyse biten süre sıfırlanır; çalışmaya devam
    /// ediliyorsa yeni günün sayacı 04:00'ten başlar.
    func at(_ date: Date) -> WidgetDay {
        let today = DayKey.key(date)
        let sameDay = today == day
        var since = self.since
        if !sameDay, let s = since {
            since = max(s, Self.dayStart(today))
        }
        let done = sameDay ? self.done : 0
        let live = since.map { max(0, Int(date.timeIntervalSince($0))) } ?? 0
        let total = done + live
        // Gün değiştiyse özetin günü de geçmiş günlere katılır
        var prior = best ?? 0
        if !sameDay {
            let carried = self.since.map { max(0, Int(Self.dayStart(today).timeIntervalSince($0))) } ?? 0
            prior = max(prior, self.done + carried)
        }
        // Yolculuk: süren bölüm gün değişse de bütünüyle sayılır
        let journeyNow = journey.map { $0 + (self.since.map { max(0, Int(date.timeIntervalSince($0))) } ?? 0) }
        let weekly = DayKey.weekdayIndex(today) >= 5 ? goalWe : goalWd
        let goal = (sameDay && izin) || weekly <= 0 ? nil : weekly
        var next: Rung?
        if sameDay {
            next = rungs.sorted(by: { $0.target < $1.target }).first(where: { $0.target > total })
        }
        var examDays: Int?
        if let exam {
            let n = DayKey.number(exam) - DayKey.number(today)
            examDays = n >= 0 ? n : nil
        }
        return WidgetDay(date: date, total: total, running: since != nil, paused: since == nil && paused,
                         goal: goal, next: next, streak: streak, examDays: examDays, theme: theme,
                         prior: prior, journey: journeyNow)
    }

    /// Kronometre çalışırken widget'ın kendini yenilemesi gereken anlar: sıradaki basamağa, hedefe ve rekora
    /// ulaşıldığında, bir de beş dakikada bir (hedef çubuğu, yüzde, gemi ilerlesin diye). Bunlar en çok üç saat
    /// ileriye yazılır; sonunda widget yeniden sorar. Kronometre durmuşsa yalnızca yeni günün başlangıcı.
    func changes(after date: Date) -> [Date] {
        var out: [Date] = []
        let now = at(date)
        let next = Self.nextDayStart(after: date)
        var horizon = next
        if now.running {
            horizon = min(next, date.addingTimeInterval(3 * 3600))
            var targets = rungs.map(\.target)
            if let g = now.goal {
                targets.append(g)
            }
            if now.prior > 0 {
                targets.append(now.prior + 1)
            }
            for t in Set(targets) where t > now.total {
                out.append(date.addingTimeInterval(TimeInterval(t - now.total)))
            }
            var tick = date.addingTimeInterval(Self.tick)
            while tick < horizon {
                out.append(tick)
                tick = tick.addingTimeInterval(Self.tick)
            }
        }
        out = out.filter { $0 > date && $0 < horizon }
        out.append(horizon)
        return out.sorted()
    }

    /// Çalışırken widget'ın kendini tazeleme aralığı
    static let tick: TimeInterval = 5 * 60
}

/// Widget'ın bir andaki hâli
struct WidgetDay {
    let date: Date
    /// O andaki günlük toplam (saniye)
    let total: Int
    let running: Bool
    let paused: Bool
    let goal: Int?
    let next: WidgetFeed.Rung?
    let streak: Int
    let examDays: Int?
    let theme: String
    /// Bugün dışındaki en iyi gün (saniye)
    var prior: Int = 0
    /// UZAY yolculuğu (saniye); tema alınmadıysa yok
    var journey: Int? = nil

    /// HI-SCORE: bugün rekoru geçtiyse bugünkü toplam
    var best: Int {
        max(prior, total)
    }

    /// Bugün rekor günü ve süre hâlâ işliyor (HI-SCORE da canlı sayar)
    var bestLive: Bool {
        running && total > prior
    }

    /// Hedefin dolan oranı (0...1); hedef yoksa yok
    var goalFraction: Double? {
        goal.map { min(1, Double(total) / Double(max(1, $0))) }
    }

    /// Çalışırken sayacın sıfır noktası: şimdi - günlük toplam
    var anchor: Date {
        date.addingTimeInterval(-TimeInterval(total))
    }

    /// Kilit ekranının saat görünümlerini (LiveClockText) yeniden kullanmak için
    var clockState: ChronieAttributes.ContentState {
        ChronieAttributes.ContentState(running: running, timerStart: anchor, elapsed: total, theme: theme)
    }

    /// Sıradaki basamağa kalan süre (saniye)
    var nextLeft: Int? {
        next.map { max(0, $0.target - total) }
    }

    static let sample = WidgetDay(date: Date(), total: 3 * 3600 + 20 * 60, running: false, paused: false,
                                  goal: 6 * 3600, next: WidgetFeed.Rung(name: "HEDEF", title: "Hedef", target: 6 * 3600),
                                  streak: 5, examDays: 87, theme: "arcade", prior: 8 * 3600 + 10 * 60,
                                  journey: 13 * 3600 + 20 * 60)
}
