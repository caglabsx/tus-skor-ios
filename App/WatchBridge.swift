import Combine
import Foundation
import WatchConnectivity

/// APPLE WATCH (1.4): saatteki START / PAUSE tuşunun telefondaki karşılığı. Saat {"run": true/false} gönderir,
/// kronometre başlar ya da molaya alınır ve yeni durum saate geri yollanır. Kronometre telefonda değişince
/// (uygulamadan, kilit ekranından) saat de haberdar edilir. Saat yoksa ya da Chronie saatte kurulu değilse bir şey yapmaz.
@MainActor
final class WatchBridge: NSObject {
    static let shared = WatchBridge()

    private var bag = Set<AnyCancellable>()
    /// Son gönderilen durum (süre her saniye değişir; durum değişmedikçe yeniden gönderilmez)
    private var lastSignature = ""
    private var started = false

    /// Uygulama açılırken (arkada açıldığında da: saatin mesajı ancak bundan sonra gelir)
    func start() {
        guard !started, WCSession.isSupported() else { return }
        started = true
        let session = WCSession.default
        session.delegate = self
        session.activate()
        StopwatchEngine.shared.$data
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { _ in
                Task { @MainActor in
                    WatchBridge.shared.push()
                }
            }
            .store(in: &bag)
    }

    /// Saate giden durum: "p" run / pause / idle, "a" çalışılan saniye, "at" bu an (ms), "b" molanın başladığı an (ms)
    static func state(at now: Date = Date()) -> [String: Any] {
        let engine = StopwatchEngine.shared
        var d: [String: Any] = ["v": 1, "at": now.ms, "a": Double(engine.activeSeconds(at: now))]
        switch engine.phase {
        case .running:
            d["p"] = "run"
        case .paused:
            d["p"] = "pause"
            if let b = engine.data.run?.lastEnd {
                d["b"] = b
            }
        case .idle:
            d["p"] = "idle"
        }
        return d
    }

    private func push(force: Bool = false) {
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        let run = StopwatchEngine.shared.data.run
        let signature = "\(StopwatchEngine.shared.phase)|\(run?.segs.count ?? 0)|\(run?.lastEnd ?? 0)"
        guard force || signature != lastSignature else { return }
        lastSignature = signature
        let d = Self.state()
        try? session.updateApplicationContext(d)
        if session.isReachable {
            session.sendMessage(d, replyHandler: nil, errorHandler: nil)
        }
    }

    /// Saatin isteği: {"run": Bool} başlat / duraklat, {"get": true} yalnızca durum
    private func handle(_ message: [String: Any]) -> Bool {
        let engine = StopwatchEngine.shared
        // Kilit ekranı düğmesi ayrı bir süreçte kaydı değiştirmiş olabilir
        engine.reloadIfChangedOnDisk()
        guard let run = message["run"] as? Bool else { return false }
        if run, engine.phase != .running {
            engine.start()
            return true
        }
        if !run, engine.phase == .running {
            engine.pause()
            return true
        }
        return false
    }
}

extension WatchBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in
            WatchBridge.shared.push(force: true)
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Başka bir saate geçildi: yeni saatle yeniden bağlan
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            WatchBridge.shared.push(force: true)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        Task { @MainActor in
            let bridge = WatchBridge.shared
            let changed = bridge.handle(message)
            // Önce saate cevap (beklemesin), sonra gruplara ve hatırlatmalara haber
            replyHandler(WatchBridge.state())
            if changed {
                bridge.lastSignature = ""
                await StopwatchEngine.shared.onStateChange?()
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            if WatchBridge.shared.handle(message) {
                await StopwatchEngine.shared.onStateChange?()
            }
        }
    }
}
