import AppIntents
import Foundation

/// Kilit ekranı ve Dynamic Island'daki PAUSE/START düğmesi. Sistem bunu uygulamanın içinde çalıştırır.
/// Düğme bir Toggle olduğu için iOS simgeyi dokunulduğu anda değiştirir; `value` istenen yeni durumdur.
struct ToggleTimerIntent: LiveActivityIntent, SetValueIntent {
    static var title: LocalizedStringResource = "Kronometreyi duraklat veya sürdür"
    static var description = IntentDescription("Chronie kronometresini kilit ekranından duraklatır ya da sürdürür.")

    /// true: çalışsın, false: mola
    @Parameter(title: "Çalışıyor", default: false)
    var value: Bool

    init() {}

    init(value: Bool) {
        self.value = value
    }

    func perform() async throws -> some IntentResult {
        await StopwatchEngine.shared.setRunningFromIntent(value)
        return .result()
    }
}
