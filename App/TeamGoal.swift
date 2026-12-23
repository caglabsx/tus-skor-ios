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

    /// BIG BOSS haftasında hedef çarpanı
    static let bigMultiplier = 1.5

    /// Bir haftanın hedefi: temel hedef; BIG BOSS haftasında %50 fazlası (saate yuvarlanmış)
    @MainActor
    static func goal(_ ws: String, snap: GroupSync.Snapshot, engine: StopwatchEngine) -> Int {
        let b = base(ws, snap: snap, engine: engine)
        guard Boss.isBig(ws) else { return b }
        return Int((Double(b) * bigMultiplier / 3600).rounded(.up)) * 3600
    }

    /// Temel hedef: kurucunun o hafta ya da daha önce koyduğu son hedef, yoksa öneri
    @MainActor
    static func base(_ ws: String, snap: GroupSync.Snapshot, engine: StopwatchEngine) -> Int {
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

/// Bir BOSS: piksel çizimi (karakter → renk)
struct Boss {
    let id: String
    let name: String
    /// BIG BOSS: ayın son haftası, hedef %50 daha yüksek
    let big: Bool
    let palette: [Character: UInt32]
    let rows: [String]

    /// 8 haftalık BOSS sırayla, 2 BIG BOSS aylara göre sırayla
    static let all: [Boss] = [
        Boss(id: "erteleme", name: "ERTELEME ŞEYTANI", big: false, palette: ["X": 0xe8322e, "D": 0x8a1410, "Y": 0xffd400, "K": 0x12121f, "W": 0xffffff], rows: [
            "X..............X",
            "XX............XX",
            ".XX..XXXXXX..XX.",
            "..XXXXXXXXXXXX..",
            ".XXXXXXXXXXXXXX.",
            ".XXYYKXXXXYYKXX.",
            ".XXYYKXXXXYYKXX.",
            ".XXXXXXXXXXXXXX.",
            ".XXKXXXXXXXXKXX.",
            ".XXXKWKWKWKKXXX.",
            "..XXXKKKKKKXXX..",
            "...XXXXXXXXXX...",
            "....DD....DD....",
            "...DDD....DDD...",
        ]),
        Boss(id: "uyku", name: "UYKU CANAVARI", big: false, palette: ["B": 0x4a7dff, "L": 0x9fbcff, "K": 0x12121f, "Z": 0xffffff], rows: [
            "...........ZZZ..",
            "............Z...",
            "....BBBBBB.ZZZ..",
            "..BBBBBBBBBB....",
            ".BBLLBBBBBBBB...",
            ".BLLBBBBBBBBBB..",
            "BBBBBBBBBBBBBBB.",
            "BBBKKKBBBBKKKBB.",
            "BBBBBBBBBBBBBBB.",
            "BBBBBBKKKBBBBBB.",
            "BBBBBBBBBBBBBBB.",
            ".BBBBBBBBBBBBB..",
            "..BB..BBB..BB...",
        ]),
        Boss(id: "telefon", name: "TELEFON GOLEMİ", big: false, palette: ["G": 0x8a8aa0, "K": 0x12121f, "C": 0x23d5ff, "W": 0xffffff, "R": 0xff3b3b], rows: [
            "....GGGGGGGG....",
            "....GKKKKKKG....",
            "....GKCCCCKG....",
            "....GKWCCWKG....",
            "GG..GKCCCCKG..GG",
            ".GGGGKCRRCKGGGG.",
            "....GKCCCCKG....",
            "....GKKKKKKG....",
            "....GGGGGGGG....",
            "....GGGWWGGG....",
            "....GG....GG....",
            "...GGG....GGG...",
        ]),
        Boss(id: "yorgunluk", name: "YORGUNLUK HAYALETİ", big: false, palette: ["W": 0xe8ecff, "K": 0x12121f, "P": 0x9a8ac0], rows: [
            ".....WWWWWW.....",
            "...WWWWWWWWWW...",
            "..WWWWWWWWWWWW..",
            ".WWWWWWWWWWWWWW.",
            ".WWKKKWWWWKKKWW.",
            ".WWPPPWWWWPPPWW.",
            ".WWWWWWWWWWWWWW.",
            ".WWWWWKKKKWWWWW.",
            ".WWWWWWWWWWWWWW.",
            ".WWWWWWWWWWWWWW.",
            ".WW.WWW.WWW.WWW.",
            ".W...W...W...W..",
        ]),
        Boss(id: "daginiklik", name: "DAĞINIKLIK AHTAPOTU", big: false, palette: ["O": 0xff8c3a, "K": 0x12121f, "W": 0xffffff], rows: [
            ".....OOOOOO.....",
            "...OOOOOOOOOO...",
            "..OOOOOOOOOOOO..",
            "..OOWKOOOOWKOO..",
            "..OOWKOOOOWKOO..",
            "..OOOOOOOOOOOO..",
            "..OOOOOKKOOOOO..",
            "...OOOOOOOOOO...",
            ".O.O.OO.OO.O.O..",
            "O..O.O..O..O..O.",
            ".O..O..O.O..O.O.",
            "O..O..O...O..O..",
        ]),
        Boss(id: "vampir", name: "SOSYAL MEDYA VAMPİRİ", big: false, palette: ["C": 0x5a2a7a, "F": 0xf0d8e8, "K": 0x12121f, "R": 0xff3b3b, "W": 0xffffff], rows: [
            "..CC........CC..",
            "..CCC..FF..CCC..",
            ".CCCCFFFFFFCCCC.",
            ".CCCFFFFFFFFCCC.",
            "CCCFFRFFFFRFFCCC",
            "CCCFFFFFFFFFFCCC",
            "CCCFFKKKKKKFFCCC",
            "CCCFFKWKKWKFFCCC",
            "CCCCFFFFFFFFCCCC",
            "CCCCCFFFFFFCCCCC",
            "CCCCCCCCCCCCCCCC",
            ".CCCCCCCCCCCCCC.",
            "..CC..CCCC..CC..",
        ]),
        Boss(id: "hirsiz", name: "MOTİVASYON HIRSIZI", big: false, palette: ["N": 0x4cc94a, "M": 0x12121f, "W": 0xffffff, "K": 0x1c4a1a, "S": 0xb07a3a], rows: [
            "..N..........N..",
            "..NN..NNNN..NN..",
            "...NNNNNNNNNN...",
            "...MMMMMMMMMM...",
            "...MWMMMMMMWM...",
            "...NNNNNNNNNN...",
            "...NNNKKKKNNN...",
            "....NNNNNNNN..SS",
            "...NNNNNNNNNNSSS",
            "..NN.NNNNNN.NSSS",
            "..N..NNNNNN..SS.",
            ".....NN..NN.....",
            "....NNN..NNN....",
        ]),
        Boss(id: "kaygi", name: "KAYGI BULUTU", big: false, palette: ["D": 0x4a4a66, "L": 0x7a7a9a, "Y": 0xffd400, "W": 0xffffff, "K": 0x12121f], rows: [
            ".....LLLL.......",
            "...LLDDDDLL.LL..",
            "..LDDDDDDDDLDDL.",
            ".LDDDDDDDDDDDDDL",
            "LDDWKDDDDDDWKDDL",
            "LDDDDDDDDDDDDDDL",
            "LDDDDDKKKKDDDDDL",
            ".LDDDKDDDDKDDDL.",
            "..LLLLLLLLLLLL..",
            "....YY....YY....",
            "...YY....YY.....",
            "....YY....YY....",
            "...Y.....Y......",
        ]),
        Boss(id: "ejderha", name: "SINAV EJDERHASI", big: true, palette: ["R": 0xe8322e, "O": 0xff8c3a, "Y": 0xffd400, "K": 0x12121f, "W": 0xffffff], rows: [
            "RR..................RR",
            "RRR....RRRRRRRR....RRR",
            ".RRR..RRRRRRRRRR..RRR.",
            ".RRRRRRRRRRRRRRRRRRRR.",
            "..RRRRYKRRRRRRYKRRRR..",
            "..RRRRYYRRRRRRYYRRRR..",
            "..RRRRRRRRRRRRRRRRRR..",
            "...RRRRRRRRRRRRRRRR...",
            "...RRWRWRWRWRWRWRRR...",
            "...RRKKKKKKKKKKKKRR...",
            "...RRWRWRWRWRWRWRRR...",
            "....RRRRRRRRRRRRRR....",
            "..OO.RRRROOOORRRR.OO..",
            ".OOO..RRROOOORRR..OOO.",
            "OOO...RRRROOORRRR..OOO",
            "......RRR......RRR....",
            ".....RRRR......RRRR...",
        ]),
        Boss(id: "karakitap", name: "KARA KİTAP", big: true, palette: ["C": 0x5a2a6a, "P": 0xf4ecd8, "R": 0xff3b3b, "Y": 0xffd400, "W": 0xffffff, "G": 0xffd400, "K": 0x12121f], rows: [
            "GCCCCCCCCCCCCCCCCCCCCG",
            "CCCCCCCCCCCCCCCCCCCCCC",
            "CCCRRRCCCCCCCCCCRRRCCC",
            "CCCRYRCCCCCCCCCCRYRCCC",
            "CCCRRRCCCCCCCCCCRRRCCC",
            "CCCCCCCCCCCCCCCCCCCCCC",
            "CCWCWCWCWCWCWCWCWCWCCC",
            "PPPPPPPPPPPPPPPPPPPPPP",
            "PPKKKKKKKKKKKKKKKKKKPP",
            "PPPPPPPPPPPPPPPPPPPPPP",
            "CCWCWCWCWCWCWCWCWCWCCC",
            "CCCCCCCCCCCCCCCCCCCCCC",
            "GCCCCCCCCCCCCCCCCCCCCG",
            "..CC..............CC..",
            ".CCC..............CCC.",
        ]),
    ]

    static var normal: [Boss] { all.filter { !$0.big } }
    static var bigOnes: [Boss] { all.filter { $0.big } }

    /// Ayın son haftası (pazartesisi ayın son pazartesisi olan hafta) BIG BOSS haftasıdır
    static func isBig(_ ws: String) -> Bool {
        DayKey.add(ws, 7).prefix(7) != ws.prefix(7)
    }

    /// O haftanın BOSS'u (gruptaki herkes aynısını görür)
    static func of(_ ws: String) -> Boss {
        if isBig(ws) {
            let p = DayKey.parts(ws)
            let list = bigOnes
            return list[(p.y * 12 + p.m) % list.count]
        }
        let list = normal
        let n = DayKey.number(ws) / 7
        return list[((n % list.count) + list.count) % list.count]
    }
}

/// Piksel BOSS; yenilince grileşir ve devrilir
struct BossArt: View {
    let boss: Boss
    var defeated: Bool = false
    var cell: CGFloat = 4

    var body: some View {
        let w = boss.rows.map { $0.count }.max() ?? 0
        let rows = boss.rows
        let palette = boss.palette
        Canvas { ctx, _ in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let c = palette[ch] else { continue }
                    ctx.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)),
                             with: .color(Color(rgb: c)))
                }
            }
        }
        .frame(width: CGFloat(w) * cell, height: CGFloat(rows.count) * cell)
        .grayscale(defeated ? 1 : 0)
        .opacity(defeated ? 0.55 : 1)
        .rotationEffect(.degrees(defeated ? 12 : 0))
        .offset(y: defeated ? 4 : 0)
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
        let boss = Boss.of(ws)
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
                BossArt(boss: boss, defeated: won, cell: boss.big ? 3.5 : 4)
                    .offset(x: won ? 0 : (Int(now.timeIntervalSinceReferenceDate) % 2 == 0 ? -1 : 1))
                VStack(alignment: .leading, spacing: 8) {
                    if boss.big {
                        Text("BIG BOSS!")
                            .font(.pixel(8))
                            .foregroundColor(Int(now.timeIntervalSinceReferenceDate) % 2 == 0 ? Pal.yellow : Pal.red)
                    }
                    Text(verbatim: won ? "\(boss.name) YENİLDİ!" : boss.name)
                        .font(.pixel(9))
                        .foregroundColor(won ? Pal.green : Pal.red)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .fixedSize(horizontal: false, vertical: true)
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
                               : (boss.big ? "Ayın son haftası: BIG BOSS geldi, hedef %50 daha yüksek! " : "")
                                 + "Grubun bu hafta çalıştığı her saat BOSS'a hasar verir. Birlikte \(TeamGoal.hours(goal)) çalışınca yenilir.")
                .font(.custom("VT323-Regular", fixedSize: 18))
                .foregroundColor(Pal.grey)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(won ? "Takım hedefi tamam. \(boss.name) yenildi."
                                : "\(boss.big ? "Big boss haftası. " : "")\(boss.name). Takım hedefi \(goal / 3600) saat. Grupça \(TimeText.spoken(done)) çalıştınız, \(TimeText.spoken(hp)) kaldı.")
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
        let current = snap.map { TeamGoal.base(ws, snap: $0, engine: engine) } ?? TeamGoal.minGoal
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
            if Boss.isBig(ws) {
                Text(verbatim: "BU HAFTA BIG BOSS: HEDEF ×1,5 = \(TeamGoal.hours(Int((Double(v) * TeamGoal.bigMultiplier / 3600).rounded(.up)) * 3600))")
                    .font(.pixel(8))
                    .foregroundColor(Pal.yellow)
                    .multilineTextAlignment(.center)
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
