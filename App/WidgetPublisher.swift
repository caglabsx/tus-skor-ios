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
                          rungs: rungs)
    }

    static func publish() {
        WidgetFeed.save(feed(at: Date()))
    }
}
