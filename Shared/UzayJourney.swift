import Foundation

/// UZAY yolculuğunun bir durağı
struct UzayStop {
    /// Haritadaki adı
    let name: String
    /// Kısa adı (SIRADAKİ DURAK)
    let short: String
    /// Yönelme hâli: "AY'A"
    let dative: String
    /// Varmak için gereken çalışma (saat)
    let hours: Int
    /// Simge türü (UzayIkon-<tür>-a/-d)
    let icon: String
    /// Varış penceresindeki kısa bilgi
    let info: String
}

/// Yolculuk: Uzay temasının alındığı andan itibaren çalışılan süre gemiyi ilerletir (hangi temada olursa olsun).
/// Günde 6 saat çalışan biri Andromeda'ya 1 yılda varır (365 x 6 = 2.190 saat).
enum UzayJourney {
    static let stops: [UzayStop] = [
        UzayStop(name: "DÜNYA", short: "DÜNYA", dative: "DÜNYA'YA", hours: 0, icon: "earth",
                 info: "Evimiz. Yolculuk buradan başlıyor."),
        UzayStop(name: "ULUSLARARASI UZAY İSTASYONU", short: "İSTASYON", dative: "İSTASYONA", hours: 10, icon: "iss",
                 info: "Dünya'nın yaklaşık 400 km yukarısında. Dünya'nın çevresini 90 dakikada bir dolaşır."),
        UzayStop(name: "AY", short: "AY", dative: "AY'A", hours: 20, icon: "moon",
                 info: "Dünya'nın tek doğal uydusu. Bize hep aynı yüzünü gösterir."),
        UzayStop(name: "JAMES WEBB TELESKOBU", short: "WEBB", dative: "TELESKOBA", hours: 35, icon: "jwst",
                 info: "Dünya'dan 1,5 milyon km uzakta. Altın kaplı aynası 6,5 metre genişliğinde."),
        UzayStop(name: "MARS", short: "MARS", dative: "MARS'A", hours: 50, icon: "mars",
                 info: "Kızıl gezegen. Olimpos Dağı, Everest'in iki buçuk katı yüksekliğinde."),
        UzayStop(name: "PHOBOS", short: "PHOBOS", dative: "PHOBOS'A", hours: 70, icon: "phobos",
                 info: "Mars'ın büyük uydusu. Her yüzyılda Mars'a yaklaşık 2 metre yaklaşıyor."),
        UzayStop(name: "ASTEROİT KUŞAĞI", short: "ASTEROİT", dative: "ASTEROİTLERE", hours: 90, icon: "belt",
                 info: "Mars ile Jüpiter arasında milyonlarca kaya. En büyüğü cüce gezegen Ceres."),
        UzayStop(name: "JÜPİTER", short: "JÜPİTER", dative: "JÜPİTER'E", hours: 110, icon: "jupiter",
                 info: "Güneş Sistemi'nin en büyük gezegeni. Büyük Kırmızı Leke, Dünya'dan bile büyük."),
        UzayStop(name: "IO", short: "IO", dative: "IO'YA", hours: 135, icon: "io",
                 info: "Güneş Sistemi'nin en volkanik yeri. Yüzlerce etkin yanardağı var."),
        UzayStop(name: "EUROPA", short: "EUROPA", dative: "EUROPA'YA", hours: 160, icon: "europa",
                 info: "Buz kabuğunun altında, Dünya'daki bütün okyanuslardan fazla su olabilir."),
        UzayStop(name: "GANYMEDE", short: "GANYMEDE", dative: "GANYMEDE'E", hours: 190, icon: "ganymede",
                 info: "Güneş Sistemi'nin en büyük uydusu. Merkür gezegeninden bile büyük."),
        UzayStop(name: "SATÜRN", short: "SATÜRN", dative: "SATÜRN'E", hours: 225, icon: "saturn",
                 info: "Halkaları buz ve kayadan. Sudan hafif; dev bir havuzda yüzebilirdi."),
        UzayStop(name: "ENCELADUS", short: "ENCELADUS", dative: "ENCELADUS'A", hours: 260, icon: "enceladus",
                 info: "Güney kutbundan uzaya buz gayzerleri fışkırır."),
        UzayStop(name: "TİTAN", short: "TİTAN", dative: "TİTAN'A", hours: 300, icon: "titan",
                 info: "Kalın atmosferi olan tek uydu. Göllerinde su yerine metan var."),
        UzayStop(name: "URANÜS", short: "URANÜS", dative: "URANÜS'E", hours: 350, icon: "uranus",
                 info: "Yan yatmış gezegen: yörüngesinde neredeyse yuvarlanarak ilerler."),
        UzayStop(name: "NEPTÜN", short: "NEPTÜN", dative: "NEPTÜN'E", hours: 410, icon: "neptune",
                 info: "Güneş Sistemi'nin en hızlı rüzgârları burada: saatte 2.000 km'yi aşar."),
        UzayStop(name: "TRİTON", short: "TRİTON", dative: "TRİTON'A", hours: 470, icon: "triton",
                 info: "Neptün'ün çevresinde ters yönde döner. Büyük olasılıkla yakalanmış bir cüce gezegen."),
        UzayStop(name: "HALLEY KUYRUKLU YILDIZI", short: "HALLEY", dative: "HALLEY'E", hours: 540, icon: "comet",
                 info: "Yaklaşık 76 yılda bir Dünya'dan görülür. Bir sonraki gelişi 2061'de."),
        UzayStop(name: "PLÜTON", short: "PLÜTON", dative: "PLÜTON'A", hours: 620, icon: "pluto",
                 info: "Cüce gezegen. Yüzeyinde kalp biçiminde dev bir buzul var."),
        UzayStop(name: "ARROKOTH", short: "ARROKOTH", dative: "ARROKOTH'A", hours: 700, icon: "arrokoth",
                 info: "Bir uzay aracının yakından gördüğü en uzak cisim. Kardan adama benzer."),
        UzayStop(name: "VOYAGER 1", short: "VOYAGER", dative: "VOYAGER'A", hours: 800, icon: "voyager",
                 info: "1977'de fırlatıldı. İnsan yapımı en uzak araç; artık yıldızlararası uzayda."),
        UzayStop(name: "OORT BULUTU", short: "OORT", dative: "OORT BULUTUNA", hours: 910, icon: "oort",
                 info: "Güneş Sistemi'ni saran buzlu cisimler. Uzun dönemli kuyruklu yıldızlar buradan gelir."),
        UzayStop(name: "PROXİMA CENTAURİ", short: "PROXİMA", dative: "PROXİMA'YA", hours: 1040, icon: "proxima",
                 info: "Güneş'e en yakın yıldız: 4,2 ışık yılı uzakta."),
        UzayStop(name: "SİRİUS", short: "SİRİUS", dative: "SİRİUS'A", hours: 1180, icon: "sirius",
                 info: "Gece gökyüzünün en parlak yıldızı. 8,6 ışık yılı uzakta."),
        UzayStop(name: "ÜLKER YILDIZ KÜMESİ", short: "ÜLKER", dative: "ÜLKER'E", hours: 1340, icon: "pleiades",
                 info: "Çıplak gözle görülen genç yıldızlar. Yaklaşık 440 ışık yılı uzakta."),
        UzayStop(name: "BETELGEUSE", short: "BETELGEUSE", dative: "BETELGEUSE'E", hours: 1510, icon: "betelgeuse",
                 info: "Orion'un omzundaki kırmızı süperdev. Güneş'in yerinde olsa Mars'ın yörüngesini aşardı."),
        UzayStop(name: "ORİON BULUTSUSU", short: "ORİON", dative: "ORİON'A", hours: 1710, icon: "orion",
                 info: "Yeni yıldızların doğduğu dev bir gaz bulutu. Çıplak gözle bile görülür."),
        UzayStop(name: "SAMANYOLU'NUN MERKEZİ", short: "KARA DELİK", dative: "KARA DELİĞE", hours: 1940,
                 icon: "blackhole", info: "Ortasında Güneş'ten 4 milyon kat ağır bir kara delik var."),
        UzayStop(name: "ANDROMEDA GALAKSİSİ", short: "ANDROMEDA", dative: "ANDROMEDA'YA", hours: 2190, icon: "andromeda",
                 info: "En yakın büyük galaksi komşumuz: 2,5 milyon ışık yılı uzakta. Yolculuk tamam!"),
    ]

    static var last: Int { stops.count - 1 }

    /// Dükkândaki UZAY temasının kimliği (ShopCatalog.themeUzay)
    static let shopID = "tema.uzay"

    /// Uzay temasının alındığı an (milisaniye)
    static func start(_ data: StudyData) -> Double? {
        (data.shop?.owned ?? []).first(where: { $0.id == shopID })?.at
    }

    /// Yolculuğa sayılan süre (saniye). Kronometre: alındığı andan sonraki kısım. Elle eklenen: yalnızca alındığı
    /// günden sonraki günler. Süre silinirse gemi geri gider; SIFIRLA kayıtları sildiği için Dünya'ya döner.
    /// `through`: yalnızca bu güne kadar (bu gün dahil) çalışılanlar (haftalık rapordaki yolculuk için).
    static func seconds(_ data: StudyData, now: Double, through: String? = nil) -> Int {
        guard let p = start(data) else { return 0 }
        let startDay = DayKey.key(ms: p)
        var total: Double = 0
        for s in data.sessions {
            if let last = through, s.day > last {
                continue
            }
            if s.k == "man" {
                if s.day > startDay {
                    total += Double(s.dur)
                }
            } else if let a = s.s, let b = s.e, b > a {
                if a >= p {
                    total += Double(s.dur)
                } else if b > p {
                    total += Double(s.dur) * (b - p) / (b - a)
                }
            } else if s.day > startDay {
                total += Double(s.dur)
            }
        }
        for (day, part) in DayMath.split(ShopMath.clampedRun(data.run, start: p), now: now) {
            if let last = through, day > last {
                continue
            }
            total += part.ms / 1000
        }
        // TestFlight'ta eklenen süre bugüne sayılır
        if let last = through, last < DayKey.key(ms: now) {
            return Int(total)
        }
        return Int(total) + testSeconds
    }

    // MARK: TestFlight

    /// TestFlight'ta haritadaki TEST düğmesiyle eklenen yolculuk süresi (App Store sürümünde sayılmaz)
    static var testSeconds: Int {
        guard BuildKind.isTestFlight else { return 0 }
        return UserDefaults.standard.integer(forKey: UzayKeys.test)
    }

    /// TestFlight: sıradaki durağa atla
    static func testJump(_ data: StudyData, now: Double) {
        guard BuildKind.isTestFlight, let rem = remaining(seconds(data, now: now)) else { return }
        UserDefaults.standard.set(testSeconds + rem, forKey: UzayKeys.test)
    }

    /// TestFlight: eklenen test süresini sil (gemi gerçek çalışmanın yerine döner)
    static func testReset() {
        UserDefaults.standard.removeObject(forKey: UzayKeys.test)
    }

    /// Son varılan durak ve sıradakine giden yolun oranı (0...1)
    static func position(_ seconds: Int) -> (index: Int, fraction: Double) {
        let h = Double(seconds) / 3600
        var k = 0
        for (i, st) in stops.enumerated() where h >= Double(st.hours) {
            k = i
        }
        if k == last {
            return (k, 1)
        }
        let a = Double(stops[k].hours)
        let b = Double(stops[k + 1].hours)
        return (k, min(1, max(0, (h - a) / (b - a))))
    }

    /// Sıradaki durağa kalan süre (saniye); son duraktaysa nil
    static func remaining(_ seconds: Int) -> Int? {
        let k = position(seconds).index
        guard k < last else { return nil }
        return max(0, stops[k + 1].hours * 3600 - seconds)
    }

    /// Göstergedeki kısa süre: bir saatten fazlaysa en yakın saat ("23 SA"), azsa dakika ("45 DK")
    static func shortDuration(_ seconds: Int) -> String {
        let minutes = Int((Double(max(0, seconds)) / 60).rounded(.up))
        if minutes >= 60 {
            return "\(Int((Double(minutes) / 60).rounded())) SA"
        }
        return "\(max(1, minutes)) DK"
    }

    /// Haritadaki süre: "280 SA 40 DK", "0 SA 05 DK". `roundUp`: kalan süre (dakika yukarı yuvarlanır)
    static func mapDuration(_ seconds: Int, roundUp: Bool = false) -> String {
        let s = Double(max(0, seconds)) / 60
        let minutes = Int(roundUp ? s.rounded(.up) : s.rounded(.down))
        return "\(minutes / 60) SA " + String(format: "%02d", minutes % 60) + " DK"
    }

    /// "2.190 SA"
    static func hoursText(_ h: Int) -> String {
        if h >= 1000 {
            return "\(h / 1000)." + String(format: "%03d", h % 1000) + " SA"
        }
        return "\(h) SA"
    }

    /// Sol göstergedeki yazı: "AY'A 23 SA" ya da son durakta "ANDROMEDA'DASIN"
    static func readout(_ seconds: Int) -> String {
        let k = position(seconds).index
        guard k < last, let rem = remaining(seconds) else { return "ANDROMEDA'DASIN" }
        return "\(stops[k + 1].dative) \(shortDuration(rem))"
    }

    /// Pencerede görünen manzaranın resmi
    static func viewImage(_ index: Int) -> String {
        String(format: "UzayDurak%02d", min(max(0, index), last))
    }
}

/// UZAY temasının bu telefondaki ayarları
enum UzayKeys {
    /// İlk açılış gösterisi oynadı mı
    static let introDone = "uzay.acilis"
    /// "BAŞLAMAK İÇİN KOLU İT" ipucu kapandı mı (kol ilk kez itilince)
    static let hintDone = "uzay.ipucu"
    /// Kutlaması gösterilen son durak
    static let announced = "uzay.varilan"
    /// TestFlight: haritadaki TEST düğmesiyle eklenen yolculuk süresi (saniye)
    static let test = "uzay.test"
}
