import Foundation
import WatchConnectivity
import WatchKit

/// Saat ile telefon arasındaki bağ. Telefon kronometrenin durumunu gönderir ("p": run / pause / idle,
/// "a": çalışılan saniye, "at": gönderildiği an (ms), "b": molanın başladığı an (ms)); saat tuşa basılınca
/// {"run": true/false} gönderir, telefon kronometreyi başlatıp durdurur ve yeni durumla cevap verir.
@MainActor
final class WatchLink: NSObject, ObservableObject {
    static let shared = WatchLink()

    enum Phase: String {
        case run, pause, idle
    }

    @Published private(set) var phase: Phase = .idle
    /// Kronometrenin çalışılan süresi (saniye), `at` anında
    @Published private(set) var active: Double = 0
    @Published private(set) var at = Date()
    /// Molanın başladığı an
    @Published private(set) var breakStart: Date?
    /// Bağlantı kuruldu mu (kurulana kadar tuş gri gösterilmez)
    @Published private(set) var activated = false
    /// Telefon yakında ve bağlı mı
    @Published private(set) var reachable = false

    private static let savedKey = "chronie.son"

    private override init() {
        super.init()
        if let saved = UserDefaults.standard.dictionary(forKey: Self.savedKey) {
            apply(saved)
        }
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    /// Telefon bağlı değilse tuş gri ve basılmaz
    var offline: Bool {
        activated && !reachable
    }

    /// Ekrandaki süre (saniye)
    func seconds(at now: Date) -> Int {
        switch phase {
        case .run:
            return Int(active + max(0, now.timeIntervalSince(at)))
        case .pause:
            return Int(active)
        case .idle:
            return 0
        }
    }

    /// MOLA sayacı (saniye)
    func breakSeconds(at now: Date) -> Int? {
        guard phase == .pause, let b = breakStart else { return nil }
        return max(0, Int(now.timeIntervalSince(b)))
    }

    /// Telefondan güncel durumu ister
    func ask() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(["get": true], replyHandler: { reply in
            Task { @MainActor in
                WatchLink.shared.apply(reply)
            }
        }, errorHandler: nil)
    }

    /// START / PAUSE: ekran hemen değişir, telefonun cevabıyla düzeltilir; telefona ulaşılamazsa geri alınır.
    func toggle() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else {
            reachable = false
            WKInterfaceDevice.current().play(.failure)
            return
        }
        let wantRun = phase != .run
        let now = Date()
        let before = (phase, active, at, breakStart)
        active = Double(seconds(at: now))
        at = now
        if wantRun {
            phase = .run
            breakStart = nil
        } else {
            phase = .pause
            breakStart = now
        }
        WKInterfaceDevice.current().play(wantRun ? .start : .stop)
        session.sendMessage(["run": wantRun], replyHandler: { reply in
            Task { @MainActor in
                WatchLink.shared.apply(reply)
            }
        }, errorHandler: { _ in
            Task { @MainActor in
                let link = WatchLink.shared
                (link.phase, link.active, link.at, link.breakStart) = before
                WKInterfaceDevice.current().play(.failure)
            }
        })
    }

    /// Telefondan gelen durumu uygular ve saklar (saat yeniden açıldığında telefon uzaktaysa son durum görünsün)
    func apply(_ d: [String: Any]) {
        guard let raw = d["p"] as? String, let p = Phase(rawValue: raw) else { return }
        phase = p
        active = (d["a"] as? Double) ?? 0
        at = Date(timeIntervalSince1970: ((d["at"] as? Double) ?? Date().timeIntervalSince1970 * 1000) / 1000)
        breakStart = (d["b"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        var keep: [String: Any] = ["p": raw, "a": active, "at": at.timeIntervalSince1970 * 1000]
        if let b = d["b"] as? Double {
            keep["b"] = b
        }
        UserDefaults.standard.set(keep, forKey: Self.savedKey)
    }

    fileprivate func connected(_ reachable: Bool) {
        activated = true
        self.reachable = reachable
        if reachable {
            ask()
        }
    }
}

extension WatchLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let context = session.receivedApplicationContext
        let reachable = session.isReachable
        Task { @MainActor in
            let link = WatchLink.shared
            if !context.isEmpty {
                link.apply(context)
            }
            link.connected(reachable)
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            WatchLink.shared.connected(reachable)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            WatchLink.shared.apply(applicationContext)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            WatchLink.shared.apply(message)
        }
    }
}
