import SwiftUI

// GÜNLÜK HEDEF (1.4): hafta içi ve hafta sonu için ayrı hedef. İzin günlerinde hedef yok.
// Hedef değişince yalnızca bugünden sonrası etkilenir; geçmiş günler eski hedefe göre değerlendirilir.
// Puan vermez (hedefi kişi kendisi koyar); seri sayacı, rozetler ve kazanılan unvan vardır.

enum DailyGoal {
    /// Hedef ayarı adımı (30 dakika) ve üst sınırı (16 saat)
    static let step = 1800
    static let maxSeconds = 16 * 3600
    /// Seri rozetleri ve HEDEF MAKİNESİ unvanı için hedef en az bu kadar olmalı
    static let minForBadges = 2 * 3600

    /// O gün geçerli hedef kaydı
    static func entry(_ data: StudyData, for day: String) -> GoalEntry? {
        var best: GoalEntry?
        for e in data.goals ?? [] where e.f <= day {
            if best == nil || e.f >= (best?.f ?? "") {
                best = e
            }
        }
        return best
    }

    /// O günün hedefi (saniye); hedef yoksa ya da izin günüyse nil
    static func target(_ data: StudyData, for day: String) -> Int? {
        guard data.days[day]?.izin != true, let e = entry(data, for: day) else { return nil }
        let v = DayKey.weekdayIndex(day) >= 5 ? e.we : e.wd
        return v > 0 ? v : nil
    }

    /// Ayarlardaki değerler (bugün geçerli olan)
    static func current(_ data: StudyData, today: String) -> (wd: Int, we: Int)? {
        guard let e = entry(data, for: today), e.wd > 0 || e.we > 0 else { return nil }
        return (e.wd, e.we)
    }

    /// Hedefi bugünden itibaren değiştirir
    @MainActor
    static func set(wd: Int, we: Int) {
        let today = DayKey.key(Date())
        StopwatchEngine.shared.update { d in
            var list = (d.goals ?? []).filter { $0.f < today }
            list.append(GoalEntry(f: today, wd: clamp(wd), we: clamp(we)))
            d.goals = list
        }
    }

    static func clamp(_ v: Int) -> Int {
        min(maxSeconds, max(0, v / step * step))
    }

    /// İlk hedef önerisi: son 4 haftanın hafta içi / hafta sonu ortalaması, yarım saate yuvarlanmış
    static func suggestion(_ s: StatsSnapshot) -> (wd: Int, we: Int) {
        let a = AnalysisModel(s)
        func round(_ v: Double?, _ fallback: Int) -> Int {
            guard let v, v >= 1800 else { return fallback }
            return clamp(Int((v / Double(step)).rounded()) * step)
        }
        return (round(a.weekdayPart.avg, 4 * 3600), round(a.weekendPart.avg, 3 * 3600))
    }

    /// Hedef serisi ve sayıları
    struct Summary {
        /// Şu anki seri (bugün tutturulduysa bugün dahil)
        let streak: Int
        let best: Int
        /// Bu ay: hedefin olduğu gün sayısı (bugün tutturulmadıysa bugün hariç) ve tutturulanlar
        let monthDays: Int
        let monthHit: Int
        /// Rozetler için (hedef en az 2 saat): seri ve toplam tutturulan gün, kazanıldığı günlerle
        let badgeStreakDays: [Int: String]
        let badgeHitDays: [Int: String]
        /// Bugünün hedefi ve tutturuldu mu
        let todayTarget: Int?
        let todayHit: Bool
    }

    static func summary(_ s: StatsSnapshot) -> Summary? {
        guard let first = (s.data.goals ?? []).map({ $0.f }).min() else { return nil }
        let month = String(s.today.prefix(7))
        var streak = 0
        var best = 0
        var mDays = 0
        var mHit = 0
        var bStreak = 0
        var bTotal = 0
        var streakDays: [Int: String] = [:]
        var hitDays: [Int: String] = [:]
        let start = DayKey.number(min(first, s.today))
        let end = DayKey.number(s.today)
        for n in start...end {
            let k = DayKey.key(number: n)
            guard let t = target(s.data, for: k) else { continue }
            let hit = s.total(k) >= t
            let isToday = k == s.today
            if k.hasPrefix(month) && (hit || !isToday) {
                mDays += 1
                if hit {
                    mHit += 1
                }
            }
            if hit {
                streak += 1
                best = max(best, streak)
                if t >= minForBadges {
                    bStreak += 1
                    bTotal += 1
                    if streakDays[bStreak] == nil {
                        streakDays[bStreak] = k
                    }
                    if hitDays[bTotal] == nil {
                        hitDays[bTotal] = k
                    }
                }
            } else if !isToday {
                streak = 0
                bStreak = 0
            }
        }
        let tt = target(s.data, for: s.today)
        return Summary(streak: streak, best: best, monthDays: mDays, monthHit: mHit, badgeStreakDays: streakDays,
                       badgeHitDays: hitDays, todayTarget: tt, todayHit: tt.map { s.total(s.today) >= $0 } ?? false)
    }

    /// Ayardaki gösterim: 6:30, 0 ise YOK
    static func text(_ v: Int) -> String {
        v > 0 ? TimeText.hmShort(v) : "YOK"
    }
}

/// Ayarlar anahtarları
enum GoalKeys {
    /// RAKİP SATIRI (başta kapalı)
    static let rival = "ayar.rakip"
    /// AKŞAM HATIRLATMASI (başta kapalı)
    static let evening = "ayar.hedefHatirlat"

    static var rivalOn: Bool {
        UserDefaults.standard.object(forKey: rival) as? Bool ?? false
    }
}

// MARK: ARCADE ayarlar kutusu

/// AYARLAR > GÜNLÜK HEDEF: hafta içi / hafta sonu, RAKİP SATIRI ve AKŞAM HATIRLATMASI
struct GoalSettingsBox: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(GoalKeys.rival) private var rivalOn = false
    @ObservedObject var reminder = MorningReminder.shared
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let today = DayKey.key(Date())
        let cur = DailyGoal.current(engine.data, today: today)
        VStack(spacing: 0) {
            Text("GÜNLÜK HEDEF")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .padding(.bottom, 6)
            if let cur {
                stepRow("HAFTA İÇİ", spoken: "Hafta içi hedefi", value: cur.wd) { DailyGoal.set(wd: $0, we: cur.we) }
                Rectangle().fill(Pal.rowLine).frame(height: 2)
                stepRow("HAFTA SONU", spoken: "Hafta sonu hedefi", value: cur.we) { DailyGoal.set(wd: cur.wd, we: $0) }
                ArcadeNote(text: "Değişiklik bugünden itibaren geçerli; geçmiş günler eski hedefe göre kalır. İzin günlerinde hedef yok.")
                    .padding(.bottom, 4)
                Button {
                    DailyGoal.set(wd: 0, we: 0)
                } label: {
                    Text("HEDEFİ KALDIR")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                        .underline()
                        .frame(height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Günlük hedefi kaldır")
            } else {
                ArcadeNote(text: "Kendine günlük bir çalışma hedefi koy. Kronometrenin altında ne kadar kaldığını görürsün; tutturduğun günler seri olur.")
                    .padding(.bottom, 10)
                Button("HEDEF KOY") {
                    let s = DailyGoal.suggestion(engine.snapshot(at: Date()))
                    DailyGoal.set(wd: s.wd, we: s.we)
                    Feedback.shared.tap()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .padding(.bottom, 10)
            }
            Rectangle().fill(Pal.rowLine).frame(height: 2)
            HStack {
                Text("RAKİP SATIRI")
                    .font(.pixel(9))
                    .foregroundColor(.white)
                    .accessibilityHidden(true)
                Spacer()
                PixelSwitch(on: rivalOn) {
                    rivalOn.toggle()
                    engine.refreshLiveActivity()
                }
                .accessibilityLabel("Rakip satırı")
            }
            .frame(height: 44)
            ArcadeNote(text: "Kronometrenin altında sıradaki hedefini gösterir: ortalaman, geçen hafta, günlük hedefin, gruptaki rakibin ve rekorun.")
                .padding(.bottom, 6)
            Rectangle().fill(Pal.rowLine).frame(height: 2)
            HStack {
                Text("AKŞAM HATIRLATMASI")
                    .font(.pixel(9))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityHidden(true)
                Spacer()
                PixelSwitch(on: reminder.eveningOn) {
                    Task { @MainActor in
                        if await reminder.toggleEvening() {
                            onDialog(.reminderBlocked)
                        }
                    }
                }
                .accessibilityLabel("Akşam hatırlatması")
            }
            .frame(height: 44)
            ArcadeNote(text: "Hedefe ulaşmadıysan akşam 21:00'de kalan süreyi hatırlatır.")
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 6, trailing: 12))
    }

    private func stepRow(_ label: String, spoken: String, value: Int, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: label)
                .font(.pixel(9))
                .foregroundColor(.white)
            Spacer()
            stepButton("-", enabled: value > 0) {
                set(value - DailyGoal.step)
            }
            .accessibilityLabel("\(spoken) azalt")
            Text(verbatim: DailyGoal.text(value))
                .font(.pixel(11))
                .foregroundColor(value > 0 ? Pal.yellow : Pal.grey)
                .frame(width: 64)
                .accessibilityLabel("\(spoken): \(value > 0 ? TimeText.spoken(value) : "yok")")
            stepButton("+", enabled: value < DailyGoal.maxSeconds) {
                set(value + DailyGoal.step)
            }
            .accessibilityLabel("\(spoken) artır")
        }
        .frame(height: 48)
    }

    private func stepButton(_ s: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            Text(verbatim: s)
                .font(.pixel(12))
                .foregroundColor(enabled ? Pal.yellow : Pal.boxLine)
                .frame(width: 36, height: 32)
                .overlay(Rectangle().strokeBorder(enabled ? Pal.yellow : Pal.boxLine, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
