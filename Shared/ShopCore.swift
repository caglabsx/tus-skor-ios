import Foundation

// Puan ve dükkân (1.2): 1 saat çalışma = 10 puan. Puanlarla dükkândan tema (ve ileride başka şeyler) alınır.
// 1.3: günlük saat çarpanı (ilk 3 saat 10, 3-5. saat 15, 5-7. saat 20, 7. saatten sonra 50 puan/saat; 10 saate
// ulaşınca +100) ve rozet puanları.

/// Dükkândan alınan ürün
struct ShopPurchase: Codable, Equatable {
    /// Ürünün kimliği (ör. "tema.os")
    var id: String
    /// Ödenen puan
    var p: Int
    /// Alındığı an (milisaniye)
    var at: Double
}

/// Puan ve dükkân bilgisi. Çalışma kayıtlarıyla birlikte yedeğe girer; SIFIRLA'dan etkilenmez.
struct ShopState: Codable, Equatable {
    /// Puanların sayılmaya başladığı an (milisaniye): 1.2 bu telefonda ilk açıldığında.
    /// Bundan önce eklenen kayıtlar puan getirmez (güncellemeyle herkes 0 puanla başlar).
    var start: Double
    /// Önceki SIFIRLA'larda saklanan kronometre süresi (saniye). Elle eklenen sürelerin puanı sıfırlamada gider.
    var kept: Int? = nil
    /// TestFlight'ta eklenen test puanı (App Store sürümünde sayılmaz)
    var test: Int? = nil
    /// Alınanlar
    var owned: [ShopPurchase]? = nil
    /// Çarpanın başladığı gün (1.3 bu telefonda ilk açıldığında); bu günden önceki günler 1 saat = 10 puan
    var m: String? = nil
    /// Önceki SIFIRLA'larda saklanan çarpanlı kronometre puanı
    var keptP: Int? = nil
    /// Rozet puanı: puanı verilmiş rozetler ve toplamı. Rozet sonradan kaybedilse de puanı kalır.
    var bd: [String]? = nil
    var b: Int? = nil
}

enum BuildKind {
    /// TestFlight'tan yüklenen uygulamanın makbuz dosyasının adı "sandboxReceipt" olur.
    static let isTestFlight: Bool = {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }()
}

/// Puan hesabı
enum ShopMath {
    /// 1 saat = 10 puan: 6 dakikada 1 puan
    static let secondsPerPoint = 360

    /// Süren kronometrenin puanların başladığı andan sonraki parçaları
    static func clampedRun(_ run: RunState?, start: Double) -> RunState? {
        guard let run = run else { return nil }
        var segs: [[Double?]] = []
        for sg in run.segs {
            guard let a = sg.first ?? nil else { continue }
            let b: Double? = sg.count > 1 ? sg[1] : nil
            if let end = b, end <= start { continue }
            let begin: Double = max(a, start)
            segs.append([begin, b])
        }
        return segs.isEmpty ? nil : RunState(segs: segs, chk: run.chk)
    }

    /// Günlük çarpan basamakları: (bu saate kadar, saat başına puan)
    static let tiers: [(upTo: Int, perHour: Int)] = [(3, 10), (5, 15), (7, 20), (10, 50)]
    /// 10. saatten sonra da 50 puan/saat (artmaz)
    static let afterTiers = 50
    /// 10 saate ulaşan güne bir kez
    static let tenHourBonus = 100
    static let tenHours = 10 * 3600

    /// Bir günün çarpanlı puanı
    static func dayPoints(_ seconds: Int) -> Int {
        var total = 0.0
        var lower = 0
        for t in tiers {
            let up = t.upTo * 3600
            let part = max(0, min(seconds, up) - lower)
            total += Double(part) * Double(t.perHour) / 3600
            lower = up
        }
        if seconds > lower {
            total += Double(seconds - lower) * Double(afterTiers) / 3600
        }
        return Int(total) + (seconds >= tenHours ? tenHourBonus : 0)
    }

    /// Puan getiren süre gün gün (saniye). `onlyStopwatch`: elle eklenenler sayılmaz (SIFIRLA için).
    static func earnedDays(_ data: StudyData, now: Double, fromDay: String? = nil,
                           onlyStopwatch: Bool = false) -> [String: Int] {
        guard let start = data.shop?.start else { return [:] }
        var days: [String: Int] = [:]
        for s in data.sessions where s.at >= start {
            if let from = fromDay, s.day < from { continue }
            if onlyStopwatch && s.k == "man" { continue }
            days[s.day, default: 0] += s.dur
        }
        for (k, p) in DayMath.split(clampedRun(data.run, start: start), now: now) {
            if let from = fromDay, k < from { continue }
            days[k, default: 0] += Int(p.ms / 1000)
        }
        return days
    }

    /// Günlerin puanı: çarpan gününden önceki günler toplanıp 1 saat = 10 puanla, sonrakiler çarpanla
    static func pointsOf(_ days: [String: Int], from m: String?) -> Int {
        var flat = 0
        var tiered = 0
        for (k, sec) in days {
            if let m, k >= m {
                tiered += dayPoints(sec)
            } else {
                flat += sec
            }
        }
        return flat / secondsPerPoint + tiered
    }

    /// Puan getiren süre (saniye), kronometre ve elle eklenen ayrı.
    /// `fromDay` verilirse yalnızca o günden sonraki günler sayılır (bu haftanın puanı için).
    static func earnedSeconds(_ data: StudyData, now: Double, fromDay: String? = nil) -> (sw: Int, man: Int) {
        guard let start = data.shop?.start else { return (0, 0) }
        var sw = 0
        var man = 0
        for s in data.sessions where s.at >= start {
            if let from = fromDay, s.day < from { continue }
            if s.k == "man" {
                man += s.dur
            } else {
                sw += s.dur
            }
        }
        for (k, p) in DayMath.split(clampedRun(data.run, start: start), now: now) {
            if let from = fromDay, k < from { continue }
            sw += Int(p.ms / 1000)
        }
        return (sw, man)
    }

    /// Kazanılan puan (harcananlar düşülmeden)
    static func points(_ data: StudyData, now: Double, countTest: Bool) -> Int {
        guard let shop = data.shop else { return 0 }
        let days = earnedDays(data, now: now)
        let base = (shop.kept ?? 0) / secondsPerPoint + (shop.keptP ?? 0) + pointsOf(days, from: shop.m)
        return base + (shop.b ?? 0) + (countTest ? (shop.test ?? 0) : 0)
    }

    /// Harcanan puan
    static func spent(_ data: StudyData) -> Int {
        (data.shop?.owned ?? []).reduce(0) { $0 + $1.p }
    }

    /// Bu hafta (pazartesiden bu yana) kazanılan puan
    static func weekPoints(_ data: StudyData, now: Double) -> Int {
        let today = DayKey.key(ms: now)
        let days = earnedDays(data, now: now, fromDay: DayKey.weekStart(today))
        return pointsOf(days, from: data.shop?.m)
    }

    /// 1.3'te dükkândan kalkan ürünler: ortam sesleri, ses paketleri, rakam stilleri, bayraklar, polaroid,
    /// takvim çıkartmaları, Chronie OS imleçleri, Elmas ve Kedi kulağı çerçeveleri
    static func retired(_ id: String) -> Bool {
        let prefixes = ["ortam.", "ses.", "rakam.", "bayrak.", "paylasim.", "cikartma.", "imlec."]
        return prefixes.contains { id.hasPrefix($0) } || id == "cerceve.elmas" || id == "cerceve.kedi-kulagi"
            || id == "simge.gece" || id == "simge.neon"
    }

    /// Kalkan ürünleri alınanlardan çıkarır: harcanan puan onlar kadar azalır, yani puanları geri gelir.
    /// Çıkanları döndürür (yedekten yüklenen eski kayıtlarda da çalışır).
    static func retire(_ data: inout StudyData) -> [ShopPurchase] {
        guard var shop = data.shop, let owned = shop.owned else { return [] }
        let gone = owned.filter { retired($0.id) }
        guard !gone.isEmpty else { return [] }
        shop.owned = owned.filter { !retired($0.id) }
        data.shop = shop
        return gone
    }

    /// Fiyatı düşen ürünleri alanlara aradaki fark iade edilir: ödenen puan yeni fiyata indirilir. İade edilen toplamı döndürür.
    static func reprice(_ data: inout StudyData, price: (String) -> Int?) -> Int {
        guard var shop = data.shop, var owned = shop.owned else { return 0 }
        var back = 0
        for i in owned.indices {
            if let p = price(owned[i].id), p < owned[i].p {
                back += owned[i].p - p
                owned[i].p = p
            }
        }
        guard back > 0 else { return 0 }
        shop.owned = owned
        data.shop = shop
        return back
    }

    /// Puan eksiye düştüyse en son alınanlar sırayla geri kilitlenir. Kilitlenenleri döndürür.
    static func relock(_ data: inout StudyData, now: Double, countTest: Bool) -> [ShopPurchase] {
        guard var shop = data.shop, var owned = shop.owned, !owned.isEmpty else { return [] }
        let earned = points(data, now: now, countTest: countTest)
        var used = owned.reduce(0) { $0 + $1.p }
        guard used > earned else { return [] }
        owned.sort { $0.at < $1.at }
        var lost: [ShopPurchase] = []
        while used > earned, let last = owned.last {
            owned.removeLast()
            used -= last.p
            lost.append(last)
        }
        shop.owned = owned
        data.shop = shop
        return lost
    }

    /// SIFIRLA: kronometreyle kazanılan puan (süren kronometre dahil) saklanır, elle eklenenlerin puanı gider.
    static func afterReset(_ old: StudyData, now: Double) -> ShopState? {
        guard var shop = old.shop else { return nil }
        let days = earnedDays(old, now: now, onlyStopwatch: true)
        var flat = 0
        var tiered: [String: Int] = [:]
        for (k, sec) in days {
            if let m = shop.m, k >= m {
                tiered[k] = sec
            } else {
                flat += sec
            }
        }
        shop.kept = (shop.kept ?? 0) + flat
        shop.keptP = (shop.keptP ?? 0) + pointsOf(tiered, from: shop.m)
        return shop
    }
}

/// Alınanların UserDefaults'taki kopyası: tema seçimi gibi yerler kayıt dosyasını açmadan bakabilsin.
enum ShopMirror {
    static let key = "dukkan.alinanlar"

    static func store(_ shop: ShopState?) {
        let ids = (shop?.owned ?? []).map { $0.id }.sorted()
        if UserDefaults.standard.stringArray(forKey: key) != ids {
            UserDefaults.standard.set(ids, forKey: key)
        }
    }

    static func owns(_ id: String) -> Bool {
        (UserDefaults.standard.stringArray(forKey: key) ?? []).contains(id)
    }
}
