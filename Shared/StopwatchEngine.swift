import ActivityKit
import Foundation
import SwiftUI

enum TimerPhase {
    case idle, running, paused
}

/// Kronometrenin beyni: başlat, duraklat, bitir; kayıtları saklar ve kilit ekranını günceller.
/// Kilit ekranındaki düğme de (ToggleTimerIntent) uygulamanın içinde bu nesneyi kullanır.
@MainActor
final class StopwatchEngine: ObservableObject {
    static let shared = StopwatchEngine()

    /// Bundan kısa kayıtlar yanlışlıkla basılmış sayılır (web sürümündeki gibi).
    static let minSessionSeconds = 10

    @Published private(set) var data: StudyData

    private init() {
        data = StudyStore.load()
    }

    // MARK: Durum

    var phase: TimerPhase {
        guard let run = data.run, !run.segs.isEmpty else { return .idle }
        return run.isRunning ? .running : .paused
    }

    func activeSeconds(at date: Date) -> Int {
        Int((data.run?.activeMs(now: date.ms) ?? 0) / 1000)
    }

    func dayTotals(at date: Date) -> [String: Int] {
        var totals: [String: Int] = [:]
        for s in data.sessions {
            totals[s.day, default: 0] += s.dur
        }
        for (k, p) in DayMath.split(data.run, now: date.ms) {
            totals[k, default: 0] += Int(p.ms / 1000)
        }
        return totals
    }

    func todayTotal(at date: Date) -> Int {
        dayTotals(at: date)[DayKey.key(date)] ?? 0
    }

    func hiScore(at date: Date) -> Int {
        dayTotals(at: date).values.max() ?? 0
    }

    // MARK: Düğmeler

    func start() {
        startCore()
        syncLiveActivity(startIfNeeded: true)
    }

    func pause() {
        pauseCore()
        syncLiveActivity(startIfNeeded: false)
    }

    func stop() {
        guard let run = data.run else { return }
        commit(run, now: Date().ms)
        data.run = nil
        persist()
        endLiveActivities()
    }

    /// Kilit ekranı / Dynamic Island düğmesi: istenen duruma geç (true: çalış, false: mola).
    func setRunningFromIntent(_ running: Bool) async {
        if running, phase == .paused {
            startCore()
        } else if !running, phase == .running {
            pauseCore()
        }
        if phase == .idle {
            for activity in Activity<ChronieAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return
        }
        let content = makeContent(at: Date())
        for activity in Activity<ChronieAttributes>.activities {
            await activity.update(content)
        }
    }

    /// Uygulama öne geldiğinde: dünden kalan molayı kaydet, kilit ekranını tazele.
    func appBecameActive() {
        autoCommitIfNeeded()
        syncLiveActivity(startIfNeeded: true)
    }

    // MARK: İç işler

    private func startCore() {
        autoCommitIfNeeded()
        let now = Date().ms
        if var run = data.run {
            if run.isRunning { return }
            run.segs.append([now, nil])
            data.run = run
        } else {
            data.run = RunState(segs: [[now, nil]], chk: nil)
        }
        persist()
    }

    private func pauseCore() {
        guard var run = data.run, run.isRunning, !run.segs.isEmpty else { return }
        let now = Date().ms
        let i = run.segs.count - 1
        let begin: Double = (run.segs[i].first ?? nil) ?? now
        run.segs[i] = [begin, now]
        data.run = run
        persist()
    }

    /// Molada bırakılan kronometre ertesi güne kaldıysa otomatik kaydedilir.
    private func autoCommitIfNeeded() {
        guard let run = data.run, !run.isRunning, let end = run.lastEnd else { return }
        if DayKey.key(ms: end) != DayKey.key(Date()) {
            commit(run, now: Date().ms)
            data.run = nil
            persist()
            endLiveActivities()
        }
    }

    private func commit(_ run: RunState, now: Double) {
        let parts = DayMath.split(run, now: now)
        for (k, p) in parts.sorted(by: { $0.key < $1.key }) {
            let dur = Int(p.ms / 1000)
            if dur >= Self.minSessionSeconds {
                data.sessions.append(StudySession(id: Self.uid(), day: k, s: p.s, e: p.e, dur: dur, k: "sw", at: now))
            }
        }
    }

    private func persist() {
        StudyStore.save(data)
    }

    private static func uid() -> String {
        let t = String(Int64(Date().timeIntervalSince1970 * 1000), radix: 36)
        let chars = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        let r = String((0..<5).map { _ in chars.randomElement() ?? "x" })
        return t + r
    }

    // MARK: Kilit ekranı ve Dynamic Island

    private func contentState(at date: Date) -> ChronieAttributes.ContentState {
        let active = (data.run?.activeMs(now: date.ms) ?? 0) / 1000
        return ChronieAttributes.ContentState(running: phase == .running,
                                              timerStart: date.addingTimeInterval(-active),
                                              elapsed: Int(active))
    }

    /// Çalışırken, toplam süre 10 saate vardığı an "eskimiş" sayılır; Dynamic Island o an
    /// küçük rakamlara geçer ki "10:00" sığsın (uygulama o anda çalışmıyor olsa bile).
    private func makeContent(at date: Date) -> ActivityContent<ChronieAttributes.ContentState> {
        let state = contentState(at: date)
        var stale: Date? = nil
        if state.running && state.elapsed < 36_000 {
            stale = state.timerStart.addingTimeInterval(36_000)
        }
        return ActivityContent(state: state, staleDate: stale)
    }

    private func syncLiveActivity(startIfNeeded: Bool) {
        if phase == .idle {
            endLiveActivities()
            return
        }
        let content = makeContent(at: Date())
        let current = Activity<ChronieAttributes>.activities
        if current.isEmpty {
            guard startIfNeeded, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            do {
                _ = try Activity<ChronieAttributes>.request(attributes: ChronieAttributes(player: "PLAYER 1"),
                                                            content: content,
                                                            pushType: nil)
            } catch {
                print("Chronie: canlı etkinlik başlatılamadı: \(error)")
            }
        } else {
            for activity in current {
                Task { await activity.update(content) }
            }
        }
    }

    private func endLiveActivities() {
        for activity in Activity<ChronieAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
