import CloudKit
import Combine
import CryptoKit
import Foundation
import UIKit

// GRUP: Apple'ın uygulamaya ayırdığı ortak alanda (CloudKit public database) iki kayıt türü durur.
//   Grup   - kayıt adı grubun kimliği; "box": şifreli grup adı, "kicked": çıkarılan üyeliklerin kayıt adları
//            (ÇIKAR üyeliği çıkarır: kişi davet bağlantısıyla yeni bir üyelikle geri dönebilir) ve
//            engellenen kişiler ("ban:" + iCloud kullanıcısı; ENGELLE: davet bağlantısıyla da dönemez)
//   Oyuncu - her üyenin kendi kaydı; "grp": grubun kimliği, "box": şifreli oyuncu adı ve süreler
// Şifre anahtarı yalnızca davet bağlantısında ve üyelerin telefonlarında durur; ortak alanda yoktur.
// Herkes yalnızca kendi oluşturduğu kayda yazabilir (CloudKit'in "_creator" izni).

/// GRUP ayarları
enum GroupConfig {
    /// Davet bağlantısının sitesi (Cloudflare)
    static let host = "chronie.caglabsx.workers.dev"
    static let containerID = "iCloud.com.caglartezcan.chronie"
    /// Bu kadar süredir çalışıyor görünen birinin canlı süresi sayılmaz (kronometre açık unutulmuş olabilir).
    static let liveLimitMs: Double = 12 * 3_600_000
}

/// Şifreleme ve kimlikler
enum GroupCrypto {
    /// 32 baytlık rastgele anahtar (base64url, 43 karakter)
    static func newKey() -> String {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }.base64url
    }

    static func key(_ text: String) -> SymmetricKey? {
        guard let d = Data(base64url: text), d.count == 32 else { return nil }
        return SymmetricKey(data: d)
    }

    /// Grubun ortak alandaki kimliği; anahtarın özetidir, anahtarı ele vermez.
    static func groupID(forKey text: String) -> String {
        let digest = SHA256.hash(data: Data(("chronie-grup:" + text).utf8))
        return "g" + Data(digest).prefix(12).hex
    }

    static func randomHex(_ bytes: Int) -> String {
        Data((0..<bytes).map { _ in UInt8.random(in: 0...255) }).hex
    }

    static func seal<T: Encodable>(_ value: T, key: SymmetricKey) throws -> Data {
        let raw = try JSONEncoder().encode(value)
        guard let combined = try AES.GCM.seal(raw, using: key).combined else {
            throw GroupError.badLink
        }
        return combined
    }

    static func open<T: Decodable>(_ type: T.Type, from data: Data, key: SymmetricKey) throws -> T {
        let box = try AES.GCM.SealedBox(combined: data)
        return try JSONDecoder().decode(type, from: AES.GCM.open(box, using: key))
    }
}

extension Data {
    var base64url: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64url text: String) {
        var t = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while t.count % 4 != 0 {
            t += "="
        }
        self.init(base64Encoded: t)
    }

    var hex: String {
        map { String(format: "%02x", $0) }.joined()
    }
}

/// Şifreli grup bilgisi
struct GroupInfoPayload: Codable {
    /// Grup adı
    var n: String
    /// Kurucunun oyuncu adı
    var o: String
    /// TAKIM HEDEFİ (1.4): kurucunun koyduğu haftalık hedefler, pazartesi → saniye
    var h: [String: Int]? = nil
}

/// Şifreli oyuncu bilgisi
struct PlayerPayload: Codable, Equatable {
    /// Oyuncu adı
    var n: String
    /// Son 35 günün toplamları (saniye); süren bölüm hariç
    var d: [String: Int]
    /// Kronometre çalışıyorsa süren bölümün başlangıcı (milisaniye); gösterme kapalıysa yok
    var s: Double?
    /// Yazıldığı an (milisaniye)
    var t: Double
    /// Profil simgesi ("baykus"), çerçevesi ("altin") ve grup unvanı ("gece-kusu"); dükkândan (1.2)
    var i: String? = nil
    var f: String? = nil
    var u: String? = nil
    /// PROFİL (1.4): en iyi gün (saniye) ve o gün ("yyyy-MM-dd"), vitrindeki rozetler. Eski sürümlerde yok.
    var b: Int? = nil
    var r: String? = nil
    var v: [String]? = nil
    /// DÜELLO (1.4): açtığı düellolar, davetlere cevapları (düello → "y"/"n"), son 35 günün düello süreleri
    /// (süren bölüm hariç) ve düello sonuçları [kazandı, kaybetti, berabere]. Düello süresi: kronometre ve günü
    /// bitmeden elle eklenen süre (68. derlemeye kadar yalnızca kronometre).
    /// Eski sürümlerde yok: düelloya çağrılamaz.
    var du: [Duel]? = nil
    var da: [String: String]? = nil
    var sw: [String: Int]? = nil
    var dr: [Int]? = nil

    func sameContent(_ o: PlayerPayload) -> Bool {
        n == o.n && d == o.d && s == o.s && i == o.i && f == o.f && u == o.u && b == o.b && r == o.r && v == o.v
            && du == o.du && da == o.da && sw == o.sw && dr == o.dr
    }

    /// Başkasının adı uygunsuz ad süzgecinden geçmezse yıldızla gösterilir.
    var filtered: PlayerPayload {
        var c = self
        c.n = NameFilter.shown(n)
        return c
    }
}

enum GroupError: Error, Equatable {
    case noAccount
    case offline
    case notFound
    case badLink
    case banned
    case server(String)

    static func from(_ error: Error) -> GroupError {
        if let g = error as? GroupError {
            return g
        }
        if let ck = error as? CKError {
            switch ck.code {
            case .notAuthenticated:
                return .noAccount
            case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited:
                return .offline
            case .unknownItem:
                return .notFound
            default:
                return .server("CK\(ck.code.rawValue)")
            }
        }
        let ns = error as NSError
        return .server("\(ns.domain) \(ns.code)")
    }

    var title: String {
        switch self {
        case .noAccount: return "iCLOUD GEREKLİ"
        case .offline: return "BAĞLANTI YOK"
        case .notFound, .badLink: return "DAVET GEÇERSİZ"
        case .banned: return "GRUBA KATILAMAZSIN"
        case .server: return "BİR SORUN ÇIKTI"
        }
    }

    var message: String {
        switch self {
        case .noAccount:
            return "Grup özelliği iCloud ile çalışır. iPhone'unun Ayarlar uygulamasından iCloud'a giriş yapıp tekrar dene."
        case .offline:
            return "İnternet bağlantını kontrol edip tekrar dene."
        case .notFound, .badLink:
            return "Bu grup silinmiş ya da bağlantı hatalı. Seni davet eden kişiden yeni bir bağlantı iste."
        case .banned:
            return "Bu grubun kurucusu seni engellemiş. Bu bağlantıyla gruba katılamazsın."
        case .server(let code):
            return "iCloud isteği tamamlanamadı (\(code)). Biraz sonra tekrar dene."
        }
    }
}

/// Gruplardaki herkesin süresini iCloud'dan okur, kendi süreni yazar.
@MainActor
final class GroupSync: ObservableObject {
    static let shared = GroupSync()

    struct Member: Identifiable, Equatable {
        let id: String
        /// Kaydı oluşturan iCloud kullanıcısı
        let user: String?
        let payload: PlayerPayload
        let me: Bool
        let founder: Bool

        /// ENGELLE için kişinin kimliği: iCloud kullanıcısı, yoksa üyelik kaydı
        var blockKey: String {
            user ?? id
        }

        /// Süren bölümün başlangıcı (gösteriliyorsa ve çok eski değilse)
        func liveStart(at now: Date) -> Double? {
            guard let s = payload.s, now.ms - s < GroupConfig.liveLimitMs, now.ms >= s else { return nil }
            return s
        }
    }

    struct Snapshot: Equatable {
        let id: String
        let name: String
        let founderName: String
        let members: [Member]
        let fetched: Date
        /// TAKIM HEDEFİ (1.4): kurucunun koyduğu haftalık hedefler
        var goals: [String: Int] = [:]
    }

    struct Invite: Equatable {
        let key: String
        /// Bu gruba zaten üyeyse yalnızca grup açılır.
        let member: Bool
    }

    struct InviteInfo: Equatable {
        let key: String
        let id: String
        let name: String
        let founder: String
        let count: Int
    }

    struct Notice: Equatable {
        let title: String
        let text: String
    }

    @Published private(set) var snapshots: [String: Snapshot] = [:]
    @Published var selectedID: String?
    @Published private(set) var offline = false
    @Published var pendingInvite: Invite?
    @Published var notice: Notice?
    /// ENGELLE (bu telefonda): sıralamada gizlenen kişiler
    @Published private(set) var blocked: Set<String> = Set(UserDefaults.standard.stringArray(forKey: GroupSafetyKey.blocked) ?? [])

    private let container = CKContainer(identifier: GroupConfig.containerID)
    private var db: CKDatabase { container.publicCloudDatabase }
    private var myUser: String?
    private var written: [String: PlayerPayload] = [:]
    private var bag = Set<AnyCancellable>()
    private var started = false

    private var engine: StopwatchEngine { StopwatchEngine.shared }

    var memberships: [GroupMembership] { engine.groups }

    /// Kronometre ya da kayıtlar değişince kendi süreni gruplara yazar.
    func start() {
        guard !started else { return }
        started = true
        // Başlat, duraklat, bitir: beklemeden yaz. Kilit ekranındaki düğme de bu yazmanın bitmesini bekler.
        engine.onStateChange = {
            await GroupSync.shared.pushMine()
        }
        engine.$data
            .map { data in data.run.map { run in run.isRunning } }
            .removeDuplicates()
            .dropFirst()
            .sink { _ in
                Task { @MainActor in
                    await GroupSync.shared.pushMine()
                }
            }
            .store(in: &bag)
        // Diğer değişiklikler (kayıt ekleme, silme…) toplanıp 2 saniye sonra yazılır
        engine.$data
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
            .sink { _ in
                Task { @MainActor in
                    await GroupSync.shared.pushMine()
                }
            }
            .store(in: &bag)
    }

    // MARK: Davet bağlantısı

    static func inviteURL(_ m: GroupMembership) -> URL {
        URL(string: "https://\(GroupConfig.host)/katil#\(m.key)") ?? URL(string: "https://\(GroupConfig.host)")!
    }

    static func inviteKey(from url: URL) -> String? {
        let web = url.scheme == "https" && url.host == GroupConfig.host && url.path.hasPrefix("/katil")
        let app = url.scheme == "chronie" && (url.host == "katil" || url.path.contains("katil"))
        guard web || app, let fragment = url.fragment, GroupCrypto.key(fragment) != nil else { return nil }
        return fragment
    }

    /// Uygulama bir davet bağlantısıyla açıldı.
    func handle(_ url: URL) {
        guard let key = Self.inviteKey(from: url) else { return }
        let id = GroupCrypto.groupID(forKey: key)
        let member = memberships.contains { $0.id == id }
        if member {
            selectedID = id
        }
        pendingInvite = Invite(key: key, member: member)
    }

    // MARK: Hesap

    func accountAvailable() async -> Bool {
        (try? await container.accountStatus()) == .available
    }

    private func myName() async throws -> String {
        if let u = myUser {
            return u
        }
        let id = try await container.userRecordID()
        myUser = id.recordName
        return id.recordName
    }

    private func norm(_ id: CKRecord.ID?, me: String?) -> String? {
        guard let n = id?.recordName else { return nil }
        return n == CKCurrentUserDefaultName ? me : n
    }

    // MARK: Engelleme

    private static let banPrefix = "ban:"

    /// Grubun kurucusunun engellediği iCloud kullanıcıları
    private static func bannedUsers(_ kicked: [String]) -> Set<String> {
        Set(kicked.filter { $0.hasPrefix(banPrefix) }.map { String($0.dropFirst(banPrefix.count)) })
    }

    /// ENGELLE / ENGELİ KALDIR (bu telefonda): kişi bütün gruplarda sıralamadan gizlenir.
    func setBlocked(_ m: Member, _ on: Bool) {
        if on {
            blocked.insert(m.blockKey)
        } else {
            blocked.remove(m.blockKey)
        }
        UserDefaults.standard.set(blocked.sorted(), forKey: GroupSafetyKey.blocked)
    }

    // MARK: Kendi kaydın

    /// Gruba giden bilgi: son 35 günün toplamları ve (gösteriliyorsa) süren bölümün başlangıcı.
    /// `gid`: hangi grubun kaydı (o grubun düelloları gider)
    func payload(player: String, live: Bool, now: Date = Date(), gid: String? = nil) -> PlayerPayload {
        let from = DayKey.add(DayKey.key(now), -34)
        // Bütün günler: gruba son 35 gün gider, rekor hepsinden bulunur
        var totals: [String: Int] = [:]
        for s in engine.data.sessions {
            totals[s.day, default: 0] += s.dur
        }
        // DÜELLO: kronometre ve günü bitmeden elle eklenen süre (sonradan eklenen düelloyu değiştirmez)
        var watch: [String: Int] = [:]
        for s in engine.data.sessions where s.day >= from && (s.k != "man" || StopwatchEngine.inTime(s)) {
            watch[s.day, default: 0] += s.dur
        }
        var start: Double? = nil
        if var run = engine.data.run {
            if run.isRunning {
                if live, let last = run.segs.last, let a = last.first ?? nil {
                    start = a
                }
                run.segs.removeLast()
            }
            for (k, part) in DayMath.split(run, now: now.ms) {
                totals[k, default: 0] += Int(part.ms / 1000)
                if k >= from {
                    watch[k, default: 0] += Int(part.ms / 1000)
                }
            }
        }
        var duels: [Duel]? = nil
        var answers: [String: String]? = nil
        var record: [Int]? = nil
        var watched: [String: Int]? = nil
        if let gid {
            let oldest = DayKey.add(DayKey.key(now), -DuelRules.keepDays)
            duels = (engine.data.duels ?? []).filter { $0.g == gid && $0.day >= oldest }.map { d in
                var d = d
                d.g = nil
                return d
            }
            let prefix = gid + "|"
            var a: [String: String] = [:]
            for (k, v) in engine.data.duelAnswers ?? [:] where k.hasPrefix(prefix) {
                a[String(k.dropFirst(prefix.count))] = v
            }
            answers = a
            let logs = (engine.data.duelLog ?? []).filter { $0.g == gid }
            record = [logs.filter { $0.r == "w" }.count, logs.filter { $0.r == "l" }.count,
                      logs.filter { $0.r == "d" }.count]
            watched = watch.filter { $0.value > 0 }
        }
        // REKOR: en uzun gün; eşitlikte ilk ulaşılan
        let best = totals.filter { $0.value > 0 }.max {
            $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key
        }
        return PlayerPayload(n: player, d: totals.filter { $0.key >= from && $0.value > 0 }, s: start, t: now.ms,
                             i: ShopChoice.currentKey("profil"), f: ShopChoice.currentKey("cerceve"),
                             u: ShopChoice.currentKey("unvan"), b: best?.value, r: best?.key,
                             v: ProfileShowcase.ids(engine, now: now), du: duels, da: answers, sw: watched, dr: record)
    }

    private func memberRecord(_ m: GroupMembership, payload p: PlayerPayload) throws -> CKRecord {
        guard let key = GroupCrypto.key(m.key) else { throw GroupError.badLink }
        let r = CKRecord(recordType: "Oyuncu", recordID: CKRecord.ID(recordName: m.member))
        r["grp"] = m.id
        r["box"] = try GroupCrypto.seal(p, key: key)
        return r
    }

    /// Değişen oyuncu kayıtlarını yazar.
    func pushMine(force: Bool = false) async {
        let list = memberships
        guard !list.isEmpty else { return }
        var records: [CKRecord] = []
        var pending: [String: PlayerPayload] = [:]
        for m in list {
            let p = payload(player: m.player, live: m.live ?? true, gid: m.id)
            if !force, let last = written[m.member], last.sameContent(p) { continue }
            guard let r = try? memberRecord(m, payload: p) else { continue }
            records.append(r)
            pending[m.member] = p
        }
        guard !records.isEmpty else { return }
        let task = UIApplication.shared.beginBackgroundTask(withName: "chronie-grup")
        defer {
            if task != .invalid {
                UIApplication.shared.endBackgroundTask(task)
            }
        }
        do {
            let result = try await db.modifyRecords(saving: records, deleting: [], savePolicy: .allKeys, atomically: false)
            for (id, res) in result.saveResults {
                if case .success = res, let p = pending[id.recordName] {
                    written[id.recordName] = p
                }
            }
            offline = false
        } catch {
            offline = GroupError.from(error) == .offline
        }
    }

    // MARK: Okuma

    private func memberRecords(_ gid: String) async throws -> [CKRecord] {
        let query = CKQuery(recordType: "Oyuncu", predicate: NSPredicate(format: "grp == %@", gid))
        var out: [CKRecord] = []
        var page = try await db.records(matching: query, resultsLimit: CKQueryOperation.maximumResults)
        while true {
            for (_, res) in page.matchResults {
                if case .success(let r) = res {
                    out.append(r)
                }
            }
            guard let cursor = page.queryCursor else { break }
            page = try await db.records(continuingMatchFrom: cursor, resultsLimit: CKQueryOperation.maximumResults)
        }
        return out
    }

    /// Elle yenileme (listeyi aşağı çekince)
    func refreshByHand(_ gid: String) async {
        await refresh(gid)
    }

    func refreshAll() async {
        for m in memberships {
            await refresh(m.id)
        }
    }

    func refresh(_ gid: String) async {
        guard let m = memberships.first(where: { $0.id == gid }), let key = GroupCrypto.key(m.key) else { return }
        do {
            let me = try? await myName()
            let groupRecord: CKRecord
            do {
                groupRecord = try await db.record(for: CKRecord.ID(recordName: gid))
            } catch let e as CKError where e.code == .unknownItem {
                await drop(m, notice: Notice(title: "GRUP KAPATILDI", text: "\(m.name) grubu kurucusu tarafından silindi."))
                return
            }
            let info = (groupRecord["box"] as? Data).flatMap { try? GroupCrypto.open(GroupInfoPayload.self, from: $0, key: key) }
            let kickList = groupRecord["kicked"] as? [String] ?? []
            let kicked = Set(kickList)
            let banned = Self.bannedUsers(kickList)
            if kicked.contains(m.member) || (me.map { banned.contains($0) } ?? false) {
                await drop(m, notice: Notice(title: "GRUPTAN ÇIKARILDIN", text: "\(m.name) grubunun kurucusu seni gruptan çıkardı."))
                return
            }
            let founderUser = norm(groupRecord.creatorUserRecordID, me: me)
            var members: [Member] = []
            var stale: [CKRecord.ID] = []
            for r in try await memberRecords(gid) {
                let user = norm(r.creatorUserRecordID, me: me)
                let mine = r.recordID.recordName == m.member
                if kicked.contains(r.recordID.recordName) { continue }
                if !mine, let u = user, banned.contains(u) { continue }
                if !mine, let u = user, u == me {
                    stale.append(r.recordID)   // aynı kişinin eski kaydı (ör. yeniden katılmış)
                    continue
                }
                guard let box = r["box"] as? Data,
                      let p = try? GroupCrypto.open(PlayerPayload.self, from: box, key: key) else { continue }
                members.append(Member(id: r.recordID.recordName, user: user, payload: mine ? p : p.filtered, me: mine,
                                      founder: user != nil && user == founderUser))
            }
            if !members.contains(where: { $0.me }) {
                members.append(Member(id: m.member, user: me, payload: payload(player: m.player, live: m.live ?? true, gid: gid),
                                      me: true, founder: m.owner))
            }
            let name = NameFilter.shown(info?.n ?? m.name)
            let snap = Snapshot(id: gid, name: name, founderName: NameFilter.shown(info?.o ?? ""), members: members,
                                fetched: Date(), goals: info?.h ?? [:])
            snapshots[gid] = snap
            if name != m.name {
                engine.updateGroup(gid) { $0.name = name }
            }
            offline = false
            evaluateBadges(snap, membership: m)
            archiveWeeks(snap, membership: m)
            archiveDays(snap, membership: m)
            DuelCenter.settle(snap, membership: m, engine: engine)
            if !stale.isEmpty {
                _ = try? await db.modifyRecords(saving: [], deleting: stale)
            }
        } catch {
            offline = GroupError.from(error) == .offline
        }
    }

    /// Grup kapatıldı ya da gruptan çıkarıldın: yerelden sil, kendi kaydını temizle.
    private func drop(_ m: GroupMembership, notice n: Notice) async {
        engine.removeGroup(m.id)
        snapshots[m.id] = nil
        written[m.member] = nil
        if selectedID == m.id {
            selectedID = memberships.first?.id
        }
        notice = n
        _ = try? await db.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: m.member)])
    }

    // MARK: Kur, katıl, ayarlar

    func createGroup(name: String, player: String) async throws {
        guard await accountAvailable() else { throw GroupError.noAccount }
        let keyText = GroupCrypto.newKey()
        guard let key = GroupCrypto.key(keyText) else { throw GroupError.badLink }
        let gid = GroupCrypto.groupID(forKey: keyText)
        let m = GroupMembership(id: gid, key: keyText, member: gid + "-" + GroupCrypto.randomHex(6), name: name,
                                player: player, owner: true, joined: Date().ms, live: nil)
        let group = CKRecord(recordType: "Grup", recordID: CKRecord.ID(recordName: gid))
        group["box"] = try GroupCrypto.seal(GroupInfoPayload(n: name, o: player), key: key)
        let p = payload(player: player, live: true)
        let member = try memberRecord(m, payload: p)
        do {
            let result = try await db.modifyRecords(saving: [group, member], deleting: [], savePolicy: .allKeys,
                                                    atomically: false)
            for (_, res) in result.saveResults {
                if case .failure(let e) = res {
                    throw e
                }
            }
        } catch {
            throw GroupError.from(error)
        }
        written[m.member] = p
        engine.addGroup(m)
        selectedID = gid
        engine.recordGroupBadge("grupkatil", day: DayKey.key(Date()))
        await refresh(gid)
    }

    func inviteInfo(_ keyText: String) async throws -> InviteInfo {
        guard let key = GroupCrypto.key(keyText) else { throw GroupError.badLink }
        let gid = GroupCrypto.groupID(forKey: keyText)
        do {
            let record = try await db.record(for: CKRecord.ID(recordName: gid))
            guard let box = record["box"] as? Data,
                  let info = try? GroupCrypto.open(GroupInfoPayload.self, from: box, key: key) else {
                throw GroupError.badLink
            }
            let kickList = record["kicked"] as? [String] ?? []
            let kicked = Set(kickList)
            let banned = Self.bannedUsers(kickList)
            if let me = try? await myName(), banned.contains(me) {
                throw GroupError.banned
            }
            let records = (try? await memberRecords(gid)) ?? []
            let count = records.filter { r in
                if kicked.contains(r.recordID.recordName) { return false }
                guard let u = r.creatorUserRecordID?.recordName else { return true }
                return !banned.contains(u)
            }.count
            return InviteInfo(key: keyText, id: gid, name: NameFilter.shown(info.n), founder: NameFilter.shown(info.o),
                              count: count)
        } catch {
            throw GroupError.from(error)
        }
    }

    func join(_ invite: InviteInfo, player: String) async throws {
        guard await accountAvailable() else { throw GroupError.noAccount }
        let m = GroupMembership(id: invite.id, key: invite.key, member: invite.id + "-" + GroupCrypto.randomHex(6),
                                name: invite.name, player: player, owner: false, joined: Date().ms, live: nil)
        let p = payload(player: player, live: true)
        do {
            // Kurucu engellediyse davet bağlantısıyla da katılınamaz.
            let me = try await myName()
            let group = try await db.record(for: CKRecord.ID(recordName: invite.id))
            if Self.bannedUsers(group["kicked"] as? [String] ?? []).contains(me) {
                throw GroupError.banned
            }
            _ = try await db.modifyRecords(saving: [try memberRecord(m, payload: p)], deleting: [], savePolicy: .allKeys,
                                           atomically: false)
        } catch {
            throw GroupError.from(error)
        }
        written[m.member] = p
        engine.addGroup(m)
        selectedID = m.id
        engine.recordGroupBadge("grupkatil", day: DayKey.key(Date()))
        await refresh(m.id)
    }

    /// GRUPTAN ÇIK: kendi kaydını siler.
    func leave(_ gid: String) async throws {
        guard let m = memberships.first(where: { $0.id == gid }) else { return }
        do {
            _ = try await db.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: m.member)])
        } catch {
            let e = GroupError.from(error)
            if e != .notFound {
                throw e
            }
        }
        engine.removeGroup(gid)
        snapshots[gid] = nil
        written[m.member] = nil
        selectedID = memberships.first?.id
    }

    /// GRUBU SİL (kurucu): grup kaydı silinince herkesin uygulaması grubu kaldırır.
    func deleteGroup(_ gid: String) async throws {
        guard let m = memberships.first(where: { $0.id == gid }) else { return }
        do {
            _ = try await db.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: gid), CKRecord.ID(recordName: m.member)])
        } catch {
            let e = GroupError.from(error)
            if e != .notFound {
                throw e
            }
        }
        engine.removeGroup(gid)
        snapshots[gid] = nil
        written[m.member] = nil
        selectedID = memberships.first?.id
    }

    /// Üyeyi çıkar (kurucu): üyelik kaydının adı grubun "kicked" listesine eklenir.
    /// Kişi yasaklanmaz; davet bağlantısıyla yeniden katılırsa yeni bir üyelikle gruba döner.
    func kick(_ gid: String, memberID: String) async throws {
        guard snapshots[gid]?.members.contains(where: { $0.id == memberID && !$0.me }) == true else { return }
        try await addToKickList(gid, [memberID])
    }

    /// Üyeyi engelle (kurucu): çıkarır ve iCloud kullanıcısını da listeye yazar; davet bağlantısıyla da dönemez.
    func ban(_ gid: String, memberID: String) async throws {
        guard let target = snapshots[gid]?.members.first(where: { $0.id == memberID && !$0.me }) else { return }
        var entries = [memberID]
        if let u = target.user {
            entries.append(Self.banPrefix + u)
        }
        try await addToKickList(gid, entries)
    }

    /// Grubun "kicked" listesine ekler (yalnızca kurucu yazabilir).
    private func addToKickList(_ gid: String, _ entries: [String]) async throws {
        do {
            let record = try await db.record(for: CKRecord.ID(recordName: gid))
            var list = record["kicked"] as? [String] ?? []
            for e in entries where !list.contains(e) {
                list.append(e)
            }
            record["kicked"] = list
            let result = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys,
                                                    atomically: false)
            for (_, res) in result.saveResults {
                if case .failure(let e) = res {
                    throw e
                }
            }
        } catch {
            throw GroupError.from(error)
        }
        await refresh(gid)
    }

    /// Grup adını değiştir (kurucu)
    func renameGroup(_ gid: String, to name: String) async throws {
        guard let m = memberships.first(where: { $0.id == gid }), let key = GroupCrypto.key(m.key) else { return }
        do {
            let record = try await db.record(for: CKRecord.ID(recordName: gid))
            let old = (record["box"] as? Data).flatMap { try? GroupCrypto.open(GroupInfoPayload.self, from: $0, key: key) }
            record["box"] = try GroupCrypto.seal(GroupInfoPayload(n: name, o: m.player, h: old?.h), key: key)
            _ = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys, atomically: false)
        } catch {
            throw GroupError.from(error)
        }
        engine.updateGroup(gid) { $0.name = name }
        await refresh(gid)
    }

    /// TAKIM HEDEFİ (1.4): bu haftanın hedefini değiştir (kurucu). Sonraki haftalar da bu hedefle sürer.
    func setTeamGoal(_ gid: String, seconds: Int) async throws {
        guard let m = memberships.first(where: { $0.id == gid }), let key = GroupCrypto.key(m.key) else { return }
        let ws = DayKey.weekStart(DayKey.key(Date()))
        do {
            let record = try await db.record(for: CKRecord.ID(recordName: gid))
            var info = (record["box"] as? Data).flatMap { try? GroupCrypto.open(GroupInfoPayload.self, from: $0, key: key) }
                ?? GroupInfoPayload(n: snapshots[gid]?.name ?? m.name, o: m.player)
            var goals = info.h ?? [:]
            goals[ws] = seconds
            // Son 10 hafta yeter
            let keep = goals.keys.sorted().suffix(10)
            info.h = goals.filter { keep.contains($0.key) }
            record["box"] = try GroupCrypto.seal(info, key: key)
            _ = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys, atomically: false)
        } catch {
            throw GroupError.from(error)
        }
        await refresh(gid)
    }

    /// Bu gruptaki oyuncu adını değiştir
    func renamePlayer(_ gid: String, to player: String) async throws {
        guard let m = memberships.first(where: { $0.id == gid }) else { return }
        engine.updateGroup(gid) { $0.player = player }
        if m.owner {
            try? await renameGroup(gid, to: snapshots[gid]?.name ?? m.name)
        }
        await pushMine()
        await refresh(gid)
    }

    /// ÇALIŞTIĞIMI GÖSTER
    func setLive(_ gid: String, _ on: Bool) {
        engine.updateGroup(gid) { $0.live = on }
        Task { @MainActor in
            await self.pushMine()
        }
    }

    // MARK: Grup rozetleri

    private func evaluateBadges(_ snap: Snapshot, membership m: GroupMembership) {
        let now = Date()
        let today = DayKey.key(now)
        let others = snap.members.filter { !$0.me }
        guard !others.isEmpty else { return }
        let mine = engine.dayTotals(at: now)
        // Çıkıştan (12 Aralık 2026) önceki günler sayılmaz
        let from = max(DayKey.add(today, -34), DayKey.key(ms: m.joined), ReleaseCut.day)

        // GÜNÜN BİRİNCİSİ: biten günlerde herkesten fazla
        var k = from
        while k < today {
            let t = mine[k] ?? 0
            if t >= 60 && others.allSatisfy({ ($0.payload.d[k] ?? 0) < t }) {
                engine.recordGroupBadge("gunbirinci", day: k)
            }
            k = DayKey.add(k, 1)
        }

        // HAFTANIN ŞAMPİYONU ve 4 HAFTA ŞAMPİYON: biten haftalarda herkesten fazla
        var ws = max(DayKey.weekStart(from), ReleaseCut.firstWeek)
        let thisWeek = DayKey.weekStart(today)
        while ws < thisWeek {
            let keys = StatsSnapshot.weekKeys(ws)
            let t = keys.reduce(0) { $0 + (mine[$1] ?? 0) }
            let beaten = others.allSatisfy { o in keys.reduce(0) { $0 + (o.payload.d[$1] ?? 0) } < t }
            if t >= 60 && beaten {
                let sunday = DayKey.add(ws, 6)
                engine.recordGroupBadge("haftasampiyon", day: sunday)
                if engine.recordGroupWin("\(snap.id)|\(ws)") >= 4 {
                    engine.recordGroupBadge("sampiyon4", day: sunday)
                }
            }
            ws = DayKey.add(ws, 7)
        }

        // BİRLİKTE ÇALIŞ: sen çalışırken gruptan biri de çalışıyor
        if engine.phase == .running && others.contains(where: { $0.liveStart(at: now) != nil }) {
            engine.recordGroupBadge("birlikte", day: today)
        }
    }

    /// GÜNÜN ŞAMPİYONU (1.4): son 35 günün biten günlerinde birinci olanı telefona yazar (profil sayfası için).
    /// Birinci: en az 1 dakika ve herkesten fazla çalışan; eşitlikte o gün birinci yok. Katıldığın günden
    /// öncesi yazılmaz. Geç gelen kayıtlar sonucu değiştirebileceği için günler 35 gün boyunca yeniden yazılır.
    private func archiveDays(_ snap: Snapshot, membership m: GroupMembership) {
        let now = Date()
        let today = DayKey.key(now)
        let from = max(DayKey.add(today, -34), DayKey.key(ms: m.joined), ReleaseCut.day)
        let mine = engine.dayTotals(at: now)
        var out: [String: String?] = [:]
        var k = from
        while k < today {
            var leader: (key: String, s: Int)? = nil
            var tie = false
            for member in snap.members {
                let s = member.me ? (mine[k] ?? 0) : (member.payload.d[k] ?? 0)
                guard s >= 60 else { continue }
                if let l = leader {
                    if s > l.s {
                        leader = (member.blockKey, s)
                        tie = false
                    } else if s == l.s {
                        tie = true
                    }
                } else {
                    leader = (member.blockKey, s)
                }
            }
            out.updateValue(tie ? nil : leader?.key, forKey: k)
            k = DayKey.add(k, 1)
        }
        engine.mergeGroupDays(snap.id, out)
    }

    /// GRUP TAKVİMİ: biten haftaları telefondaki arşive yazar (son 35 günün içinde tamamen kalan haftalar).
    /// Katıldığın haftadan öncesi yazılmaz.
    private func archiveWeeks(_ snap: Snapshot, membership m: GroupMembership) {
        let now = Date()
        let today = DayKey.key(now)
        let thisWeek = DayKey.weekStart(today)
        let oldest = DayKey.add(today, -34)
        let joinedDay = DayKey.key(ms: m.joined)
        let mine = engine.dayTotals(at: now)
        var ws = DayKey.weekStart(oldest)
        if ws < oldest {
            ws = DayKey.add(ws, 7)
        }
        // Çıkış haftası ve öncesi arşive yazılmaz
        ws = max(ws, ReleaseCut.firstWeek)
        while ws < thisWeek {
            let keys = StatsSnapshot.weekKeys(ws)
            if DayKey.add(ws, 6) >= joinedDay {
                var rows: [GroupWeekRow] = []
                for member in snap.members {
                    if member.me {
                        let secs = keys.reduce(0) { $0 + (mine[$1] ?? 0) }
                        rows.append(GroupWeekRow(id: member.id, b: member.blockKey, n: m.player, s: secs, me: true,
                                                 i: ShopChoice.currentKey("profil"), f: ShopChoice.currentKey("cerceve"),
                                                 u: ShopChoice.currentKey("unvan")))
                    } else {
                        let p = member.payload
                        let secs = keys.reduce(0) { $0 + (p.d[$1] ?? 0) }
                        rows.append(GroupWeekRow(id: member.id, b: member.blockKey, n: p.n, s: secs, me: nil,
                                                 i: p.i, f: p.f, u: p.u))
                    }
                }
                engine.mergeGroupWeek(GroupWeek(g: snap.id, w: ws, n: snap.name, rows: rows,
                                                h: TeamGoal.goal(ws, snap: snap, engine: engine)))
            }
            ws = DayKey.add(ws, 7)
        }
    }
}
