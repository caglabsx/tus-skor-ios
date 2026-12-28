# Chronie: yapay zekâ yardımcıları için kurallar

Bu dosya Codex gibi kodlama yardımcılarının bu depoda nasıl çalışacağını anlatır. İnsanlar için ayrıntılı
rehber Çağlar'da; buradaki kurallar onunla aynıdır.

## Proje

- Chronie: sınava çalışanlar için ücretsiz bir çalışma kronometresi (iOS). Uygulamanın bütün yazıları Türkçe.
- SwiftUI, iOS 17, Swift 5. Xcode projesi XcodeGen ile `project.yml`'den üretilir; depoda `.xcodeproj` yok.
- Klasörler:
  - `App/`: uygulama ekranları
  - `Shared/`: uygulama ile widget'ın ortak kodu (veri modeli `StudyData.swift`, kronometre `StopwatchEngine.swift`)
  - `Widget/`: kilit ekranı canlı etkinliği (Live Activity)
  - `Watch/`: Apple Watch uygulaması (süre ve START / PAUSE tuşu; telefonla `App/WatchBridge.swift` üzerinden konuşur)
- Üç tema var ve her ekran her temada ayrı yazılı:
  - **Arcade:** çoğunlukla ön eksiz dosyalar (`StopwatchScreen.swift`, `CalendarScreen.swift` …)
  - **Chronie OS:** `ChronieOS*.swift` ve `OS*.swift`
  - **Uzay:** `Uzay*.swift`

## Derleme

- Bu ortamda uygulama derlenemez ve çalıştırılamaz (Mac gerekiyor). Derleme yalnızca GitHub Actions'ta
  (gerekirse Codemagic'te) yapılır ve sonucu yarım saat sonra görülür. Bu yüzden:
  - Derlenebilir, eksiksiz kod yaz; var olmayan bir API'yi uydurma.
  - Yeni bir tür (struct, enum, class, protocol) eklemeden önce aynı adın projede olup olmadığını ara
    (`grep -rn "struct Ad\b\|enum Ad\b\|class Ad\b" App Shared Widget`). Aynı ad derlemeyi bozar.
  - Görünümler ana iş parçacığında (MainActor) çalışır; eşzamanlılık uyarılarına dikkat et.
- Değişiklikleri küçük tut: bir Pull Request = tek konu.

## Dallar

- `main` ve `guncelleme-*` dalları kilitli; onlara yalnızca Çağlar yazar. Kendi dalında çalış ve Pull Request aç.

## Dokunulmayacak dosyalar

Gerekirse önce Çağlar'a sorulur:

- `project.yml` içindeki sürüm numarası (`MARKETING_VERSION`) ve paket kimliği (bundle id)
- `.github/` (derleme ve otomasyon), `fastlane/` (imzalama, mağaza metinleri, ekran görüntüleri), `codemagic.yaml`
- `cloudkit/` (CloudKit şeması), `site/` (gizlilik sayfası)

## Temalar

1. Bir yenilik yayına girmeden önce üç temada da olmalı. Çalışırken önce tek temada (Arcade) yapılıp denenebilir.
2. Diğer temalara uyarlanmadıysa Pull Request açıklamasına "OS ve Uzay'a uyarlanmadı" yazılır.
3. Sadece bir temaya özgü süsler (o temanın görünüşü, efektleri) tek temada kalabilir.
4. Var olan temaların görünüşü Çağlar'a sorulmadan değiştirilmez.

## Kullanıcı verisi

- Kayıtlı veriler güncellemeden sonra da açılabilmeli. `StudyData` ve kayıtlı diğer yapılara eklenen yeni
  alanlar isteğe bağlı olur ve varsayılan değer alır; eski kayıtlar sorunsuz çözülmeli (decode).
- Var olan alanların adı ya da anlamı değiştirilmez.

## Gizli bilgiler

- Hiçbir anahtar, şifre ya da token koda, kayıtlara ya da Pull Request'e yazılmaz. Derleme anahtarları
  GitHub'daki korumalı kasalarda durur; kod onlara ihtiyaç duymaz.

## Pull Request açıklaması

- Ne değişti
- Hangi temalarda yapıldı (Arcade / Chronie OS / Uzay)
- TestFlight'ta denendi mi (derleme numarası)
