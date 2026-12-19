import Photos
import SwiftUI
import UIKit

/// Paylaşım görseli: siyah zemin, piksel yıldızlar ve ortada büyük süre; başka yazı yok.
/// Tasarım 540x540; net görünsün diye 2 katı (1080x1080) çizilir.
struct ShareCard: View {
    typealias Star = (x: CGFloat, y: CGFloat, size: CGFloat, rgb: UInt32)

    static let dayStars: [Star] = [
        (40, 60, 3, 0xffffff), (130, 110, 2, 0x8c8ca8), (470, 70, 3, 0xffd400), (400, 150, 2, 0xffffff),
        (70, 200, 2, 0x23d5ff), (500, 190, 3, 0xffffff), (30, 330, 2, 0x8c8ca8), (450, 360, 2, 0xff3b3b),
        (110, 420, 3, 0xffffff), (300, 470, 2, 0x8c8ca8), (250, 40, 2, 0xffffff), (200, 400, 2, 0x23d5ff),
        (380, 440, 3, 0xffffff), (500, 480, 2, 0x8c8ca8), (160, 500, 2, 0xffffff), (20, 500, 3, 0xffd400),
    ]

    static let weekStars: [Star] = [
        (50, 70, 3, 0xffffff), (140, 120, 2, 0x8c8ca8), (480, 60, 3, 0x23d5ff), (410, 160, 2, 0xffffff),
        (60, 210, 2, 0xffd400), (505, 200, 3, 0xffffff), (25, 340, 2, 0x8c8ca8), (460, 370, 2, 0xff3b3b),
        (120, 430, 3, 0xffffff), (290, 480, 2, 0x8c8ca8), (240, 50, 2, 0xffffff), (190, 410, 2, 0x23d5ff),
        (370, 450, 3, 0xffffff), (495, 490, 2, 0x8c8ca8), (150, 505, 2, 0xffffff), (30, 495, 3, 0xffd400),
    ]

    let time: String
    let stars: [Star]

    var body: some View {
        ZStack {
            Color.black
            ForEach(0..<stars.count, id: \.self) { i in
                let s = stars[i]
                Rectangle()
                    .fill(Color(rgb: s.rgb))
                    .frame(width: s.size, height: s.size)
                    .position(x: s.x + s.size / 2, y: s.y + s.size / 2)
            }
            ShadowText(text: time, size: 52, color: Pal.yellow, shadow: Pal.red, offset: 5)
            ScanLines()
                .fill(Color.white.opacity(0.035))
        }
        .frame(width: 540, height: 540)
    }

    /// PNG olarak (piksel kenarları bulanıklaşmasın)
    @MainActor
    static func png(seconds: Int, week: Bool) -> Data? {
        let card = ShareCard(time: TimeText.hms(seconds), stars: week ? weekStars : dayStars)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 2
        return renderer.uiImage?.pngData()
    }
}

/// Fotoğraflar'a yalnızca ekleme izni ister; Chronie fotoğrafları göremez.
enum PhotoSaver {
    enum Outcome {
        case saved, denied, failed
    }

    static func save(png original: Data) async -> Outcome {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        // Dükkândan alınan POLAROİD çerçeve
        let png = await PolaroidFrame.prepare(original)
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}

/// FOTOĞRAFLARA KAYDET düğmesi (gün sayfası ve haftalık özet)
struct SaveToPhotosButton: View {
    /// Görseldeki süre (saniye)
    let seconds: Int
    let week: Bool
    let onDialog: (AppDialog) -> Void
    @State var busy = false

    var body: some View {
        Button(action: save) {
            HStack(spacing: 10) {
                PixelArt(sprite: .saveDown, unit: 2, tint: Color(rgb: 0x2a1f00))
                Text(busy ? "KAYDEDİLİYOR" : "FOTOĞRAFLARA KAYDET")
            }
        }
        .buttonStyle(PillButtonStyle(kind: .primary))
        .disabled(busy)
        .accessibilityLabel("Fotoğraflara kaydet")
    }

    private func save() {
        guard let png = ShareCard.png(seconds: seconds, week: week) else {
            onDialog(.notice("KAYDEDİLEMEDİ", "Görsel hazırlanamadı. Bir daha dene."))
            return
        }
        busy = true
        Task { @MainActor in
            let outcome = await PhotoSaver.save(png: png)
            busy = false
            switch outcome {
            case .saved:
                Feedback.shared.notify(.success)
                onDialog(.notice("KAYDEDİLDİ", "Görsel Fotoğraflar'a eklendi."))
            case .denied:
                onDialog(.notice("İZİN GEREKLİ",
                                 "Görseli kaydetmek için iPhone Ayarları > Chronie > Fotoğraflar'dan izin ver."))
            case .failed:
                onDialog(.notice("KAYDEDİLEMEDİ", "Görsel kaydedilemedi. Bir daha dene."))
            }
        }
    }
}
