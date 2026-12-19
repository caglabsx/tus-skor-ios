import AVFoundation
import UIKit

/// Ayarlar'daki anahtarların UserDefaults adları (ikisi de başta açık)
enum SettingsKey {
    static let sound = "ayar.ses"
    static let haptics = "ayar.titresim"
    /// Görünüm teması (ARCADE ya da CHRONIE OS)
    static let theme = "ayar.tema"
    /// CHRONIE OS fare imleci (başta açık)
    static let cursor = "ayar.imlec"
    /// KİLİT EKRANINDA GÖSTER (başta açık)
    static let lockScreen = LiveActivitySetting.key
    /// SABAH HATIRLATMASI (başta açık; iPhone'un bildirim izni ayrıca gerekir)
    static let reminder = "ayar.sabahHatirlatmasi"
    /// ORTAM SESİ: kronometre çalışırken seçili ortam sesi çalar (başta kapalı)
    static let ambient = "ayar.ortamSesi"
}

/// Ses ve titreşim. Ayarlar'daki SES / TİTREŞİM anahtarlarına uyar.
/// Sesler telefonun sessiz anahtarına uyar ve arkada çalan müziği durdurmaz.
/// CHRONIE OS temasında aynı olaylar yumuşak masaüstü seslerini (os_ ile başlayan dosyalar), UZAY temasında
/// kokpit seslerini (uzay_ ile başlayan dosyalar, tools/make_uzay_sounds.py) çalar.
@MainActor
final class Feedback {
    static let shared = Feedback()

    /// Resources/Sounds altındaki dosyalar: ARCADE için tools/make_sounds.py,
    /// CHRONIE OS için tools/make_os_sounds.py üretir ("os_" + ad).
    enum Sound: String {
        case baslat, mola, stop, rekor, rozet, devam
    }

    enum Event {
        case start, pause, stop, highScore, badge, continueAsk
    }

    /// Dosya adına göre (iki temanın sesleri ayrı)
    private var players: [String: AVAudioPlayer] = [:]
    private var sessionReady = false

    var soundOn: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.sound) as? Bool ?? true
    }

    var hapticsOn: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.haptics) as? Bool ?? true
    }

    func fire(_ event: Event) {
        switch event {
        case .start:
            play(.baslat)
            tap()
        case .pause:
            play(.mola)
            tap()
        case .stop:
            play(.stop)
            tap()
        case .highScore:
            play(.rekor)
            notify(.success)
        case .badge:
            play(.rozet)
            notify(.success)
        case .continueAsk:
            play(.devam)
            notify(.warning)
        }
    }

    func play(_ sound: Sound) {
        // Dükkândan alınan ses paketi temanın seslerinin yerine çalar
        if let pack = ShopChoice.soundPrefix {
            playFile(pack + sound.rawValue)
            return
        }
        let prefix: String
        switch AppTheme.current {
        case .os: prefix = "os_"
        case .uzay: prefix = "uzay_"
        case .arcade: prefix = ""
        }
        playFile(prefix + sound.rawValue)
    }

    /// Resources/Sounds altındaki bir dosyayı çalar (UZAY'ın ilk açılış sesi gibi)
    func playFile(_ file: String) {
        guard soundOn, let player = loadPlayer(file) else { return }
        for (other, p) in players where other != file && p.isPlaying {
            p.stop()   // üst üste binmesin: son ses çalar
        }
        player.currentTime = 0
        player.play()
    }

    /// Çalan sesi susturur (UZAY'ın ilk açılış gösterisi geçilince)
    func stopAll() {
        for p in players.values where p.isPlaying {
            p.stop()
        }
    }

    func tap() {
        guard hapticsOn else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.7)
    }

    func notify(_ kind: UINotificationFeedbackGenerator.FeedbackType) {
        guard hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(kind)
    }

    private func loadPlayer(_ file: String) -> AVAudioPlayer? {
        if !sessionReady {
            sessionReady = true
            // .ambient: sessiz anahtarına uyar, başka uygulamanın sesini kesmez (ortam sesi çalarken dokunulmaz)
            if !AmbientPlayer.shared.active {
                try? AVAudioSession.sharedInstance().setCategory(.ambient)
            }
        }
        if let p = players[file] {
            return p
        }
        guard let url = Bundle.main.url(forResource: file, withExtension: "wav"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.volume = 0.8
        p.prepareToPlay()
        players[file] = p
        return p
    }
}
