import SwiftUI
import UIKit

// Dükkân ürünleri: uygulama simgeleri, profil simgeleri, profil çerçeveleri, grup unvanları ve Chronie OS duvar kâğıtları.
// 1.3'te kalkanlar (ortam sesleri, ses paketleri, rakam stilleri, bayraklar, polaroid, çıkartmalar, imleçler, iki çerçeve)
// ShopMath.retired'da; alınmışsa puanı iade edilir.

/// Dükkândaki bir ürün (temalar ShopCatalog.themes'te)
struct ShopItem: Identifiable {
    /// "profil.baykus", "duvar.deniz"...; noktadan sonrası çizimin adı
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
    /// Seçildiği yer ("profil", "duvar"...); nil ise seçilmez
    let slot: String?
    /// "Yok" seçeneği (ÇERÇEVESİZ, UNVANSIZ): bölümün ürün sayısına girmez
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

    static let simge: [ShopItem] = [
        item("simge.klasik", "simge", "KLASİK", "Klasik", 0, "Chronie'nin ilk simgesi."),
        item("simge.arcade", "simge", "ARCADE", "Arcade", 0, "Altın kronometre."),
        item("simge.os", "simge", "CHRONIE OS", "Chronie OS", 0, "Chronie OS temasıyla gelir."),
        item("simge.uzay", "simge", "UZAY", "Uzay", 0, "Uzay temasıyla gelir."),
    ]

    static let profil: [ShopItem] = {
        let list: [(String, String, String)] = [
            ("oyuncu", "OYUNCU", "Oyuncu"), ("baykus", "BAYKUŞ", "Baykuş"), ("astronot", "ASTRONOT", "Astronot"),
            ("robot", "ROBOT", "Robot"), ("tilki", "TİLKİ", "Tilki"), ("beyin", "BEYİN", "Beyin"), ("kedi", "KEDİ", "Kedi"),
            ("panda", "PANDA", "Panda"), ("penguen", "PENGUEN", "Penguen"), ("kurbaga", "KURBAĞA", "Kurbağa"),
            ("uzayli", "UZAYLI", "Uzaylı"), ("hayalet", "HAYALET", "Hayalet"), ("ejderha", "EJDERHA", "Ejderha"),
            ("sovalye", "ŞÖVALYE", "Şövalye"), ("ayi", "AYI", "Ayı"), ("kaplumbaga", "KAPLUMBAĞA", "Kaplumbağa"),
            // 1.3
            ("kopek", "KÖPEK", "Köpek"), ("ahtapot", "AHTAPOT", "Ahtapot"), ("kahve", "KAHVE", "Kahve"),
            ("kitap", "KİTAP", "Kitap"), ("mantar", "MANTAR", "Mantar"), ("ordek", "ÖRDEK", "Ördek"),
            ("kalp", "KALP", "Kalp"),
        ]
        return list.map { (k, n, o) -> ShopItem in
            ShopItems.item("profil." + k, "profil", n, o, k == "oyuncu" ? 0 : 30, "Gruplarda adının yanında görünür.")
        }
    }()

    static let cerceve: [ShopItem] = {
        let list: [(String, String, String)] = [
            ("altin", "ALTIN", "Altın"), ("defne", "DEFNE", "Defne"), ("gokkusagi", "GÖKKUŞAĞI", "Gökkuşağı"),
            ("yildizli", "YILDIZLI", "Yıldızlı"), ("cicekli", "ÇİÇEKLİ", "Çiçekli"), ("kalpli", "KALPLİ", "Kalpli"),
            ("neon", "NEON", "Neon"), ("seker", "ŞEKER", "Şeker"), ("stetoskop", "STETOSKOP", "Stetoskop"),
            // 1.3
            ("ekg", "EKG", "EKG"), ("bulut", "BULUT", "Bulut"), ("buz", "BUZ", "Buz"), ("kahve", "KAHVE", "Kahve"),
        ]
        return [ShopItems.item("cerceve.yok", "cerceve", "ÇERÇEVESİZ", "Çerçevesiz", 0, "Profil simgen çerçevesiz görünür.",
                     none: true)]
            + list.map { (k, n, o) -> ShopItem in ShopItems.item("cerceve." + k, "cerceve", n, o, 60, "Profil simgenin etrafında.") }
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
        // 1.4
        ("hedef-avcisi", "HEDEF AVCISI", "Hedef avcısı", "Hedefini hiç kaçırmayanlar için.", 0xb8f04a, 0x1c2a02),
        ("mola-dusmani", "MOLA DÜŞMANI", "Mola düşmanı", "Molayı kısa tutanlar için.", 0x5ad8ff, 0x032631),
        ("sessiz-firtina", "SESSİZ FIRTINA", "Sessiz fırtına", "Sessizce çok çalışanlar için.", 0x8a9bff, 0x0d1240),
        ("plan-ustasi", "PLAN USTASI", "Plan ustası", "Her günü planlayanlar için.", 0xf6c26b, 0x3a2504),
        ("gece-nobetcisi", "GECE NÖBETÇİSİ", "Gece nöbetçisi", "Geceyi masada geçirenler için.", 0x3c4a8c, 0xe8ecff),
    ]

    /// KAZANILAN UNVANLAR (1.4): satın alınamaz, başarıyla açılır; gruplarda siyah zeminde altın yazıyla görünür
    static let earnedTitles: [(key: String, name: String, osName: String, info: String, fill: UInt32, ink: UInt32)] = [
        ("k-rekortmen", "REKORTMEN", "Rekortmen", "Bir günde 10 saat çalış.", 0x12121f, 0xffd400),
        ("k-bin-saat", "1000 SAAT KULÜBÜ", "1000 saat kulübü", "Toplam 1000 saate ulaş.", 0x12121f, 0xffd400),
        ("k-hedef-makinesi", "HEDEF MAKİNESİ", "Hedef makinesi", "Günlük hedefini 30 gün tuttur (hedef en az 2 saat).", 0x12121f, 0xffd400),
        ("k-takim-kaptani", "TAKIM KAPTANI", "Takım kaptanı", "Grubunla 5 hafta takım hedefini tuttur.", 0x12121f, 0xffd400),
        ("k-tur-ustasi", "TUR USTASI", "Tur ustası", "BİTİRDİKLERİM'deki bütün derslerde 1. turu bitir.", 0x12121f, 0xffd400),
        ("k-elmas", "ELMAS", "Elmas", "Herhangi bir rozetin elmas kademesini kazan.", 0x12121f, 0x8ef6ff),
        // 1.4 (2. parti)
        ("k-caylak", "ÇAYLAK", "Çaylak", "Toplam 50 saate ulaş.", 0x12121f, 0xffd400),
        ("k-250-saat", "250 SAAT KULÜBÜ", "250 saat kulübü", "Toplam 250 saate ulaş.", 0x12121f, 0xffd400),
        ("k-500-saat", "500 SAAT KULÜBÜ", "500 saat kulübü", "Toplam 500 saate ulaş.", 0x12121f, 0xffd400),
        ("k-efsane", "EFSANE", "Efsane", "Bir günde 12 saat çalış.", 0x12121f, 0xffd400),
        ("k-hafta-canavari", "HAFTANIN CANAVARI", "Haftanın canavarı", "Bir haftada (pazartesi-pazar) 50 saat çalış.",
         0x12121f, 0xffd400),
        ("k-ayin-oyuncusu", "AYIN OYUNCUSU", "Ayın oyuncusu", "Bir ayda 200 saat çalış.", 0x12121f, 0xffd400),
        ("k-safak-bekcisi", "ŞAFAK BEKÇİSİ", "Şafak bekçisi", "20 farklı gün kronometreyi 07:00'den önce başlat.",
         0x12121f, 0xffd400),
        ("k-ay-isigi", "AY IŞIĞI", "Ay ışığı", "20 farklı gün gece 00:00'dan sonra en az 30 dakika çalış.",
         0x12121f, 0xffd400),
        ("k-demir-irade", "DEMİR İRADE", "Demir irade", "30 gün üst üste her gün en az 3 saat çalış.", 0x12121f, 0xffd400),
        ("k-hafta-sonu", "HAFTA SONU SAVAŞÇISI", "Hafta sonu savaşçısı",
         "8 hafta sonu cumartesi ve pazar ikisinde de 4'er saat çalış.", 0x12121f, 0xffd400),
        ("k-altin-seri", "ALTIN SERİ", "Altın seri", "Günlük hedefini 60 gün tuttur (hedef en az 2 saat).",
         0x12121f, 0xffd400),
        ("k-tek-nefes", "TEK NEFES", "Tek nefes", "Kronometreyi hiç durdurmadan tek seferde 3 saat çalış.",
         0x12121f, 0xffd400),
        ("k-sampiyon", "ŞAMPİYON", "Şampiyon", "Grubunda 3 hafta birinci ol.", 0x12121f, 0xffd400),
        ("k-gunun-yildizi", "GÜNÜN YILDIZI", "Günün yıldızı", "Grubunda 10 kez günün birincisi ol.", 0x12121f, 0xffd400),
        ("k-duello-krali", "DÜELLO KRALI", "Düello kralı", "10 düello kazan.", 0x12121f, 0xffd400),
        ("k-koleksiyoncu", "KOLEKSİYONCU", "Koleksiyoncu", "25 rozet kazan.", 0x12121f, 0xffd400),
    ]

    static let unvan: [ShopItem] = [
        item("unvan.yok", "unvan", "UNVANSIZ", "Unvansız", 0, "Adının altında unvan görünmez.", none: true),
    ] + titles.map { t -> ShopItem in ShopItems.item("unvan." + t.key, "unvan", t.name, t.osName, 40, t.info) }

    static let osEkleri: [ShopItem] = {
        let walls: [(String, String, String)] = [
            ("krem", "KREM", "Krem"), ("deniz", "DENİZ", "Deniz"), ("bulutlar", "BULUTLAR", "Bulutlar"),
            ("gece", "GECE", "Gece"), ("tugla", "TUĞLA", "Tuğla"), ("defter", "DEFTER", "Defter"), ("dama", "DAMA", "Dama"),
            ("papatya", "PAPATYA", "Papatya"), ("ahsap", "AHŞAP", "Ahşap"),
        ]
        return walls.map { (k, n, o) -> ShopItem in
            ShopItems.item("duvar." + k, "osEkleri", n, o, 0, "Duvar kâğıdı; Chronie OS'la bedava.", slot: "duvar")
        }
    }()

    static let all: [ShopItem] = [simge, profil, cerceve, unvan, osEkleri]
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
        return titles.first { $0.key == key } ?? earnedTitles.first { $0.key == key }
    }
}

// MARK: Seçimler

/// Seçili ürünler (bu telefonda). Alınmamış ya da geri kilitlenmiş ürün seçiliyse ücretsiz olan sayılır.
enum ShopChoice {
    static func key(_ slot: String) -> String {
        "secim." + slot
    }

    static func usable(_ item: ShopItem) -> Bool {
        // Uygulama simgeleri temalarıyla gelir (1.3)
        if let theme = AppIconChoice.theme(item.id) {
            return ShopMirror.owns(theme)
        }
        return item.free || ShopMirror.owns(item.id)
    }

    /// Seçili ürünün kimliği
    static func current(_ slot: String) -> String {
        // Kazanılan unvan seçiliyse (hâlâ kazanılmış sayılıyorsa)
        if slot == "unvan", let id = UserDefaults.standard.string(forKey: key(slot)), id.hasPrefix("unvan.k-"),
           EarnedTitles.cached.contains(String(id.dropFirst(6))) {
            return id
        }
        let list = ShopItems.all.filter { $0.slot == slot }
        if let id = UserDefaults.standard.string(forKey: key(slot)), let it = list.first(where: { $0.id == id }), usable(it) {
            return id
        }
        return list.first { $0.free }?.id ?? ""
    }

    /// Seçili ürünün adı ("baykus"); "yok" seçiliyse nil
    static func currentKey(_ slot: String) -> String? {
        let id = current(slot)
        if id.hasPrefix("unvan.k-") {
            return String(id.dropFirst(6))
        }
        guard let it = ShopItems.item(id), !it.none else { return nil }
        return it.key
    }

    static func select(_ id: String) {
        guard let it = ShopItems.item(id), let slot = it.slot else { return }
        UserDefaults.standard.set(id, forKey: key(slot))
    }

}

/// Ürün seçilince yapılacaklar (uygulama simgesi, gruplar)
@MainActor
enum ShopEffects {
    /// KULLAN
    static func use(_ item: ShopItem) {
        ShopChoice.select(item.id)
        switch item.slot {
        case "simge":
            AppIconChoice.apply(item.id)
        case "profil", "cerceve", "unvan":
            Task { @MainActor in
                await GroupSync.shared.pushMine()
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
        case "simge.arcade": return "AppIcon-Arcade"
        case "simge.os": return "AppIcon-OS"
        case "simge.uzay": return "AppIcon-Uzay"
        default: return nil
        }
    }

    /// Simgeyi getiren tema (yoksa herkese açık)
    nonisolated static func theme(_ id: String) -> String? {
        switch id {
        case "simge.os": return "tema.os"
        case "simge.uzay": return "tema.uzay"
        default: return nil
        }
    }

    static var currentID: String {
        switch UIApplication.shared.alternateIconName {
        case "AppIcon-Arcade": return "simge.arcade"
        case "AppIcon-OS": return "simge.os"
        case "AppIcon-Uzay": return "simge.uzay"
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
        let key = icon ?? "oyuncu"
        let av = ShopArt13.avatars[key] ?? ShopArt.avatars[key] ?? ShopArt.avatar_oyuncu
        let f = frame ?? ""
        let base = ShopArt13.frames[f] ?? ShopArt.frames[f] ?? Sprite(w: 24, h: 24, layers: [])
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
                    .overlay(Rectangle().strokeBorder(EarnedTitles.isEarnedKey(key) ? Color(rgb: t.ink) : .clear,
                                                      lineWidth: 1))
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
        case "simge":
            Image("Simge-" + item.key)
                .resizable()
                .interpolation(.medium)
                .frame(width: side * 0.9, height: side * 0.9)
                .clipShape(RoundedRectangle(cornerRadius: side * 0.2, style: .continuous))
                .saturation(look == .uzay ? 0.6 : 1)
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
        default:
            wallpaper
        }
    }

    private func icon(_ name: String) -> some View {
        let sprite = Sprite.shopIcon(name, os: look == .os)
        return PixelArt(sprite: look == .uzay ? sprite.phosphor() : sprite, unit: 2)
    }

    private var wallpaper: some View {
        Image("Duvar-" + item.key)
            .resizable(resizingMode: .tile)
            .interpolation(.none)
            .frame(width: side, height: side)
            .overlay(Rectangle().strokeBorder(OSPal.ink, lineWidth: 1))
    }
}
