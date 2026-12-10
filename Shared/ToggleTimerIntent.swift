import AppIntents
import Foundation

/// Kilit ekranı ve Dynamic Island'daki PAUSE/START düğmesi. Sistem bunu uygulamanın içinde çalıştırır.
struct ToggleTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Kronometreyi duraklat veya sürdür"
    static var description = IntentDescription("Chronie kronometresini kilit ekranından duraklatır ya da sürdürür.")

    init() {}

    func perform() async throws -> some IntentResult {
        await StopwatchEngine.shared.toggleFromIntent()
        return .result()
    }
}
