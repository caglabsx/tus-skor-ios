// Bu dosya tools/make_uzay_art.py ile üretilir; elle değiştirmeyin.

import CoreGraphics

/// UZAY kokpitinin bölgeleri: 393x852 noktalık tuvalde (iPhone 14 Pro boyu).
enum UzayLayout {
    static let canvas = CGSize(width: 393, height: 852)
    /// Pencere camı (UzayDurakNN ve UzayCamMaske bu kutuya çizilir)
    static let glass = CGRect(x: 7.3, y: 276.3, width: 378.0, height: 152.3)
    /// Sekme düğmelerinin dokunma alanları
    static let tabs: [CGRect] = [CGRect(x: 11.2, y: 117.3, width: 79.7, height: 95.5), CGRect(x: 90.9, y: 117.3, width: 69.9, height: 95.5), CGRect(x: 160.8, y: 117.3, width: 71.1, height: 95.5), CGRect(x: 231.9, y: 117.3, width: 69.7, height: 95.5), CGRect(x: 301.6, y: 117.3, width: 80.6, height: 95.5)]
    /// Işıklı sekme resimlerinin (UzaySekmeN) kutuları
    static let tabLights: [CGRect] = [CGRect(x: 4.0, y: 105.7, width: 92.7, height: 118.7), CGRect(x: 83.7, y: 105.7, width: 83.0, height: 118.7), CGRect(x: 153.7, y: 105.7, width: 84.0, height: 118.7), CGRect(x: 224.7, y: 105.7, width: 82.7, height: 118.7), CGRect(x: 294.3, y: 105.7, width: 93.3, height: 118.7)]
    static let readLeft = CGRect(x: 67.1, y: 235.4, width: 104.6, height: 19.5)
    static let readRight = CGRect(x: 210.7, y: 235.4, width: 87.1, height: 19.5)
    static let astronaut = CGRect(x: 297.0, y: 222.5, width: 35.8, height: 44.4)
    static let crt = CGRect(x: 103.5, y: 357.8, width: 178.9, height: 122.1)
    static let leverPlate = CGRect(x: 104.9, y: 579.1, width: 146.2, height: 39.6)
    static let lever = CGRect(x: 46.1, y: 526.3, width: 111.8, height: 166.3)
    static let endPlate = CGRect(x: 192.3, y: 687.7, width: 77.4, height: 45.9)
    static let endButton = CGRect(x: 262.6, y: 583.7, width: 129.0, height: 179.2)
    static let monitor = CGRect(x: 60.5, y: 282.7, width: 272.3, height: 361.2)
    static let monitorGlass = CGRect(x: 46.1, y: 271.2, width: 301.0, height: 385.6)
}
