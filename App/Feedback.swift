import AVFoundation
import UIKit

/// Ayarlar'daki anahtarların UserDefaults adları (ikisi de başta açık)
enum SettingsKey {
    static let sound = "ayar.ses"
    static let haptics = "ayar.titresim"
    /// Görünüm teması (ARCADE ya da CHRONIE OS)
    static let theme = "ayar.tema"
}

/// Ses ve titreşim. Ayarlar'daki SES / TİTREŞİM anahtarlarına uyar.
/// Sesler telefonun sessiz anahtarına uyar ve arkada çalan müziği durdurmaz.
@MainActor
final class Feedback {
    static let shared = Feedback()

    /// Resources/Sounds altındaki dosyalar (tools/make_sounds.py üretir)
    enum Sound: String {
        case baslat, mola, stop, rekor, rozet, devam
    }

    enum Event {
        case start, pause, stop, highScore, badge, continueAsk
    }

    private var players: [Sound: AVAudioPlayer] = [:]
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
        guard soundOn, let player = player(for: sound) else { return }
        for (other, p) in players where other != sound && p.isPlaying {
            p.stop()   // üst üste binmesin: son ses çalar
        }
        player.currentTime = 0
        player.play()
    }

    func tap() {
        guard hapticsOn else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.7)
    }

    func notify(_ kind: UINotificationFeedbackGenerator.FeedbackType) {
        guard hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(kind)
    }

    private func player(for sound: Sound) -> AVAudioPlayer? {
        if !sessionReady {
            sessionReady = true
            // .ambient: sessiz anahtarına uyar, başka uygulamanın sesini kesmez
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
        }
        if let p = players[sound] {
            return p
        }
        guard let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.volume = 0.8
        p.prepareToPlay()
        players[sound] = p
        return p
    }
}
