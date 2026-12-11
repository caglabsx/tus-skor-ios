import AppIntents
import Foundation

/// Kilit ekranı ve Dynamic Island'daki PAUSE/START düğmesi. Sistem bunu uygulamanın içinde çalıştırır.
/// `value`, düğmenin gösterdiği komuttur (true: başlat, false: duraklat); kronometre zaten o
/// durumdaysa bir şey değişmez, kilit ekranı yalnızca tazelenir.
struct ToggleTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Kronometreyi duraklat veya sürdür"
    static var description = IntentDescription("Chronie kronometresini kilit ekranından duraklatır ya da sürdürür.")
    /// Telefon kilitliyken de çalışabilsin (iOS yine de kimlik doğrulaması isteyebilir).
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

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
