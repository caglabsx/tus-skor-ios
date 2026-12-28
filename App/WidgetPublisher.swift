import Foundation

// ANA EKRAN WİDGET'I (1.4): widget'ın okuduğu özeti uygulama hazırlar (Shared/WidgetFeed.swift).
// Kronometre kayıtları her değişince (StopwatchEngine.persist) ve uygulama öne gelip arkaya giderken
// yeniden yazılır; hedef, sınav tarihi ve tema ayarlarındaki değişiklikler de böylece widget'a geçer.

@MainActor
enum WidgetPublisher {
    static func feed(at date: Date) -> WidgetFeed {
        let engine = StopwatchEngine.shared
        let basics = engine.widgetBasics(at: date)
        let s = engine.snapshot(at: date)
        let goal = DailyGoal.current(engine.data, today: basics.day)
        var rungs: [WidgetFeed.Rung] = []
        if GoalKeys.rivalOn {
            rungs = Ladder.rungs(s, now: date).map {
                WidgetFeed.Rung(name: $0.name, title: $0.title, target: $0.target)
            }
        }
        let best = engine.dayTotals(at: date).filter { $0.key != basics.day }.values.max() ?? 0
        var journey: Int?
        if UzayJourney.start(engine.data) != nil {
            // Süren bölüm widget'ta kendisi eklenir; özet her yazılışta değişmesin diye dakikaya yuvarlanır
            let live = basics.since.map { max(0, Int(date.timeIntervalSince($0))) } ?? 0
            let base = max(0, UzayJourney.seconds(engine.data, now: date.ms) - live)
            journey = base / 60 * 60
        }
        return WidgetFeed(day: basics.day,
                          done: basics.done,
                          since: basics.since,
                          paused: basics.paused,
                          theme: AppTheme.current.rawValue,
                          goalWd: goal?.wd ?? 0,
                          goalWe: goal?.we ?? 0,
                          izin: engine.isIzin(basics.day),
                          streak: StreakStats(s).current,
                          exam: ExamDate.current,
                          rungs: rungs,
                          best: best,
                          journey: journey)
    }

    static func publish() {
        WidgetFeed.save(feed(at: Date()))
    }
}
