import AVFoundation
import Combine
import SwiftUI
import UIKit

// Dükkân ürünleri (4. aşama): ortam sesleri, ses paketleri, uygulama simgeleri, rakam stilleri, profil simgeleri,
// profil çerçeveleri, grup unvanları, grup bayrakları, paylaşım çerçevesi, takvim çıkartmaları ve Chronie OS ekleri.

/// Dükkândaki bir ürün (temalar ShopCatalog.themes'te)
struct ShopItem: Identifiable {
    /// "ortam.kafe", "profil.baykus"...; noktadan sonrası çizimin adı
    let id: String
    /// Bölüm (ShopCatalog.Category.id)
    let cat: String
    /// ARCADE ve UZAY yazısı
    let name: String
    /// CHRONIE OS yazısı
    let osName: String
    /// 0: ücretsiz
    let price: Int
    let info: String
    /// Seçildiği yer ("ortam", "duvar"...); nil ise seçilmez (çıkartma paketleri alınınca kullanılır)
    let slot: String?
    /// "Yok" seçeneği (ÇERÇEVESİZ, TEMANIN RAKAMLARI...): bölümün ürün sayısına girmez
    let none: Bool

    var key: String {
        String(id.split(separator: ".").last ?? "")
    }

    var free: Bool {
        price == 0
    }
}

enum ShopItems {
    private static func item(_ id: String, _ cat: String, _ name: String, _ osName: String, _ price: Int, _ info: String,
                             slot: String? = nil, none: Bool = false) -> ShopItem {
        ShopItem(id: id, cat: cat, name: name, osName: osName, price: price, info: info, slot: slot ?? cat, none: none)
    }

    static let ortam: [ShopItem] = [
        item("ortam.yagmur", "ortam", "YAĞMUR", "Yağmur", 0, "Cama vuran hafif yağmur ve uzaktan uğultu."),
        item("ortam.kafe", "ortam", "KAFE", "Kafe", 150, "Uğultulu bir kafe; arada fincan sesleri."),
        item("ortam.kutuphane", "ortam", "KÜTÜPHANE", "Kütüphane", 150, "Sessiz salon; sayfa ve kalem sesleri."),
        item("ortam.somine", "ortam", "ŞÖMİNE", "Şömine", 150, "Çıtırdayan odunlar ve sıcak bir uğultu."),
        item("ortam.uzay", "ortam", "UZAY GEMİSİ", "Uzay gemisi", 150, "Motor uğultusu ve arada kokpit bipleri."),
    ]

    static let ses: [ShopItem] = [
        item("ses.klasik", "ses", "KLASİK", "Klasik", 0, "Temanın kendi sesleri: başlat, duraklat, bitir, rozet."),
        item("ses.daktilo", "ses", "DAKTİLO", "Daktilo", 150, "Tuşlarda daktilo tıkırtısı, bitirince satır sonu zili."),
        item("ses.piyano", "ses", "PİYANO", "Piyano", 150, "Yumuşak piyano notaları; rekor kırınca kısa bir melodi."),
        item("ses.telsiz", "ses", "UZAY TELSİZİ", "Uzay telsizi", 150,
             "Telsiz cızırtısı ve bip sesleri; başlatınca kalkış sesi."),
    ]

    static let simge: [ShopItem] = [
        item("simge.klasik", "simge", "KLASİK", "Klasik", 0, "Sarı kronometre."),
        item("simge.os", "simge", "CHRONİE OS", "Chronie OS", 200, "Krem pencerede saat."),
        item("simge.gece", "simge", "GECE", "Gece", 200, "Gece mavisinde gümüş kronometre."),
        item("simge.neon", "simge", "NEON", "Neon", 200, "Tuğla duvarda pembe neon."),
    ]

    static let rakam: [ShopItem] = [
        item("rakam.tema", "rakam", "TEMANIN RAKAMLARI", "Temanın rakamları", 0, "Her temanın kendi rakamları.",
             none: true),
        item("rakam.nokta", "rakam", "NOKTA MATRİS", "Nokta matris", 100, "Eski tabelalardaki gibi nokta nokta."),
        item("rakam.blok", "rakam", "DEV BLOK", "Dev blok", 100, "Kalın, iri piksel bloklar."),
        item("rakam.vektor", "rakam", "VEKTÖR", "Vektör", 100, "İnce çizgiler, eski oyun salonu ekranı gibi."),
    ]

    static let profil: [ShopItem] = {
        let list: [(String, String, String)] = [
            ("oyuncu", "OYUNCU", "Oyuncu"), ("baykus", "BAYKUŞ", "Baykuş"), ("astronot", "ASTRONOT", "Astronot"),
            ("robot", "ROBOT", "Robot"), ("tilki", "TİLKİ", "Tilki"), ("beyin", "BEYİN", "Beyin"), ("kedi", "KEDİ", "Kedi"),
            ("panda", "PANDA", "Panda"), ("penguen", "PENGUEN", "Penguen"), ("kurbaga", "KURBAĞA", "Kurbağa"),
            ("uzayli", "UZAYLI", "Uzaylı"), ("hayalet", "HAYALET", "Hayalet"), ("ejderha", "EJDERHA", "Ejderha"),
            ("sovalye", "ŞÖVALYE", "Şövalye"), ("ayi", "AYI", "Ayı"), ("kaplumbaga", "KAPLUMBAĞA", "Kaplumbağa"),
        ]
        return list.map { (k, n, o) -> ShopItem in
            ShopItems.item("profil." + k, "profil", n, o, k == "oyuncu" ? 0 : 50, "Gruplarda adının yanında görünür.")
        }
    }()

    static let cerceve: [ShopItem] = {
        let list: [(String, String, String)] = [
            ("altin", "ALTIN", "Altın"), ("defne", "DEFNE", "Defne"), ("gokkusagi", "GÖKKUŞAĞI", "Gökkuşağı"),
            ("yildizli", "YILDIZLI", "Yıldızlı"), ("cicekli", "ÇİÇEKLİ", "Çiçekli"), ("kalpli", "KALPLİ", "Kalpli"),
            ("kedi-kulagi", "KEDİ KULAĞI", "Kedi kulağı"), ("neon", "NEON", "Neon"), ("elmas", "ELMAS", "Elmas"),
            ("seker", "ŞEKER", "Şeker"), ("stetoskop", "STETOSKOP", "Stetoskop"),
        ]
        return [ShopItems.item("cerceve.yok", "cerceve", "ÇERÇEVESİZ", "Çerçevesiz", 0, "Profil simgen çerçevesiz görünür.",
                     none: true)]
            + list.map { (k, n, o) -> ShopItem in ShopItems.item("cerceve." + k, "cerceve", n, o, 100, "Profil simgenin etrafında.") }
    }()

    /// Grup unvanları: ad, açıklama, zemin ve yazı rengi
    static let titles: [(key: String, name: String, osName: String, info: String, fill: UInt32, ink: UInt32)] = [
        ("gece-kusu", "GECE KUŞU", "Gece kuşu", "Gece çalışanlar için.", 0xc9b6ff, 0x2a1f4d),
        ("soru-avcisi", "SORU AVCISI", "Soru avcısı", "Soru çözmeyi sevenler için.", 0xff8c5a, 0x3a1404),
        ("kutuphane-kurdu", "KÜTÜPHANE KURDU", "Kütüphane kurdu", "Kütüphaneden çıkmayanlar için.", 0x2bff6a, 0x052e14),
        ("kahve-canavari", "KAHVE CANAVARI", "Kahve canavarı", "Kahvesiz çalışamayanlar için.", 0xffd400, 0x3a2e00),
        ("maratoncu", "MARATONCU", "Maratoncu", "Uzun oturum yapanlar için.", 0x4d8dff, 0x06132e),
        ("erkenci-kus", "ERKENCİ KUŞ", "Erkenci kuş", "Sabah erken başlayanlar için.", 0xffa8c8, 0x3a0a1e),
        ("tekrar-ustasi", "TEKRAR USTASI", "Tekrar ustası", "Tekrarı aksatmayanlar için.", 0x7cf0c8, 0x05281c),
        ("deneme-savascisi", "DENEME SAVAŞÇISI", "Deneme savaşçısı", "Denemeleri kaçırmayanlar için.", 0xc8ccd8, 0x15171f),
        ("odak-makinesi", "ODAK MAKİNESİ", "Odak makinesi", "Telefona bakmadan çalışanlar için.", 0xff5ae0, 0x2a0524),
        ("cay-tiryakisi", "ÇAY TİRYAKİSİ", "Çay tiryakisi", "Demliği hep dolu olanlar için.", 0xe8502e, 0x2a0702),
    ]

    static let unvan: [ShopItem] = [
        item("unvan.yok", "unvan", "UNVANSIZ", "Unvansız", 0, "Adının altında unvan görünmez.", none: true),
    ] + titles.map { t -> ShopItem in ShopItems.item("unvan." + t.key, "unvan", t.name, t.osName, 50, t.info) }

    static let bayrak: [ShopItem] = [
        item("bayrak.yok", "bayrak", "BAYRAKSIZ", "Bayraksız", 0, "Grup adının yanında bayrak olmaz.", none: true),
        item("bayrak.yildiz", "bayrak", "YILDIZ", "Yıldız", 100, "Kurduğun grupların adının yanında."),
        item("bayrak.simsek", "bayrak", "ŞİMŞEK", "Şimşek", 100, "Kurduğun grupların adının yanında."),
        item("bayrak.kalp", "bayrak", "KALP", "Kalp", 100, "Kurduğun grupların adının yanında."),
        item("bayrak.roket", "bayrak", "ROKET", "Roket", 100, "Kurduğun grupların adının yanında."),
    ]

    static let paylasim: [ShopItem] = [
        item("paylasim.yok", "paylasim", "ÇERÇEVESİZ", "Çerçevesiz", 0, "Görsel olduğu gibi kaydedilir.", none: true),
        item("paylasim.polaroid", "paylasim", "POLAROİD", "Polaroid", 100,
             "Fotoğraflara kaydettiğin görsel polaroid fotoğraf olur."),
    ]

    static let cikartma: [ShopItem] = [
        ShopItem(id: "cikartma.ders", cat: "cikartma", name: "DERS", osName: "Ders", price: 0,
                 info: "Kitap, deneme, çalar saat, ampul, hedef, yıldız.", slot: nil, none: false),
        ShopItem(id: "cikartma.tip", cat: "cikartma", name: "TIP", osName: "Tıp", price: 50,
                 info: "Stetoskop, beyin, kalp, kapsül, tüp, kemik.", slot: nil, none: false),
        ShopItem(id: "cikartma.hava", cat: "cikartma", name: "HAVA", osName: "Hava", price: 50,
                 info: "Güneş, bulut, yağmur, şimşek, ay, gökkuşağı.", slot: nil, none: false),
        ShopItem(id: "cikartma.kutlama", cat: "cikartma", name: "KUTLAMA", osName: "Kutlama", price: 50,
                 info: "Pasta, hediye, balon, parti şapkası, madalya, taç.", slot: nil, none: false),
    ]

    static let osEkleri: [ShopItem] = {
        let walls: [(String, String, String)] = [
            ("krem", "KREM", "Krem"), ("deniz", "DENİZ", "Deniz"), ("bulutlar", "BULUTLAR", "Bulutlar"),
            ("gece", "GECE", "Gece"), ("tugla", "TUĞLA", "Tuğla"), ("defter", "DEFTER", "Defter"), ("dama", "DAMA", "Dama"),
            ("papatya", "PAPATYA", "Papatya"), ("ahsap", "AHŞAP", "Ahşap"),
        ]
        let cursors: [(String, String, String, String)] = [
            ("ok", "OK", "Ok", "Her zamanki ok."), ("kalem", "KALEM", "Kalem", "Kurşun kalem."), ("el", "EL", "El", "İşaret parmağı."),
        ]
        let w = walls.map { (k, n, o) -> ShopItem in
            ShopItems.item("duvar." + k, "osEkleri", n, o, k == "krem" ? 0 : 50, "Duvar kâğıdı.", slot: "duvar")
        }
        let c = cursors.map { (k, n, o, i) -> ShopItem in
            ShopItems.item("imlec." + k, "osEkleri", n, o, k == "ok" ? 0 : 100, i, slot: "imlec")
        }
        return w + c
    }()

    static let all: [ShopItem] = [ortam, ses, simge, rakam, profil, cerceve, unvan, bayrak, paylasim, cikartma, osEkleri]
        .flatMap { $0 }

    static func items(_ cat: String) -> [ShopItem] {
        all.filter { $0.cat == cat }
    }

    static func item(_ id: String) -> ShopItem? {
        all.first { $0.id == id }
    }

    /// Bölümün ürün sayısı ("yok" seçenekleri hariç, ücretsizler dahil)
    static func total(_ cat: String) -> Int {
        items(cat).filter { !$0.none }.count
    }

    static func title(_ key: String?) -> (key: String, name: String, osName: String, info: String, fill: UInt32,
                                          ink: UInt32)? {
        guard let key = key else { return nil }
        return titles.first { $0.key == key }
    }
}

// MARK: Seçimler

/// Seçili ürünler (bu telefonda). Alınmamış ya da geri kilitlenmiş ürün seçiliyse ücretsiz olan sayılır.
enum ShopChoice {
    static func key(_ slot: String) -> String {
        "secim." + slot
    }

    static func usable(_ item: ShopItem) -> Bool {
        item.free || ShopMirror.owns(item.id)
    }

    /// Seçili ürünün kimliği
    static func current(_ slot: String) -> String {
        let list = ShopItems.all.filter { $0.slot == slot }
        if let id = UserDefaults.standard.string(forKey: key(slot)), let it = list.first(where: { $0.id == id }), usable(it) {
            return id
        }
        return list.first { $0.free }?.id ?? ""
    }

    /// Seçili ürünün adı ("baykus"); "yok" seçiliyse nil
    static func currentKey(_ slot: String) -> String? {
        guard let it = ShopItems.item(current(slot)), !it.none else { return nil }
        return it.key
    }

    static func select(_ id: String) {
        guard let it = ShopItems.item(id), let slot = it.slot else { return }
        UserDefaults.standard.set(id, forKey: key(slot))
    }

    /// Ses paketinin dosya öneki ("daktilo_"); KLASİK ise nil
    static var soundPrefix: String? {
        switch current("ses") {
        case "ses.daktilo": return "daktilo_"
        case "ses.piyano": return "piyano_"
        case "ses.telsiz": return "telsiz_"
        default: return nil
        }
    }

    /// Ortam sesinin dosyası
    static func ambientFile(_ id: String) -> String {
        "ortam_" + (ShopItems.item(id)?.key ?? "yagmur")
    }

    /// Fotoğraflara kaydederken polaroid çerçeve
    static var polaroid: Bool {
        current("paylasim") == "paylasim.polaroid"
    }

    /// Takvim çıkartması kullanılabilir mi (paketi alınmış ya da ücretsiz)
    static func stickerUsable(_ sticker: String) -> Bool {
        let pack = String(sticker.split(separator: "-").first ?? "")
        guard let it = ShopItems.item("cikartma." + pack) else { return false }
        return usable(it)
    }
}

/// Ürün seçilince yapılacaklar (uygulama simgesi, ortam sesi, gruplar)
@MainActor
enum ShopEffects {
    private static var bag = Set<AnyCancellable>()

    /// Uygulama açılırken: kronometre başlayınca ya da durunca ortam sesi
    static func start() {
        StopwatchEngine.shared.$data
            .map { $0.run?.isRunning ?? false }
            .removeDuplicates()
            .sink { _ in
                Task { @MainActor in
                    AmbientPlayer.shared.update()
                }
            }
            .store(in: &bag)
    }

    /// KULLAN
    static func use(_ item: ShopItem) {
        ShopChoice.select(item.id)
        switch item.slot {
        case "simge":
            AppIconChoice.apply(item.id)
        case "ortam":
            AmbientPlayer.shared.update(restart: true)
        case "profil", "cerceve", "unvan":
            Task { @MainActor in
                await GroupSync.shared.pushMine()
            }
        case "bayrak":
            Task { @MainActor in
                await GroupSync.shared.applyFlag()
            }
        default:
            break
        }
        Feedback.shared.tap()
    }

    /// Açılışta: geri kilitlenen uygulama simgesi klasiğe döner
    static func check() {
        AppIconChoice.check()
    }
}

/// Uygulama simgesi (iPhone'un ana ekranı)
@MainActor
enum AppIconChoice {
    static func iconName(_ id: String) -> String? {
        switch id {
        case "simge.os": return "AppIcon-OS"
        case "simge.gece": return "AppIcon-Gece"
        case "simge.neon": return "AppIcon-Neon"
        default: return nil
        }
    }

    static var currentID: String {
        switch UIApplication.shared.alternateIconName {
        case "AppIcon-OS": return "simge.os"
        case "AppIcon-Gece": return "simge.gece"
        case "AppIcon-Neon": return "simge.neon"
        default: return "simge.klasik"
        }
    }

    static func apply(_ id: String) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        let name = iconName(id)
        guard UIApplication.shared.alternateIconName != name else { return }
        UIApplication.shared.setAlternateIconName(name, completionHandler: nil)
    }

    static func check() {
        let id = currentID
        if let it = ShopItems.item(id), !ShopChoice.usable(it) {
            apply("simge.klasik")
        }
    }
}

// MARK: Ortam sesi

/// Kronometre çalışırken seçili ortam sesini döngüyle çalar (Ayarlar > ORTAM SESİ açıksa). Telefon kilitliyken de çalar.
@MainActor
final class AmbientPlayer {
    static let shared = AmbientPlayer()

    private var player: AVAudioPlayer?
    private var file: String?
    private var previewPlayers: [AVAudioPlayer] = []
    private var previewTask: Task<Void, Never>?
    /// Döngü çalıyor mu (ses oturumu .playback)
    private(set) var active = false

    var enabled: Bool {
        UserDefaults.standard.bool(forKey: SettingsKey.ambient)
    }

    func update(restart: Bool = false) {
        let want = enabled && StopwatchEngine.shared.phase == .running
        guard want else {
            stopLoop()
            return
        }
        let f = ShopChoice.ambientFile(ShopChoice.current("ortam"))
        if !restart, f == file, player?.isPlaying == true {
            return
        }
        playLoop(f)
    }

    private func playLoop(_ f: String) {
        guard let url = Bundle.main.url(forResource: f, withExtension: "wav"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        stopPreview()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        player?.stop()
        p.numberOfLoops = -1
        p.volume = 0.7
        p.play()
        player = p
        file = f
        active = true
    }

    private func stopLoop() {
        player?.stop()
        player = nil
        file = nil
        if active {
            active = false
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
        }
    }

    /// Dükkândaki DİNLE: dosyaları sırayla (ortam sesinden 6 saniye)
    func preview(_ files: [String], gap: Double = 0.8, limit: Double = 6) {
        stopPreview()
        if !active {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        let players: [AVAudioPlayer] = files.compactMap { f in
            guard let url = Bundle.main.url(forResource: f, withExtension: "wav") else { return nil }
            return try? AVAudioPlayer(contentsOf: url)
        }
        previewPlayers = players
        previewTask = Task { @MainActor in
            for p in players {
                p.volume = 0.8
                p.prepareToPlay()
                p.play()
                let wait = files.count == 1 ? limit : max(gap, min(p.duration, 1.2))
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                if Task.isCancelled {
                    return
                }
            }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if !Task.isCancelled {
                AmbientPlayer.shared.stopPreview()
            }
        }
    }

    func stopPreview() {
        previewTask?.cancel()
        previewTask = nil
        for p in previewPlayers {
            p.stop()
        }
        previewPlayers = []
        if !active {
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
        }
    }

    /// Ürünün DİNLE dosyaları
    static func previewFiles(_ item: ShopItem) -> [String] {
        if item.cat == "ortam" {
            return [ShopChoice.ambientFile(item.id)]
        }
        let prefix: String
        switch item.id {
        case "ses.daktilo": prefix = "daktilo_"
        case "ses.piyano": prefix = "piyano_"
        case "ses.telsiz": prefix = "telsiz_"
        default:
            switch AppTheme.current {
            case .os: prefix = "os_"
            case .uzay: prefix = "uzay_"
            case .arcade: prefix = ""
            }
        }
        return ["baslat", "mola", "rozet"].map { prefix + $0 }
    }
}

// MARK: Çizimler

/// Ürünlerin hangi temada gösterildiği
enum ShopLook {
    case arcade, os, uzay
}

extension Sprite {
    /// UZAY monitörü için yeşil fosfor tonları (açıklığa göre)
    func phosphor() -> Sprite {
        let shades: [UInt32] = [0x061c0c, 0x164220, 0x286236, 0x3e914e, 0x70e17a, 0x96ff96]
        return Sprite(w: w, h: h, layers: layers.map { l in
            let r = Double((l.rgb >> 16) & 0xff)
            let g = Double((l.rgb >> 8) & 0xff)
            let b = Double(l.rgb & 0xff)
            let lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255
            let i = min(shades.count - 1, max(0, Int(lum * Double(shades.count))))
            return SpriteLayer(shades[i], l.r)
        })
    }

    /// Bu çizimin üstüne (dx, dy) kaydırılmış bir başkasını ekler
    func adding(_ other: Sprite, dx: Int, dy: Int) -> Sprite {
        let moved = other.layers.map { l -> SpriteLayer in
            var r = l.r
            var i = 0
            while i + 3 < r.count {
                r[i] += dx
                r[i + 1] += dy
                i += 4
            }
            return SpriteLayer(l.rgb, r)
        }
        return Sprite(w: max(w, other.w + dx), h: max(h, other.h + dy), layers: layers + moved)
    }
}

/// Profil simgesi ve çerçevesi: 24 birimlik kare; simge ortada 16 birim
struct AvatarView: View {
    /// Simgenin adı ("baykus"); yoksa OYUNCU
    let icon: String?
    let frame: String?
    var unit: CGFloat = 4.0 / 3.0
    var look: ShopLook = .arcade

    static func sprite(icon: String?, frame: String?) -> Sprite {
        let av = ShopArt.avatars[icon ?? "oyuncu"] ?? ShopArt.avatar_oyuncu
        let base = ShopArt.frames[frame ?? ""] ?? Sprite(w: 24, h: 24, layers: [])
        return base.adding(av, dx: 4, dy: 4)
    }

    var body: some View {
        let s = Self.sprite(icon: icon, frame: frame)
        PixelArt(sprite: look == .uzay ? s.phosphor() : s, unit: unit)
            .frame(width: 24 * unit, height: 24 * unit, alignment: .topLeading)
            .accessibilityHidden(true)
    }
}

/// Grup unvanı etiketi
struct TitleTag: View {
    let key: String?
    var look: ShopLook = .arcade

    var body: some View {
        if let t = ShopItems.title(key) {
            switch look {
            case .arcade:
                Text(verbatim: t.name)
                    .font(.pixel(7))
                    .foregroundColor(Color(rgb: t.ink))
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 3)
                    .background(Color(rgb: t.fill))
            case .os:
                Text(verbatim: t.osName)
                    .font(OSPal.text(18))
                    .foregroundColor(Color(rgb: t.ink))
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .background(Color(rgb: t.fill))
            case .uzay:
                Text(verbatim: t.name)
                    .font(UzayPal.vt(9.33))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .padding(.horizontal, 2.67)
                    .overlay(Rectangle().strokeBorder(UzayPal.dim, lineWidth: 0.67))
            }
        }
    }
}

/// Grup bayrağı (16x14)
struct FlagView: View {
    let key: String?
    var unit: CGFloat = 1.5
    var look: ShopLook = .arcade

    var body: some View {
        if let key = key, let s = ShopArt.flags[key] {
            PixelArt(sprite: look == .uzay ? s.phosphor() : s, unit: unit)
                .accessibilityHidden(true)
        }
    }
}

/// Takvim çıkartması (18x18)
struct StickerView: View {
    let id: String
    var unit: CGFloat = 1

    var body: some View {
        if let s = ShopArt.stickers[id] {
            PixelArt(sprite: s, unit: unit)
                .accessibilityHidden(true)
        }
    }
}

enum StickerCatalog {
    static let packs = ["ders", "tip", "hava", "kutlama"]

    static let names: [String: [String]] = [
        "ders": ["Kitap", "Deneme", "Çalar saat", "Ampul", "Hedef", "Yıldız"],
        "tip": ["Stetoskop", "Beyin", "Kalp", "Kapsül", "Tüp", "Kemik"],
        "hava": ["Güneş", "Parçalı bulut", "Yağmur", "Şimşek", "Ay", "Gökkuşağı"],
        "kutlama": ["Pasta", "Hediye", "Balon", "Parti şapkası", "Madalya", "Taç"],
    ]

    static func ids(_ pack: String) -> [String] {
        (0..<6).map { "\(pack)-\($0)" }
    }

    static func spoken(_ id: String) -> String {
        let parts = id.split(separator: "-")
        guard parts.count == 2, let list = names[String(parts[0])], let i = Int(parts[1]), i < list.count else { return id }
        return list[i]
    }
}

// MARK: Rakam stilleri

enum DigitStyle {
    case nokta, blok, vektor

    /// Seçili rakam stili; TEMANIN RAKAMLARI ise nil
    static var current: DigitStyle? {
        switch ShopChoice.current("rakam") {
        case "rakam.nokta": return .nokta
        case "rakam.blok": return .blok
        case "rakam.vektor": return .vektor
        default: return nil
        }
    }

    static let dot: [Character: [String]] = [
        "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    ]

    static let block: [Character: [String]] = [
        "0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
        "2": ["###", "..#", "###", "#..", "###"], "3": ["###", "..#", "###", "..#", "###"],
        "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "###", "..#", "###"],
        "6": ["###", "#..", "###", "#.#", "###"], "7": ["###", "..#", "..#", "..#", "..#"],
        "8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "###"],
    ]

    static let vector: [Character: [[CGPoint]]] = [
        "0": [[p(0, 0), p(4, 0), p(4, 6), p(0, 6), p(0, 0)], [p(0, 6), p(4, 0)]],
        "1": [[p(2, 0), p(2, 6)]],
        "2": [[p(0, 0), p(4, 0), p(4, 3), p(0, 3), p(0, 6), p(4, 6)]],
        "3": [[p(0, 0), p(4, 0), p(4, 6), p(0, 6)], [p(0, 3), p(4, 3)]],
        "4": [[p(0, 0), p(0, 3), p(4, 3)], [p(4, 0), p(4, 6)]],
        "5": [[p(4, 0), p(0, 0), p(0, 3), p(4, 3), p(4, 6), p(0, 6)]],
        "6": [[p(0, 0), p(0, 6), p(4, 6), p(4, 3), p(0, 3)]],
        "7": [[p(0, 0), p(4, 0), p(4, 6)]],
        "8": [[p(0, 0), p(4, 0), p(4, 6), p(0, 6), p(0, 0)], [p(0, 3), p(4, 3)]],
        "9": [[p(4, 3), p(0, 3), p(0, 0), p(4, 0), p(4, 6)]],
    ]

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x, y: y)
    }

    /// Satır sayısı (birim)
    var rows: CGFloat {
        switch self {
        case .nokta: return 7
        case .blok: return 5
        case .vektor: return 6.6
        }
    }

    /// Bir karakterin genişliği (birim, aradaki boşluk dahil)
    func advance(_ ch: Character) -> CGFloat {
        let colon = ch == ":"
        switch self {
        case .nokta: return colon ? 2 : 6
        case .blok: return colon ? 2 : 4
        case .vektor: return colon ? 2 : 6
        }
    }

    func width(_ text: String) -> CGFloat {
        max(0, text.reduce(CGFloat(0)) { $0 + advance($1) } - 1)
    }
}

/// Rakam stiliyle "00:47:12": yanan noktalar ya da (ghost) sönük noktalar
struct DigitStyleShape: Shape {
    let text: String
    let style: DigitStyle
    var ghost = false

    func path(in rect: CGRect) -> Path {
        let w = style.width(text)
        guard w > 0 else { return Path() }
        let u = min(rect.height / style.rows, rect.width / w)
        let x0 = rect.minX + (rect.width - w * u) / 2
        let y0 = rect.minY + (rect.height - style.rows * u) / 2
        var path = Path()
        var lines = Path()
        var x = x0
        for ch in text {
            switch style {
            case .nokta:
                addDots(&path, ch, x: x, y0: y0, u: u)
            case .blok:
                if !ghost {
                    addBlocks(&path, ch, x: x, y0: y0, u: u)
                }
            case .vektor:
                if !ghost {
                    addVector(&lines, &path, ch, x: x, y0: y0 + 0.3 * u, u: u)
                }
            }
            x += style.advance(ch) * u
        }
        if style == .vektor && !ghost {
            path.addPath(lines.strokedPath(StrokeStyle(lineWidth: 0.42 * u, lineCap: .round, lineJoin: .round)))
        }
        return path
    }

    private func addDots(_ path: inout Path, _ ch: Character, x: CGFloat, y0: CGFloat, u: CGFloat) {
        let r = u * 0.38
        if ch == ":" {
            if !ghost {
                for j in [2, 4] {
                    let c = CGPoint(x: x + u / 2, y: y0 + CGFloat(j) * u + u / 2)
                    path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                }
            }
            return
        }
        guard let rows = DigitStyle.dot[ch] else { return }
        for (j, row) in rows.enumerated() {
            for (i, c) in row.enumerated() where (c == "#") != ghost {
                let cx = x + CGFloat(i) * u + u / 2
                let cy = y0 + CGFloat(j) * u + u / 2
                path.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
            }
        }
    }

    private func addBlocks(_ path: inout Path, _ ch: Character, x: CGFloat, y0: CGFloat, u: CGFloat) {
        if ch == ":" {
            for fy in [1, 3] {
                path.addRect(CGRect(x: x, y: y0 + CGFloat(fy) * u + u * 0.15, width: u * 0.85, height: u * 0.7))
            }
            return
        }
        guard let rows = DigitStyle.block[ch] else { return }
        let gap = u * 0.08
        for (j, row) in rows.enumerated() {
            for (i, c) in row.enumerated() where c == "#" {
                path.addRect(CGRect(x: x + CGFloat(i) * u + gap, y: y0 + CGFloat(j) * u + gap, width: u - 2 * gap,
                                    height: u - 2 * gap))
            }
        }
    }

    private func addVector(_ lines: inout Path, _ dots: inout Path, _ ch: Character, x: CGFloat, y0: CGFloat, u: CGFloat) {
        if ch == ":" {
            let r = 0.34 * u
            for fy in [2, 4] {
                let c = CGPoint(x: x + u * 0.5, y: y0 + CGFloat(fy) * u)
                dots.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            }
            return
        }
        guard let strokes = DigitStyle.vector[ch] else { return }
        for s in strokes {
            guard let first = s.first else { continue }
            lines.move(to: CGPoint(x: x + first.x * u, y: y0 + first.y * u))
            for pt in s.dropFirst() {
                lines.addLine(to: CGPoint(x: x + pt.x * u, y: y0 + pt.y * u))
            }
        }
    }
}

/// Seçili rakam stiliyle süre: temanın renkleriyle (ARCADE sarı ve kırmızı gölge, CHRONIE OS mürekkep, UZAY yeşil)
struct DigitStyleView: View {
    let text: String
    let style: DigitStyle
    let look: ShopLook
    var color: Color? = nil

    var body: some View {
        GeometryReader { g in
            let u = min(g.size.height / style.rows, g.size.width / max(1, style.width(text)))
            ZStack {
                switch look {
                case .arcade:
                    DigitStyleShape(text: text, style: style, ghost: true)
                        .fill(Color(rgb: 0x221e08))
                    DigitStyleShape(text: text, style: style)
                        .fill(Pal.red)
                        .offset(x: u * 0.25, y: u * 0.25)
                    DigitStyleShape(text: text, style: style)
                        .fill(color ?? Pal.yellow)
                case .os:
                    DigitStyleShape(text: text, style: style, ghost: true)
                        .fill(Color(rgb: 0xe6dfcf))
                    DigitStyleShape(text: text, style: style)
                        .fill(color ?? OSPal.ink)
                case .uzay:
                    DigitStyleShape(text: text, style: style, ghost: true)
                        .fill(Color(rgb: 0x1c4624).opacity(0.8))
                    DigitStyleShape(text: text, style: style)
                        .fill(color ?? Color(rgb: 0x8cff8c))
                        .uzayGlow(Color(rgb: 0x46e664), radius: 3)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

// MARK: Paylaşım çerçevesi

/// POLAROİD: görselin etrafına kâğıt kenar ve altına tarih
@MainActor
enum PolaroidFrame {
    /// Kaydedilecek görsel: POLAROİD seçiliyse çerçeveli
    static func prepare(_ png: Data) -> Data {
        ShopChoice.polaroid ? (wrap(png) ?? png) : png
    }

    static func wrap(_ png: Data) -> Data? {
        guard let image = UIImage(data: png), let cg = image.cgImage else { return nil }
        let iw = CGFloat(cg.width)
        let ih = CGFloat(cg.height)
        let side = iw * 0.06
        let bottom = iw * 0.24
        let size = CGSize(width: iw + side * 2, height: ih + side + bottom)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let date = DateFormatter()
        date.locale = Locale(identifier: "tr_TR")
        date.dateFormat = "d MMMM yyyy"
        let caption = date.string(from: Date())
        let out = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: cg).draw(in: CGRect(x: side, y: side, width: iw, height: ih))
            UIColor(white: 0, alpha: 0.12).setStroke()
            ctx.cgContext.setLineWidth(max(1, iw / 540))
            ctx.cgContext.stroke(CGRect(x: side, y: side, width: iw, height: ih))
            let hand = UIFont(name: "Noteworthy-Bold", size: iw * 0.055) ?? UIFont.systemFont(ofSize: iw * 0.05)
            let small = UIFont(name: "Noteworthy-Light", size: iw * 0.035) ?? UIFont.systemFont(ofSize: iw * 0.03)
            let ink = UIColor(red: 0.16, green: 0.15, blue: 0.2, alpha: 1)
            (caption as NSString).draw(at: CGPoint(x: side * 1.3, y: ih + side + bottom * 0.22),
                                       withAttributes: [.font: hand, .foregroundColor: ink])
            let sign = "Chronie" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: small, .foregroundColor: UIColor(white: 0.45, alpha: 1)]
            let sw = sign.size(withAttributes: attrs).width
            sign.draw(at: CGPoint(x: size.width - side * 1.3 - sw, y: ih + side + bottom * 0.58), withAttributes: attrs)
        }
        return out.pngData()
    }
}

// MARK: Önizleme

/// Dükkândaki ürün kartının resmi
struct ShopItemPreview: View {
    let item: ShopItem
    let look: ShopLook
    var side: CGFloat = 56

    var body: some View {
        content
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        switch item.cat {
        case "ortam":
            icon("rain")
        case "ses":
            icon("speaker")
        case "simge":
            Image("Simge-" + item.key)
                .resizable()
                .interpolation(.medium)
                .frame(width: side * 0.9, height: side * 0.9)
                .clipShape(RoundedRectangle(cornerRadius: side * 0.2, style: .continuous))
                .saturation(look == .uzay ? 0.6 : 1)
        case "rakam":
            if let style = DigitStyle.style(item.id) {
                DigitStyleView(text: "47:12", style: style, look: look)
                    .frame(width: side, height: side * 0.42)
            } else {
                Text(verbatim: "12")
                    .font(look == .os ? OSPal.text(side * 0.5) : (look == .uzay ? UzayPal.vt(side * 0.45) : .pixel(side * 0.3)))
                    .foregroundColor(look == .os ? OSPal.ink : (look == .uzay ? UzayPal.bright : Pal.yellow))
            }
        case "profil":
            AvatarView(icon: item.key, frame: nil, unit: side / 24, look: look)
        case "cerceve":
            AvatarView(icon: ShopChoice.currentKey("profil"), frame: item.none ? nil : item.key, unit: side / 24, look: look)
        case "unvan":
            if item.none {
                icon("crown")
            } else {
                TitleTag(key: item.key, look: look)
                    .minimumScaleFactor(0.5)
                    .frame(width: side)
            }
        case "bayrak":
            if item.none {
                icon("flag")
            } else {
                FlagView(key: item.key, unit: side / 18, look: look)
            }
        case "paylasim":
            polaroid
        case "cikartma":
            StickerView(id: item.key + "-0", unit: side / 20)
        default:
            if item.slot == "duvar" {
                wallpaper
            } else {
                cursor
            }
        }
    }

    private func icon(_ name: String) -> some View {
        let sprite = Sprite.shopIcon(name, os: look == .os)
        return PixelArt(sprite: look == .uzay ? sprite.phosphor() : sprite, unit: 2)
    }

    private var polaroid: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(item.none ? Color.clear : Color(rgb: 0xfbf8f0))
                .frame(width: side * 0.74, height: side * 0.88)
                .overlay(Rectangle().strokeBorder(look == .uzay ? UzayPal.dim : Color.gray.opacity(0.6), lineWidth: 1))
            Rectangle()
                .fill(look == .uzay ? UzayPal.fill2 : Color(rgb: 0x1b1b30))
                .frame(width: side * 0.62, height: side * 0.56)
                .padding(.top, item.none ? side * 0.16 : side * 0.06)
        }
        .frame(width: side, height: side)
    }

    private var wallpaper: some View {
        Image("Duvar-" + item.key)
            .resizable(resizingMode: .tile)
            .interpolation(.none)
            .frame(width: side, height: side)
            .overlay(Rectangle().strokeBorder(OSPal.ink, lineWidth: 1))
    }

    private var cursor: some View {
        let s = OSCursorChoice.sprite(item.id)
        return ZStack(alignment: .topLeading) {
            PixelArt(sprite: s.shadow, unit: 2)
                .offset(x: 3, y: 3)
            PixelArt(sprite: s.cursor, unit: 2)
        }
        .frame(width: side, height: side)
    }
}

extension DigitStyle {
    static func style(_ id: String) -> DigitStyle? {
        switch id {
        case "rakam.nokta": return .nokta
        case "rakam.blok": return .blok
        case "rakam.vektor": return .vektor
        default: return nil
        }
    }
}

/// Chronie OS imleci
enum OSCursorChoice {
    static func sprite(_ id: String) -> (cursor: Sprite, shadow: Sprite) {
        switch id {
        case "imlec.kalem": return (ShopArt.cursorPencil, ShopArt.cursorPencilShadow)
        case "imlec.el": return (ShopArt.cursorHand, ShopArt.cursorHandShadow)
        default: return (.osCursor, .osCursorShadow)
        }
    }
}
