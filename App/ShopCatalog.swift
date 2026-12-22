import SwiftUI

/// Dükkândaki temalar ve bölümler
enum ShopCatalog {
    static let themeOS = "tema.os"
    static let themeUzay = UzayJourney.shopID

    struct Theme: Identifiable {
        /// AppTheme adı ("arcade", "os", "uzay")
        let theme: String
        /// Dükkândaki kimliği; nil ise ücretsiz
        let shopID: String?
        /// ARCADE yazısı
        let name: String
        /// CHRONIE OS yazısı
        let osName: String
        let price: Int
        let info: String
        /// Önizleme resmi (Assets)
        let image: String
        /// Henüz satılmıyor (YAKINDA)
        let soon: Bool

        var id: String { theme }
    }

    static let themes: [Theme] = [
        Theme(theme: "arcade", shopID: nil, name: "ARCADE", osName: "Arcade", price: 0,
              info: "İlk tema: siyah ekran, sarı ve kırmızı yazılar.", image: "TemaArcade", soon: false),
        Theme(theme: "os", shopID: themeOS, name: "CHRONIE OS", osName: "Chronie OS", price: 300,
              info: "Krem pencereli 90'lar masaüstü.", image: "TemaOS", soon: false),
        Theme(theme: "uzay", shopID: themeUzay, name: "UZAY", osName: "Uzay", price: 500,
              info: "Uzay gemisi kokpiti. Çalıştıkça gemi yeni duraklara gider.", image: "TemaUzay", soon: false),
    ]

    static func theme(shopID: String) -> Theme? {
        themes.first { $0.shopID == shopID }
    }

    struct Category: Identifiable {
        let id: String
        /// Simge adı (Sprite.shopArcade / Sprite.shopOS)
        let icon: String
        let name: String
        let osName: String
        /// Fiyat yazısı: "150", "300+"
        let price: String
        /// Ücretsiz olanlar dahil ürün sayısı
        let total: Int
        /// Bu sürümde açık mı (değilse YAKINDA)
        let open: Bool
    }

    static let categories: [Category] = [
        Category(id: "temalar", icon: "monitor", name: "TEMALAR", osName: "Temalar", price: "300+", total: 3, open: true),
        Category(id: "simge", icon: "tile", name: "UYGULAMA SİMGELERİ", osName: "Uygulama simgeleri", price: "200",
                 total: ShopItems.total("simge"), open: true),
        Category(id: "profil", icon: "person", name: "PROFİL SİMGELERİ", osName: "Profil simgeleri", price: "30",
                 total: ShopItems.total("profil"), open: true),
        Category(id: "cerceve", icon: "frame", name: "PROFİL ÇERÇEVELERİ", osName: "Profil çerçeveleri", price: "60",
                 total: ShopItems.total("cerceve"), open: true),
        Category(id: "unvan", icon: "crown", name: "GRUP UNVANLARI", osName: "Grup unvanları", price: "40",
                 total: ShopItems.total("unvan"), open: true),
        Category(id: "osEkleri", icon: "star", name: "OS DUVAR KÂĞITLARI", osName: "Chronie OS duvar kâğıtları", price: "0",
                 total: ShopItems.total("osEkleri"), open: true),
    ]

    static func category(_ id: String) -> Category? {
        categories.first { $0.id == id }
    }

    /// Bölümde sahip olunanlar (ücretsizler dahil)
    @MainActor
    static func ownedCount(_ cat: Category, engine: StopwatchEngine) -> Int {
        switch cat.id {
        case "temalar":
            return themes.filter { t in t.shopID.map { engine.owns($0) } ?? true }.count
        default:
            return ShopItems.items(cat.id).filter { !$0.none && ($0.free || engine.owns($0.id)) }.count
        }
    }

    /// Geri kilitlenme penceresi için: "Chronie OS teması"
    static func spoken(_ id: String) -> String {
        if let t = theme(shopID: id) {
            return "\(t.osName) teması"
        }
        if let it = ShopItems.item(id) {
            return it.osName
        }
        return id
    }
}

/// Dükkân yazıları
enum ShopText {
    /// "16 SAAT DAHA" (ARCADE) ve "16 saat daha" (CHRONIE OS)
    static func needed(_ points: Int, os: Bool) -> String {
        let n = max(0, points)
        let hours = n / 10
        let minutes = (n % 10) * 6
        var s: String
        if minutes == 0 {
            s = "\(hours) saat"
        } else if hours == 0 {
            s = "\(minutes) dk"
        } else {
            s = "\(hours) sa \(minutes) dk"
        }
        s += " daha"
        return os ? s : s.uppercased(with: Locale(identifier: "tr_TR"))
    }

    /// Puan eksiye düşünce geri kilitlenenler
    static func relocked(_ lost: [ShopPurchase]) -> String {
        let names = lost.map { ShopCatalog.spoken($0.id) }
        if names.count == 1 {
            return "Puanın eksiye düştüğü için en son aldığın \(names[0]) geri kilitlendi. Puanın yetince yeniden alabilirsin."
        }
        return "Puanın eksiye düştüğü için en son aldıkların geri kilitlendi: \(names.joined(separator: ", ")). "
            + "Puanın yetince yeniden alabilirsin."
    }

    /// SIFIRLA penceresi: elle eklenen sürelerden gidecek puan ve geri kilitlenecekler
    static func resetLoss(_ lost: Int, _ relock: [ShopPurchase]) -> String {
        var s = lost > 0 ? "Elle eklediğin sürelerden gelen \(lost) puan silinir." : ""
        if let w = willRelock(relock) {
            s += (s.isEmpty ? "" : " ") + w
        }
        return s
    }

    /// Kaldırılan ürünlerin ve fiyatı düşenlerin iadesi
    static func refunded(_ gone: [ShopPurchase]) -> String {
        let total = gone.reduce(0) { $0 + $1.p }
        return "Bu sürümde ödül dükkânı yenilendi: bazı ürünler kaldırıldı (ortam sesleri, ses paketleri, rakam "
            + "stilleri, bayraklar, polaroid, çıkartmalar, imleçler, iki çerçeve), bazılarının fiyatı düştü, OS duvar "
            + "kâğıtları Chronie OS'la bedava oldu. Aradaki \(total) puan hesabına geri yüklendi."
    }

    /// 1.3'e geçişte rozet puanı ve yeni puan kuralı
    static func badgeGift(count: Int, points: Int) -> String {
        "Artık rozetler de puan kazandırıyor: bronz 10, gümüş 25, altın 50, elmas 100; bir grubu bitirince +50. "
            + "Kazandığın \(count) rozet için \(points) puan hesabına eklendi.\n\n"
            + "Yeni puan kuralı: günün ilk 3 saati saat başı 10, 3-5. saat 15, 5-7. saat 20, 7. saatten sonra "
            + "50 puan. 10 saate ulaşırsan +100!"
    }

    /// Silme, sıfırlama ya da yedek yüklemeden önceki uyarı
    static func willRelock(_ lost: [ShopPurchase]) -> String? {
        guard !lost.isEmpty else { return nil }
        let names = lost.map { ShopCatalog.spoken($0.id) }.joined(separator: ", ")
        return "Puanın eksiye düşeceği için \(names) geri kilitlenir."
    }
}

extension Sprite {
    static func shopIcon(_ name: String, os: Bool) -> Sprite {
        let table = os ? Sprite.shopOS : Sprite.shopArcade
        return table[name] ?? table["monitor"] ?? .shopCheck
    }
}

/// PUAN NASIL KAZANILIR yazıları (üç temada aynı)
enum PointRules {
    static let lines: [(String, String)] = [
        ("İLK 3 SAAT", "SAATİ 10"),
        ("3-5. SAAT", "SAATİ 15"),
        ("5-7. SAAT", "SAATİ 20"),
        ("7. SAATTEN SONRA", "SAATİ 50"),
        ("10 SAATE ULAŞ", "+100"),
        ("ROZETLER", "10-100"),
        ("BİR GRUBU BİTİR", "+50"),
    ]

    static let spoken = "Puan nasıl kazanılır: günün ilk 3 saati saat başı 10 puan, 3 ile 5. saat arası 15, "
        + "5 ile 7. saat arası 20, 7. saatten sonra 50 puan. 10 saate ulaşırsan 100 puan bonus. "
        + "Rozetler kademesine göre 10 ile 100 puan, bir rozet grubunu bitirmek 50 puan."
}
