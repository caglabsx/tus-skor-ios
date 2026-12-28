import SwiftUI

// DÜELLO (1.4): grubun kayıtlarından düelloların durumunu hesaplar. Açan kişinin düellosu onun kaydından,
// cevaplar herkesin kendi kaydından gelir; kendi düellolarında ve cevaplarında telefondaki bilgi kullanılır.
// Biten düellonun sonucu bir kez arşive yazılır; DÜELLOCU rozetleri oradan sayılır.

@MainActor
enum DuelCenter {
    enum Answer: Equatable {
        /// Açan kişi
        case creator
        case yes
        case no
        case waiting
    }

    enum Phase: Equatable {
        /// Gün başlamadı: davet ve cevaplar
        case invite
        /// Düello günü
        case live
        /// Gün bitti, herkesin son kaydı bekleniyor
        case waitingResult
        case done
        /// İptal edildi ya da kimse kabul etmedi
        case cancelled
    }

    struct Player: Identifiable, Equatable {
        /// ENGELLE kimliği
        let id: String
        let name: String
        let icon: String?
        let frame: String?
        let me: Bool
        let answer: Answer
        /// O günkü düello süresi (saniye): kronometre ve günü bitmeden elle eklenen
        let seconds: Int
        /// Şu an çalışıyor
        let live: Bool
        /// Kaydı gün bittikten sonra yazıldı (sonuç kesin)
        let final: Bool

        var inGame: Bool {
            answer == .creator || answer == .yes
        }
    }

    struct Item: Identifiable, Equatable {
        let id: String
        let gid: String
        let day: String
        let phase: Phase
        /// Düelloyu sen mi açtın
        let mine: Bool
        let players: [Player]

        var me: Player? {
            players.first { $0.me }
        }

        /// Katılanlar (açan ve kabul edenler), süreye göre
        var ranked: [Player] {
            players.filter(\.inGame).sorted {
                $0.seconds != $1.seconds ? $0.seconds > $1.seconds : $0.me
            }
        }

        /// Senin sonucun: "w", "l", "d" (yalnızca katıldıysan)
        var result: String? {
            guard let me, me.inGame else { return nil }
            let top = ranked.first?.seconds ?? 0
            let leaders = ranked.filter { $0.seconds == top }
            if top == 0 || leaders.count > 1 {
                return leaders.contains(where: \.me) ? "d" : "l"
            }
            return leaders.first?.me == true ? "w" : "l"
        }

        /// Senden başka katılanlar
        var rivals: [Player] {
            players.filter { $0.inGame && !$0.me }
        }
    }

    /// Bir grubun seni ilgilendiren düelloları (açtıkların ve davet edildiklerin)
    static func items(gid: String, snapshot: GroupSync.Snapshot?, membership m: GroupMembership,
                      engine: StopwatchEngine, now: Date) -> [Item] {
        guard let snap = snapshot else { return [] }
        let blocked = GroupSync.shared.blocked
        let meMember = snap.members.first { $0.me }
        let myKey = meMember?.blockKey ?? m.member
        var byKey: [String: GroupSync.Member] = [:]
        for member in snap.members where !member.me {
            byKey[member.blockKey] = member
        }
        let mine = engine.duelTotals(at: now)
        let myLive = engine.phase == .running

        // Düellolar: kendi açtıkların telefondan, başkalarınınki onların kaydından
        var sources: [(duel: Duel, creator: String)] = []
        for d in engine.data.duels ?? [] where d.g == gid {
            sources.append((d, myKey))
        }
        for member in snap.members where !member.me && !blocked.contains(member.blockKey) {
            for d in member.payload.du ?? [] where d.who.contains(myKey) {
                sources.append((d, member.blockKey))
            }
        }

        var out: [Item] = []
        for (d, creator) in sources {
            let span = DuelRules.span(d.day)
            var players: [Player] = []
            for key in [creator] + d.who {
                let answer: Answer
                if key == creator {
                    answer = .creator
                } else if key == myKey {
                    answer = Self.answer(engine.duelAnswer(gid, d.id))
                } else {
                    answer = Self.answer(byKey[key]?.payload.da?[d.id])
                }
                if key == myKey {
                    players.append(Player(id: key, name: m.player, icon: ShopChoice.currentKey("profil"),
                                          frame: ShopChoice.currentKey("cerceve"), me: true, answer: answer,
                                          seconds: mine[d.day] ?? 0, live: myLive && now.ms >= span.start && now.ms < span.end,
                                          final: true))
                } else if let member = byKey[key] {
                    let p = member.payload
                    var seconds = p.sw?[d.day] ?? 0
                    var live = false
                    if let s = member.liveStart(at: now), s < span.end {
                        seconds += max(0, Int((min(now.ms, span.end) - max(s, span.start)) / 1000))
                        live = now.ms < span.end
                    }
                    players.append(Player(id: key, name: p.n, icon: p.i, frame: p.f, me: false, answer: answer,
                                          seconds: seconds, live: live, final: p.t >= span.end))
                }
            }
            let inGame = players.filter(\.inGame).count
            let phase: Phase
            if d.x == true {
                phase = .cancelled
            } else if now.ms < span.start {
                phase = .invite
            } else if inGame < 2 {
                phase = .cancelled
            } else if now.ms < span.end {
                phase = .live
            } else if players.filter(\.inGame).allSatisfy(\.final) || now.ms >= span.end + DuelRules.resultWaitMs {
                phase = .done
            } else {
                phase = .waitingResult
            }
            out.append(Item(id: d.id, gid: gid, day: d.day, phase: phase, mine: creator == myKey, players: players))
        }
        return out.sorted { $0.day != $1.day ? $0.day < $1.day : $0.id < $1.id }
    }

    private static func answer(_ raw: String?) -> Answer {
        switch raw {
        case "y": return .yes
        case "n": return .no
        default: return .waiting
        }
    }

    /// Bütün gruplardaki düellolar
    static func allItems(engine: StopwatchEngine, now: Date) -> [Item] {
        let sync = GroupSync.shared
        return engine.groups.flatMap { m in
            items(gid: m.id, snapshot: sync.snapshots[m.id], membership: m, engine: engine, now: now)
        }
    }

    /// Düellon olan günler (açtığın ya da kabul ettiğin, iptal edilmemiş): bir günde tek düello
    static func busyDays(engine: StopwatchEngine, now: Date) -> Set<String> {
        var days = Set<String>()
        for d in engine.data.duels ?? [] where d.x != true {
            days.insert(d.day)
        }
        for item in allItems(engine: engine, now: now) where item.phase != .cancelled && item.me?.answer == .yes {
            days.insert(item.day)
        }
        return days
    }

    /// Cevap bekleyen davetler ve görülmemiş sonuçlar (GRUP sekmesindeki nokta, DÜELLO düğmesindeki sayı)
    static func inbox(gid: String?, engine: StopwatchEngine, now: Date) -> Int {
        let all = allItems(engine: engine, now: now).filter { gid == nil || $0.gid == gid }
        let invites = all.filter { $0.phase == .invite && !$0.mine && $0.me?.answer == .waiting }.count
        return invites + unseenResults(gid: gid, engine: engine, now: now).count
    }

    /// Son 7 günde biten ve sonucu gösterilmemiş düellolar
    static func unseenResults(gid: String?, engine: StopwatchEngine, now: Date) -> [DuelLog] {
        let oldest = DayKey.add(DayKey.key(now), -7)
        let seen = Set(engine.data.duelSeen ?? [])
        return (engine.data.duelLog ?? []).filter {
            (gid == nil || $0.g == gid) && $0.day >= oldest && !seen.contains($0.id)
        }
    }

    /// Ertesi gün açılışta gösterilecek sonuç (ARCADE)
    static func pendingResult(engine: StopwatchEngine, now: Date) -> String? {
        unseenResults(gid: nil, engine: engine, now: now).sorted { $0.day < $1.day }.first?.id
    }

    /// Bir gruptaki sonuçların [kazandı, kaybetti, berabere]
    static func record(gid: String, engine: StopwatchEngine) -> [Int] {
        let logs = (engine.data.duelLog ?? []).filter { $0.g == gid }
        return [logs.filter { $0.r == "w" }.count, logs.filter { $0.r == "l" }.count, logs.filter { $0.r == "d" }.count]
    }

    /// Kazanılan düellolar (bütün gruplar)
    static func wins(engine: StopwatchEngine) -> Int {
        (engine.data.duelLog ?? []).filter { $0.r == "w" }.count
    }

    /// Bugün süren düellolardaki rakipler (SIRADAKİ satırı için): ENGELLE kimliği, ad, düello süresi
    static func liveRivals(engine: StopwatchEngine, now: Date) -> [(key: String, name: String, seconds: Int)] {
        var out: [(key: String, name: String, seconds: Int)] = []
        var seen = Set<String>()
        for item in allItems(engine: engine, now: now) where item.phase == .live && item.me?.inGame == true {
            for r in item.rivals where !seen.contains(r.id) {
                seen.insert(r.id)
                out.append((r.id, r.name, r.seconds))
            }
        }
        return out
    }

    // MARK: Grup yenilenince

    private static var reminderSig = ""

    /// Biten düelloları arşive yazar, DÜELLOCU rozetlerini verir, eski düelloları siler; düello sabahı
    /// hatırlatmaları değiştiyse yeniden kurar.
    static func settle(_ snap: GroupSync.Snapshot, membership m: GroupMembership, engine: StopwatchEngine) {
        let now = Date()
        for item in items(gid: snap.id, snapshot: snap, membership: m, engine: engine, now: now)
            where item.phase == .done {
            guard let r = item.result else { continue }
            let rows = item.ranked.map { p in
                DuelLogRow(n: p.name, s: p.seconds, me: p.me ? true : nil, i: p.icon, f: p.frame)
            }
            if engine.logDuel(DuelLog(id: item.id, g: snap.id, day: item.day, rows: rows, r: r)), r == "w" {
                let w = wins(engine: engine)
                for (id, n) in BadgeCatalog.duelBadges where w >= n {
                    engine.recordGroupBadge(id, day: item.day)
                }
            }
        }
        engine.pruneDuels(today: DayKey.key(now))
        let sig = reminderDays(engine: engine, now: now).sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }.joined(separator: ";")
        if sig != reminderSig {
            reminderSig = sig
            Task { @MainActor in
                await MorningReminder.shared.refresh()
            }
        }
    }

    /// Düello sabahları (gün → rakiplerin adları): en az bir kişinin kabul ettiği, katıldığın düellolar
    static func reminderDays(engine: StopwatchEngine, now: Date) -> [String: String] {
        let today = DayKey.key(now)
        var out: [String: [String]] = [:]
        for item in allItems(engine: engine, now: now) where item.day >= today && item.me?.inGame == true {
            guard item.phase == .invite || item.phase == .live else { continue }
            let rivals = item.rivals.map { $0.name }
            guard !rivals.isEmpty else { continue }
            out[item.day, default: []] += rivals
        }
        return out.mapValues { $0.joined(separator: ", ") }
    }

    // MARK: Yazılar

    /// "30 ARALIK ÇARŞAMBA"
    static func dayText(_ key: String) -> String {
        let p = DayKey.parts(key)
        return "\(p.d) \(DayFormat.months[p.m - 1]) \(DayFormat.weekdaysLong[DayKey.weekdayIndex(key)])"
    }

    /// "26 ARA"
    static func shortDay(_ key: String) -> String {
        let p = DayKey.parts(key)
        return "\(p.d) \(DayFormat.monthsShort[p.m - 1])"
    }

    static func resultText(_ r: String) -> String {
        switch r {
        case "w": return "KAZANDIN"
        case "d": return "BERABERE"
        default: return "KAYBETTİN"
        }
    }

    static func resultColor(_ r: String) -> Color {
        switch r {
        case "w": return Pal.green
        case "d": return .white
        default: return Pal.red
        }
    }
}
