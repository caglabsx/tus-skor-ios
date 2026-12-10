# Chronie

TUS'a hazırlananlar için piksel sanatlı çalışma kronometresi (iOS).

## Nasıl derleniyor?

Mac gerekmez. `main` dalına her gönderimde GitHub Actions'taki Mac makinesi:

1. `project.yml` dosyasından Xcode projesini oluşturur (XcodeGen),
2. sertifika ve profilleri hazırlar (fastlane match; şifreli olarak `certs` dalında durur),
3. uygulamayı derleyip TestFlight'a yükler.

Gerekli GitHub secret'ları: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (App Store Connect API anahtarı).

## Klasörler

- `App/` uygulama ekranları
- `Widget/` kilit ekranı ve Dynamic Island (Live Activity)
- `Shared/` ikisinin ortak kodu (veri, kronometre, piksel çizimler)
- `Resources/` yazı tipleri ve gizlilik bildirimi
- `tools/` yazı tipi, çizim ve simge üreten Python betikleri

Yazı tipi: Press Start 2P (SIL Open Font License 1.1), "Chronie Pixel" adıyla değiştirilmiş kopya.
