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
    /// Takvim çıkartması ("tip-2"); 1.2'de vardı, 1.3'te kalktı (eski kayıtlarda durur)
    var st: String? = nil
    /// MOLA SAYACI (1.3): günün mola sayısı ve toplam mola süresi (saniye)
    var mc: Int? = nil
    var mt: Int? = nil
    /// 15 dakikadan kısa molaların sayısı (KISA MOLA rozeti)
    var mk: Int? = nil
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

/// Bitirilen büyük iş (BİTİRDİKLERİM)
struct DoneItem: Codable, Identifiable, Equatable {
    var id: String
    /// İşin adı
    var t: String
    /// Eklendiği an (milisaniye)
    var at: Double
}

/// GÜNLÜK HEDEF (1.4): bir günden başlayarak geçerli hedef. Hedef değişince yeni bir kayıt eklenir;
/// eski günler eski hedefe göre değerlendirilir. 0 = o günlerde hedef yok.
struct GoalEntry: Codable, Equatable {
    /// Geçerli olduğu ilk gün ("yyyy-MM-dd")
    var f: String
    /// Hafta içi ve hafta sonu hedefi (saniye)
    var wd: Int
    var we: Int
}

/// BİTİRDİKLERİM > DERSLER (1.4): bir ders ve bitirilen turları
struct Course: Codable, Identifiable, Equatable {
    var id: String
    /// Dersin adı
    var n: String
    /// Bitirilen turların anları (milisaniye), sırayla
    var r: [Double]
}

/// GRUP TAKVİMİ: bir grubun biten bir haftası (1.3). Grup verisinde yalnızca son 35 gün durduğu için
/// biten haftalar telefonda saklanır; yedeğe de girer.
struct GroupWeek: Codable, Equatable {
    /// Grubun kimliği
    var g: String
    /// Haftanın pazartesisi ("yyyy-MM-dd")
    var w: String
    /// Grubun adı (son görülen)
    var n: String
    var rows: [GroupWeekRow]
    /// TAKIM HEDEFİ (1.4): o haftanın grup hedefi (saniye); yoksa nil
    var h: Int? = nil
}

/// Haftadaki bir oyuncu
struct GroupWeekRow: Codable, Equatable {
    /// Üyelik kaydı
    var id: String
    /// ENGELLE için kişinin kimliği
    var b: String?
    /// Oyuncu adı
    var n: String
    /// O haftanın toplamı (saniye)
    var s: Int
    /// Bu telefonun sahibi mi
    var me: Bool?
    /// Profil simgesi, çerçevesi ve unvanı
    var i: String?
    var f: String?
    var u: String?
}

/// Üye olunan grup. Anahtar yalnızca telefonda ve yedek dosyasında durur.
struct GroupMembership: Codable, Identifiable, Equatable {
    /// Grubun ortak alandaki kimliği (anahtarın özetinden türetilir)
    var id: String
    /// Grubun şifre anahtarı (base64url); davet bağlantısında # işaretinden sonra gelir
    var key: String
    /// Kendi oyuncu kaydının adı
    var member: String
    /// Grubun adı (son görülen)
    var name: String
    /// Bu gruptaki oyuncu adı
    var player: String
    /// Grubu kuran kişi mi
    var owner: Bool
    /// Katılma anı (milisaniye)
    var joined: Double
    /// ŞU AN ÇALIŞIYOR bilgisini göster (nil = açık)
    var live: Bool?
}

struct StudyData: Codable, Equatable {
    var v: Int = 1
    var sessions: [StudySession] = []
    var days: [String: DayInfo] = [:]
    var run: RunState? = nil
    /// Bitirilen büyük işler
    var done: [DoneItem]? = nil
    /// Son yedeğin alındığı an (milisaniye)
    var lastBackup: Double? = nil
    /// NEW HIGH SCORE penceresinin gösterildiği gün
    var hsShown: String? = nil
    /// Üye olunan gruplar
    var groups: [GroupMembership]? = nil
    /// Gruplarda kazanılan rozetler: rozet → gün
    var groupBadges: [String: String]? = nil
    /// Grupta birinci olunan haftalar ("grup|pazartesi")
    var groupWins: [String]? = nil
    /// YENİ ROZET penceresi gösterilmiş rozetler (nil: özellik ilk kez çalışacak)
    var badgesSeen: [String]? = nil
    /// Puan ve dükkân (1.2'den beri)
    var shop: ShopState? = nil
    /// GRUP TAKVİMİ: grupların biten haftaları (1.3)
    var groupWeeks: [GroupWeek]? = nil
    /// GÜNLÜK HEDEF (1.4)
    var goals: [GoalEntry]? = nil
    /// BİTİRDİKLERİM > DERSLER (1.4)
    var courses: [Course]? = nil
    /// PROFİL VİTRİNİ (1.4): kişinin seçtiği rozetler (en çok 3)
    var showcase: [String]? = nil
    /// GÜNÜN ŞAMPİYONU (1.4): grupların biten günlerinin birincisi ("grup|gün" → kişinin ENGELLE kimliği).
    /// Grup verisinde yalnızca son 35 gün durduğu için telefonda saklanır; yedeğe de girer.
    var groupDays: [String: String]? = nil
    /// DÜELLO (1.4): açtığın düellolar, davetlere cevapların ("grup|düello" → "y"/"n"), biten düellolar ve
    /// sonuç ekranı gösterilenler
    var duels: [Duel]? = nil
    var duelAnswers: [String: String]? = nil
    var duelLog: [DuelLog]? = nil
    var duelSeen: [String]? = nil

    init() {}

    /// Eksik alanlar boş sayılır (eski ya da web sürümünden gelen yedekler için).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        v = try c.decodeIfPresent(Int.self, forKey: .v) ?? 1
        sessions = try c.decodeIfPresent([StudySession].self, forKey: .sessions) ?? []
        days = try c.decodeIfPresent([String: DayInfo].self, forKey: .days) ?? [:]
        run = try c.decodeIfPresent(RunState.self, forKey: .run)
        done = try c.decodeIfPresent([DoneItem].self, forKey: .done)
        lastBackup = try c.decodeIfPresent(Double.self, forKey: .lastBackup)
        hsShown = try c.decodeIfPresent(String.self, forKey: .hsShown)
        groups = try c.decodeIfPresent([GroupMembership].self, forKey: .groups)
        groupBadges = try c.decodeIfPresent([String: String].self, forKey: .groupBadges)
        groupWins = try c.decodeIfPresent([String].self, forKey: .groupWins)
        badgesSeen = try c.decodeIfPresent([String].self, forKey: .badgesSeen)
        shop = try c.decodeIfPresent(ShopState.self, forKey: .shop)
        groupWeeks = try c.decodeIfPresent([GroupWeek].self, forKey: .groupWeeks)
        goals = try c.decodeIfPresent([GoalEntry].self, forKey: .goals)
        courses = try c.decodeIfPresent([Course].self, forKey: .courses)
        showcase = try c.decodeIfPresent([String].self, forKey: .showcase)
        groupDays = try c.decodeIfPresent([String: String].self, forKey: .groupDays)
        duels = try c.decodeIfPresent([Duel].self, forKey: .duels)
        duelAnswers = try c.decodeIfPresent([String: String].self, forKey: .duelAnswers)
        duelLog = try c.decodeIfPresent([DuelLog].self, forKey: .duelLog)
        duelSeen = try c.decodeIfPresent([String].self, forKey: .duelSeen)
    }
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

    /// 1970-01-01'den bu yana gün sayısı (takvim hesabı, saat diliminden bağımsız)
    static func number(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let yy = m <= 2 ? y - 1 : y
        let era = (yy >= 0 ? yy : yy - 399) / 400
        let yoe = yy - era * 400
        let doy = (153 * ((m + 9) % 12) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    static func number(_ key: String) -> Int {
        let p = parts(key)
        return number(p.y, p.m, p.d)
    }

    static func key(number n: Int) -> String {
        let z = n + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        return make(y, m, d)
    }

    /// Bir güne gün ekler: add("2026-12-31", 1) = "2027-01-01"
    static func add(_ key: String, _ n: Int) -> String {
        self.key(number: number(key) + n)
    }

    static func daysInMonth(y: Int, m: Int) -> Int {
        let next = m == 12 ? number(y + 1, 1, 1) : number(y, m + 1, 1)
        return next - number(y, m, 1)
    }

    /// Haftanın günü: 0 = pazartesi ... 6 = pazar
    static func weekdayIndex(_ key: String) -> Int {
        ((number(key) + 3) % 7 + 7) % 7
    }

    /// Haftanın pazartesisi
    static func weekStart(_ key: String) -> String {
        add(key, -weekdayIndex(key))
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

/// Kayıt dosyası. 1.4 (68)'den beri uygulama ile widget / kilit ekranı düğmesinin ortak klasöründe (App Group) durur:
/// düğme hangi süreçte çalışırsa çalışsın aynı kaydı okuyup yazar. Eski yerdeki dosya ilk açılışta oraya kopyalanır
/// (eskisi silinmez).
enum StudyStore {
    private static let name = "chronie-data.json"

    /// 1.4 (67)'ye kadar: uygulamanın kendi klasörü
    static var legacyURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent(name)
    }

    /// Ortak klasör (App Group); izin yoksa nil
    static var sharedURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetFeed.appGroup)?
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(name)
    }

    /// Widget eklentisinde mi çalışıyoruz (kilit ekranı / widget düğmesi oraya düşerse)
    static var inExtension: Bool {
        Bundle.main.bundleURL.pathExtension == "appex"
    }

    /// Okunup yazılan dosya: ortak klasör; taşıma olmadıysa (kopyalanamadıysa) eski yer
    static var fileURL: URL {
        let fm = FileManager.default
        if let shared = sharedURL,
           inExtension || fm.fileExists(atPath: shared.path) || !fm.fileExists(atPath: legacyURL.path) {
            return shared
        }
        return legacyURL
    }

    /// Eski yerdeki kaydı ortak klasöre kopyalar (yalnızca uygulamada, bir kez)
    private static func migrateIfNeeded() {
        guard !inExtension, let shared = sharedURL else { return }
        let fm = FileManager.default
        guard !fm.fileExists(atPath: shared.path), fm.fileExists(atPath: legacyURL.path) else { return }
        do {
            try fm.createDirectory(at: shared.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: legacyURL, to: shared)
        } catch {
            print("Chronie: kayıt ortak klasöre taşınamadı: \(error)")
        }
    }

    static func load() -> StudyData {
        migrateIfNeeded()
        guard let raw = try? Data(contentsOf: fileURL),
              let data = try? JSONDecoder().decode(StudyData.self, from: raw) else {
            return StudyData()
        }
        return data
    }

    /// Dosyanın son yazıldığı an (başka bir süreç yazdıysa değişir)
    static func stamp() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: fileURL.path))?[.modificationDate] as? Date
    }

    /// Ayrı bir dosyaya kopya (yedekten yüklemeden önceki kayıtlar)
    static func saveCopy(_ data: StudyData, name: String) {
        guard let raw = try? JSONEncoder().encode(data) else { return }
        try? raw.write(to: fileURL.deletingLastPathComponent().appendingPathComponent(name), options: [.atomic])
    }

    static func save(_ data: StudyData) {
        // Widget eklentisi, uygulama kaydı hiç taşımadan boş bir kayıtla üstüne yazmasın
        if inExtension && !FileManager.default.fileExists(atPath: fileURL.path) {
            return
        }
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

    /// MOLA SAYACI: 12:34 (dakika:saniye); bir saati geçince 1:02:34
    static func ms(_ sec: Int) -> String {
        let s = max(0, sec)
        if s >= 3600 {
            return hmsShort(s)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    /// Sesli okuma: "1 saat 5 dakika", "12 dakika", "40 saniye"
    static func spoken(_ sec: Int) -> String {
        let s = max(0, sec)
        let h = s / 3600
        let m = (s % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h) saat \(m) dakika" : "\(h) saat"
        }
        return m > 0 ? "\(m) dakika" : "\(s) saniye"
    }
}
