import SwiftUI

// TAKIM HEDEFİ (1.4): grubun haftalık ortak hedefi. Herkesin bu haftaki süresi ortak toplama eklenir.
// Kurucu değiştirmediyse uygulama önerir: son 4 haftanın grup toplamı ortalamasının %10 fazlası.
// ARCADE'de bir BOSS: grubun çalıştığı her saat ona hasar verir.

enum TeamGoal {
    /// Kurucunun ayar adımı ve sınırları
    static let step = 5 * 3600
    static let minGoal = 5 * 3600
    static let maxGoal = 1000 * 3600
    /// Rozet ve unvan için hedef kişi başına en az bu kadar olmalı
    static let perMemberForBadge = 10 * 3600

    /// Bir haftanın hedefi: kurucunun o hafta ya da daha önce koyduğu son hedef, yoksa öneri
    @MainActor
    static func goal(_ ws: String, snap: GroupSync.Snapshot, engine: StopwatchEngine) -> Int {
        if let v = snap.goals[ws] {
            return v
        }
        if let k = snap.goals.keys.filter({ $0 < ws }).max(), let v = snap.goals[k] {
            return v
        }
        return suggestion(ws, snap: snap, engine: engine)
    }

    /// Kurucu bu hafta için bir hedef koydu mu (yoksa öneri gösteriliyor)
    static func isCustom(_ ws: String, snap: GroupSync.Snapshot) -> Bool {
        snap.goals.keys.contains { $0 <= ws }
    }

    /// Öneri: önceki 4 haftanın (çalışılan haftalar) grup toplamı ortalamasının %10 fazlası, 5 saate yuvarlanmış.
    /// Geçmiş yoksa kişi başı 10 saat.
    @MainActor
    static func suggestion(_ ws: String, snap: GroupSync.Snapshot, engine: StopwatchEngine) -> Int {
        let mine = engine.dayTotals(at: Date())
        var sums: [Int] = []
        for w in 1...4 {
            let keys = StatsSnapshot.weekKeys(DayKey.add(ws, -7 * w))
            var sum = 0
            for m in snap.members {
                if m.me {
                    sum += keys.reduce(0) { $0 + (mine[$1] ?? 0) }
                } else {
                    sum += keys.reduce(0) { $0 + (m.payload.d[$1] ?? 0) }
                }
            }
            if sum >= 3600 {
                sums.append(sum)
            }
        }
        let base: Double
        if sums.isEmpty {
            base = Double(max(1, snap.members.count) * 10 * 3600)
        } else {
            base = Double(sums.reduce(0, +)) / Double(sums.count) * 1.1
        }
        let rounded = Int((base / Double(step)).rounded(.up)) * step
        return min(maxGoal, max(minGoal, rounded))
    }

    /// Bu haftanın grup toplamı (süren kronometreler dahil)
    @MainActor
    static func progress(snap: GroupSync.Snapshot, engine: StopwatchEngine, now: Date) -> Int {
        let today = DayKey.key(now)
        let keys = StatsSnapshot.weekKeys(DayKey.weekStart(today))
        let dayStart = DayKey.nextDayStartMs(DayKey.add(today, -1))
        let mine = engine.dayTotals(at: now)
        var sum = 0
        for m in snap.members {
            if m.me {
                sum += keys.reduce(0) { $0 + (mine[$1] ?? 0) }
            } else {
                sum += keys.reduce(0) { $0 + (m.payload.d[$1] ?? 0) }
                if let s = m.liveStart(at: now) {
                    sum += max(0, Int((now.ms - max(s, dayStart)) / 1000))
                }
            }
        }
        return sum
    }

    /// Arşivdeki haftalardan tutturulanlar (rozet ve unvan için: kişi başı en az 10 saatlik hedef), eskiden yeniye
    static func achievedWeeks(_ data: StudyData) -> [GroupWeek] {
        (data.groupWeeks ?? []).filter { w in
            guard let h = w.h, h >= w.rows.count * perMemberForBadge else { return false }
            return w.rows.reduce(0) { $0 + $1.s } >= h
        }
        .sorted { $0.w < $1.w }
    }

    static func hours(_ sec: Int) -> String {
        "\(sec / 3600) SA"
    }
}

// MARK: ARCADE

/// Piksel BOSS: mor canavar; yenilince gri ve gözleri çarpı
struct BossArt: View {
    var defeated: Bool = false
    var cell: CGFloat = 4

    private static let alive = [
        "....XXXXXXXX....",
        "..XXXXXXXXXXXX..",
        ".XXXXXXXXXXXXXX.",
        "XXXWWWXXXXWWWXXX",
        "XXXWKWXXXXWKWXXX",
        "XXXWWWXXXXWWWXXX",
        "XXXXXXXXXXXXXXXX",
        "XXXRRRRRRRRRRXXX",
        "XXXRWRWRWRWRRXXX",
        ".XXXRRRRRRRRXXX.",
        "..XXXXXXXXXXXX..",
        ".XX.XX.XX.XX.XX.",
        "XX..XX....XX..XX",
    ]
    private static let dead = [
        "....XXXXXXXX....",
        "..XXXXXXXXXXXX..",
        ".XXXXXXXXXXXXXX.",
        "XXXKXKXXXXKXKXXX",
        "XXXXKXXXXXXKXXXX",
        "XXXKXKXXXXKXKXXX",
        "XXXXXXXXXXXXXXXX",
        "XXXXXXXXXXXXXXXX",
        "XXXXKKKKKKKKXXXX",
        ".XXXXXXXXXXXXXX.",
        "..XXXXXXXXXXXX..",
        ".XX.XX.XX.XX.XX.",
        "XX..XX....XX..XX",
    ]

    var body: some View {
        let rows = defeated ? Self.dead : Self.alive
        let body = defeated ? Color(rgb: 0x5a5a72) : Color(rgb: 0x9b4dff)
        Canvas { ctx, _ in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    let color: Color
                    switch ch {
                    case "X": color = body
                    case "W": color = .white
                    case "K": color = Color(rgb: 0x12121f)
                    case "R": color = Color(rgb: 0xff3b3b)
                    default: continue
                    }
                    ctx.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)),
                             with: .color(color))
                }
            }
        }
        .frame(width: 16 * cell, height: CGFloat(rows.count) * cell)
        .accessibilityHidden(true)
    }
}

/// GRUP > BU HAFTA: TAKIM HEDEFİ kutusu (BOSS)
struct TeamGoalBox: View {
    @EnvironmentObject var engine: StopwatchEngine
    let snap: GroupSync.Snapshot
    let owner: Bool
    let now: Date
    let onEdit: () -> Void

    var body: some View {
        let ws = DayKey.weekStart(DayKey.key(now))
        let goal = TeamGoal.goal(ws, snap: snap, engine: engine)
        let done = TeamGoal.progress(snap: snap, engine: engine, now: now)
        let hp = max(0, goal - done)
        let won = done >= goal
        VStack(spacing: 12) {
            HStack {
                BoxTitle(text: "TAKIM HEDEFİ · \(TeamGoal.hours(goal))")
                if owner {
                    Button(action: onEdit) {
                        Text("DEĞİŞTİR")
                            .font(.pixel(8))
                            .foregroundColor(Pal.grey)
                            .underline()
                            .frame(height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Takım hedefini değiştir")
                }
            }
            HStack(spacing: 14) {
                BossArt(defeated: won, cell: 4)
                    .offset(x: won ? 0 : (Int(now.timeIntervalSinceReferenceDate) % 2 == 0 ? -1 : 1))
                VStack(alignment: .leading, spacing: 8) {
                    Text(won ? "BOSS YENİLDİ!" : "BOSS")
                        .font(.pixel(won ? 10 : 9))
                        .foregroundColor(won ? Pal.green : Pal.red)
                    HStack(spacing: 6) {
                        Text("HP")
                            .font(.pixel(8))
                            .foregroundColor(Pal.red)
                        PixelBar(fraction: goal > 0 ? Double(hp) / Double(goal) : 0, color: Pal.red)
                    }
                    Text(verbatim: won ? "GRUPÇA \(TimeText.hmShort(done)) ÇALIŞTINIZ"
                                       : "KALAN CAN \(TimeText.hmShort(hp))")
                        .font(.pixel(8))
                        .foregroundColor(won ? Pal.green : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            Text(verbatim: won ? "Bu haftanın takım hedefi tamam. Tebrikler takım!"
                               : "Grubun bu hafta çalıştığı her saat BOSS'a hasar verir. Birlikte \(TeamGoal.hours(goal)) çalışınca yenilir.")
                .font(.custom("VT323-Regular", fixedSize: 18))
                .foregroundColor(Pal.grey)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(won ? "Takım hedefi tamam. Boss yenildi."
                                : "Takım hedefi \(goal / 3600) saat. Grupça \(TimeText.spoken(done)) çalıştınız, \(TimeText.spoken(hp)) kaldı.")
    }
}

/// Kurucu: bu haftanın takım hedefini değiştir
struct GroupGoalDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let groupID: String
    let onClose: () -> Void
    @State var value: Int? = nil
    @State var saving = false
    @State var error: String? = nil

    var body: some View {
        let ws = DayKey.weekStart(DayKey.key(Date()))
        let snap = groups.snapshots[groupID]
        let current = snap.map { TeamGoal.goal(ws, snap: $0, engine: engine) } ?? TeamGoal.minGoal
        let suggested = snap.map { TeamGoal.suggestion(ws, snap: $0, engine: engine) }
        let v = value ?? current
        VStack(spacing: 16) {
            ShadowText(text: "TAKIM HEDEFİ", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
            Text("Bu haftanın hedefi. Değiştirmezsen sonraki haftalar da bu hedefle sürer.")
                .font(.custom("VT323-Regular", fixedSize: 20))
                .foregroundColor(Color(rgb: 0xb8b8d0))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 18) {
                step("-", enabled: v > TeamGoal.minGoal) { value = max(TeamGoal.minGoal, v - TeamGoal.step) }
                    .accessibilityLabel("Azalt")
                Text(verbatim: TeamGoal.hours(v))
                    .font(.pixel(16))
                    .foregroundColor(Pal.yellow)
                    .frame(minWidth: 100)
                step("+", enabled: v < TeamGoal.maxGoal) { value = min(TeamGoal.maxGoal, v + TeamGoal.step) }
                    .accessibilityLabel("Artır")
            }
            if let s = suggested {
                Text(verbatim: "ÖNERİ: \(TeamGoal.hours(s))")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            if let n = snap?.members.count, v < n * TeamGoal.perMemberForBadge {
                Text(verbatim: "Rozet için hedef kişi başı en az 10 saat olmalı (\(n * 10) SA).")
                    .font(.custom("VT323-Regular", fixedSize: 18))
                    .foregroundColor(Pal.yellow)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error {
                Text(verbatim: error)
                    .font(.custom("VT323-Regular", fixedSize: 18))
                    .foregroundColor(Pal.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button(saving ? "..." : "KAYDET") {
                    save(v)
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .disabled(saving)
            }
        }
    }

    private func step(_ s: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            Text(verbatim: s)
                .font(.pixel(14))
                .foregroundColor(enabled ? Pal.yellow : Pal.boxLine)
                .frame(width: 44, height: 40)
                .overlay(Rectangle().strokeBorder(enabled ? Pal.yellow : Pal.boxLine, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func save(_ v: Int) {
        saving = true
        error = nil
        Task { @MainActor in
            do {
                try await groups.setTeamGoal(groupID, seconds: v)
                onClose()
            } catch {
                self.error = (error as? GroupError)?.message ?? "Kaydedilemedi. Biraz sonra tekrar dene."
                saving = false
            }
        }
    }
}
