import SwiftUI

// PROFİL SAYFASI (1.4, şimdilik ARCADE): gruptaki birinin adına ya da PROFİLİM'e dokununca açılır.
// Profil simgesi, çerçeve ve unvan; HI-SCORE (en iyi gün); bu hafta gün gün; 3 rozetlik VİTRİN;
// haftanın ve günün şampiyonu sayıları (bu grupta). Başkasının bilgisi grubun şifreli kaydından gelir;
// 1.4'e geçmemiş birinin rekoru ve vitrini görünmez.

/// VİTRİN: kişinin seçtikleri (hâlâ kazanılmışsa); boş yerler en son kazanılanlarla dolar. En çok 3.
@MainActor
enum ProfileShowcase {
    private static var cache: (sig: String, ids: [String])?

    static func ids(_ engine: StopwatchEngine, now: Date = Date()) -> [String] {
        let d = engine.data
        // Rozetler kayıtlardan hesaplanır; değişebilecekleri her şey bu imzada
        let sig = [DayKey.key(now), "\(d.sessions.count)", "\(d.sessions.last?.at ?? 0)", "\(d.days.count)",
                   "\(d.groupBadges?.count ?? 0)", "\(d.done?.count ?? 0)", "\(d.shop?.owned?.count ?? 0)",
                   "\(d.lastBackup ?? 0)", "\(d.courses?.count ?? 0)", "\(d.goals?.count ?? 0)",
                   (d.showcase ?? []).joined(separator: ",")].joined(separator: "|")
        if let c = cache, c.sig == sig {
            return c.ids
        }
        let ids = pick(BadgeBook(engine.snapshot(at: now)), chosen: d.showcase ?? [])
        cache = (sig, ids)
        return ids
    }

    /// Kazanılmış (görünen) rozetler, rozet sayfasındaki sırayla
    static func earned(_ book: BadgeBook) -> [BadgeStatus] {
        book.sections.flatMap { $0.items }.filter { $0.earned != nil && !$0.hidden }
    }

    static func pick(_ book: BadgeBook, chosen: [String]) -> [String] {
        let have = Set(earned(book).map { $0.def.id })
        var out: [String] = []
        for id in chosen where have.contains(id) && !out.contains(id) {
            out.append(id)
        }
        for b in book.recent where out.count < 3 && !out.contains(b.def.id) {
            out.append(b.def.id)
        }
        return Array(out.prefix(3))
    }

    /// Rozetin tanımı (başkasının vitrini için)
    static func def(_ id: String) -> BadgeDef? {
        for g in BadgeCatalog.groups {
            if let d = g.badges.first(where: { $0.id == id }) {
                return d
            }
        }
        return nil
    }
}

/// Profilde gösterilenler
struct ProfileModel {
    let me: Bool
    let name: String
    let icon: String?
    let frame: String?
    let title: String?
    let live: Bool
    let crown: Bool
    let groupName: String
    let players: Int
    /// HI-SCORE: en iyi gün ve günü; eski sürümdeki biri için yok
    let best: Int?
    let bestDay: String?
    /// Bu hafta: pazartesiden pazara (saniye), bugünün sırası
    let week: [Int]
    let todayIndex: Int
    /// VİTRİN: rozet kimlikleri; eski sürümdeki biri için yok
    let showcase: [String]?
    let weekWins: Int
    let dayWins: Int
    /// DÜELLO (1.4): [kazandı, kaybetti, berabere]; eski sürümdeki biri için yok
    var duels: [Int]? = nil

    var weekTotal: Int {
        week.reduce(0, +)
    }

    /// Haftanın geçen günlerinin (bugün dahil) ortalaması
    var dailyAverage: Int {
        weekTotal / max(1, todayIndex + 1)
    }

    @MainActor
    static func make(id: String, snapshot: GroupSync.Snapshot?, membership m: GroupMembership, engine: StopwatchEngine,
                     blocked: Set<String>, now: Date) -> ProfileModel? {
        let board = GroupBoard(snapshot: snapshot, membership: m, engine: engine, weekly: true, now: now,
                               blocked: blocked)
        guard let row = board.rows.first(where: { $0.id == id }) else { return nil }
        let today = DayKey.key(now)
        let keys = StatsSnapshot.weekKeys(DayKey.weekStart(today))
        let todayIndex = keys.firstIndex(of: today) ?? 0

        var days: [String: Int]
        var best: Int?
        var bestDay: String?
        var showcase: [String]?
        var duels: [Int]?
        let member = snapshot?.members.first { row.me ? $0.me : $0.id == id }
        if row.me {
            days = engine.dayTotals(at: now)
            if let top = days.filter({ $0.value > 0 }).max(by: { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }) {
                best = top.value
                bestDay = top.key
            } else {
                best = 0
            }
            showcase = ProfileShowcase.ids(engine, now: now)
            duels = DuelCenter.record(gid: m.id, engine: engine)
        } else {
            let p = member?.payload
            days = p?.d ?? [:]
            if let s = member?.liveStart(at: now) {
                let dayStart = DayKey.nextDayStartMs(DayKey.add(today, -1))
                days[today, default: 0] += max(0, Int((now.ms - max(s, dayStart)) / 1000))
            }
            if let b = p?.b {
                best = b
                bestDay = p?.r
                // Süren gün rekoru geçtiyse
                if let t = days[today], t > b {
                    best = t
                    bestDay = today
                }
            }
            showcase = p?.v
            duels = p?.dr
        }
        let week = keys.map { days[$0] ?? 0 }

        // Şampiyonluklar: kişinin ENGELLE kimliği (sende kendi kaydın)
        let who = member?.blockKey
        var weekWins = 0
        for w in engine.groupWeeks(m.id) {
            let top = w.rows.filter { $0.s >= 60 }.sorted { $0.s > $1.s }
            guard let first = top.first, top.count < 2 || top[1].s < first.s else { continue }
            if (row.me && first.me == true) || (who != nil && (first.b ?? first.id) == who) {
                weekWins += 1
            }
        }
        var dayWins = 0
        if let who {
            let prefix = "\(m.id)|"
            dayWins = (engine.data.groupDays ?? [:]).filter { $0.key.hasPrefix(prefix) && $0.value == who }.count
        }

        return ProfileModel(me: row.me, name: row.name, icon: row.icon, frame: row.frame, title: row.title,
                            live: row.live, crown: row.crown, groupName: snapshot?.name ?? m.name,
                            players: board.rows.count, best: best, bestDay: bestDay, week: week,
                            todayIndex: todayIndex, showcase: showcase, weekWins: weekWins, dayWins: dayWins,
                            duels: duels)
    }

    /// "2026-12-19" → "19.12.2026"
    static func dateText(_ key: String) -> String {
        let p = DayKey.parts(key)
        return String(format: "%02d.%02d.%04d", p.d, p.m, p.y)
    }
}

// MARK: ARCADE

struct ProfileScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    /// Kimin profili: üyelik kaydı (kendin için membership.member)
    let memberID: String
    let onBack: () -> Void
    let onEdit: () -> Void

    private static let days = ["PZT", "SAL", "ÇAR", "PER", "CUM", "CMT", "PAZ"]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        BackLink(label: "GRUP", action: onBack)
                        Spacer()
                    }
                    if let p = ProfileModel.make(id: memberID, snapshot: groups.snapshots[membership.id],
                                                 membership: membership, engine: engine, blocked: groups.blocked,
                                                 now: context.date) {
                        content(p)
                    } else {
                        ArcadeNote(text: "Bu oyuncu artık grupta değil.")
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
    }

    @ViewBuilder
    private func content(_ p: ProfileModel) -> some View {
        ShadowText(text: p.me ? "PROFİLİM" : "OYUNCU", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            .padding(.bottom, 2)
        header(p)
        HStack(spacing: 10) {
            statBox("HI-SCORE", p.best.map { TimeText.hm($0) } ?? "-", Pal.yellow,
                    sub: p.best == nil ? "1.4 GEREKİR" : (p.bestDay.map { ProfileModel.dateText($0) } ?? "-"))
            statBox("BU HAFTA", TimeText.hm(p.weekTotal), .white, sub: "GÜNDE " + TimeText.hmShort(p.dailyAverage))
        }
        chart(p)
        showcase(p)
        HStack(spacing: 10) {
            champBox(label: "HAFTANIN ŞAMPİYONU", count: p.weekWins, color: Pal.yellow) {
                PixelArt(sprite: .crown, unit: 3, tint: Pal.yellow)
            }
            champBox(label: "GÜNÜN ŞAMPİYONU", count: p.dayWins, color: Pal.cyan) {
                Text("1.")
                    .font(.pixel(12))
                    .foregroundColor(Pal.cyan)
                    .frame(height: 15)
            }
        }
        if let d = p.duels, d.count == 3 {
            VStack(alignment: .leading, spacing: 10) {
                Text("DÜELLO")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                HStack(spacing: 10) {
                    duelBox("KAZANDI", d[0], Pal.green)
                    duelBox("KAYBETTİ", d[1], Pal.red)
                    duelBox("BERABERE", d[2], .white)
                }
            }
        }
    }

    private func duelBox(_ label: String, _ n: Int, _ color: Color) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(7))
                .foregroundColor(Pal.grey)
            Text(verbatim: "\(n)")
                .font(.pixel(14))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 9, leading: 4, bottom: 9, trailing: 4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Düello \(label.lowercased(with: Locale(identifier: "tr_TR"))): \(n)")
    }

    private func header(_ p: ProfileModel) -> some View {
        HStack(spacing: 16) {
            AvatarView(icon: p.icon, frame: p.frame, unit: 4)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    if p.me {
                        ShadowText(text: p.name, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    } else {
                        Text(verbatim: p.name)
                            .font(.pixel(14))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    if p.crown {
                        PixelArt(sprite: .crown, unit: 2, tint: Pal.yellow)
                            .accessibilityLabel("geçen haftanın birincisi")
                    }
                }
                if p.title != nil {
                    TitleTag(key: p.title)
                }
                if p.me {
                    Text(verbatim: "\(p.groupName) · \(p.players) OYUNCU")
                        .font(.pixel(7))
                        .foregroundColor(Pal.grey)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if p.live {
                    HStack(spacing: 8) {
                        LiveDot()
                        Text("ŞU AN ÇALIŞIYOR")
                            .font(.pixel(7))
                            .foregroundColor(Pal.green)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func statBox(_ label: String, _ value: String, _ color: Color, sub: String) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            Text(verbatim: value)
                .font(.pixel(14))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(verbatim: sub)
                .font(.pixel(7))
                .foregroundColor(Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
        .accessibilityElement(children: .combine)
    }

    // Bu hafta gün gün: bugün mavi, haftanın en iyi günü kırmızı çerçeveli
    private func chart(_ p: ProfileModel) -> some View {
        let top = p.week.max() ?? 0
        let bestIndex = top > 0 ? p.week.firstIndex(of: top) : nil
        return VStack(alignment: .leading, spacing: 10) {
            Text("GÜN GÜN")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    let v = p.week[i]
                    let future = i > p.todayIndex
                    let today = i == p.todayIndex
                    VStack(spacing: 5) {
                        Text(verbatim: future || v == 0 ? "-" : TimeText.hmShort(v))
                            .font(.pixel(7))
                            .foregroundColor(today ? Pal.cyan : (i == bestIndex ? Pal.yellow : (v == 0 ? Pal.grey : .white)))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        bar(v: v, top: top, today: today, best: i == bestIndex && !today)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 132, alignment: .bottom)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Text(Self.days[i])
                        .font(.pixel(7))
                        .foregroundColor(i == p.todayIndex ? Pal.cyan : Pal.grey)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .pixelBox(EdgeInsets(top: 9, leading: 7, bottom: 7, trailing: 7))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chartLabel(p))
    }

    private func bar(v: Int, top: Int, today: Bool, best: Bool) -> some View {
        let h: CGFloat = v > 0 && top > 0 ? max(4, 110 * CGFloat(v) / CGFloat(top)) : 3
        let face = v == 0 ? Pal.boxLine : (today ? Pal.cyan : Pal.yellow)
        let shade = today ? Color(rgb: 0x0e8fae) : Pal.yellowDim
        return Rectangle()
            .fill(face)
            .overlay(alignment: .trailing) {
                if v > 0 {
                    Rectangle()
                        .fill(shade)
                        .frame(width: 3)
                }
            }
            .frame(height: h)
            .overlay(Rectangle().strokeBorder(best ? Pal.red : .clear, lineWidth: 2))
    }

    private func chartLabel(_ p: ProfileModel) -> String {
        let parts = (0...p.todayIndex).map { i in "\(Self.days[i]) \(TimeText.hmShort(p.week[i]))" }
        return "Bu hafta gün gün: " + parts.joined(separator: ", ")
    }

    @ViewBuilder
    private func showcase(_ p: ProfileModel) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("VİTRİN")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                Spacer()
                if p.me {
                    Button(action: onEdit) {
                        Text("DÜZENLE >")
                            .font(.pixel(8))
                            .foregroundColor(Pal.cyan)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Vitrini düzenle")
                }
            }
            if let ids = p.showcase {
                let defs = Array(ids.compactMap { ProfileShowcase.def($0) }.prefix(3))
                if defs.isEmpty {
                    ArcadeNote(text: p.me ? "Henüz rozetin yok. Kazandığın rozetler burada görünür."
                                          : "Henüz vitrininde rozet yok.")
                } else {
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(defs, id: \.id) { d in
                            VStack(spacing: 8) {
                                CoinView(glyph: d.glyph, palette: d.tier.palette, unit: 3)
                                Text(verbatim: d.name)
                                    .font(.pixel(7))
                                    .foregroundColor(.white)
                                    .multilineTextAlignment(.center)
                                    .lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Rozet: \(d.name)")
                        }
                        ForEach(defs.count..<3, id: \.self) { _ in
                            Color.clear
                                .frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            } else {
                ArcadeNote(text: "Vitrinini görmek için Chronie'yi 1.4'e güncellemesi gerek.")
            }
        }
    }

    private func champBox<Icon: View>(label: String, count: Int, color: Color, @ViewBuilder icon: () -> Icon) -> some View {
        VStack(spacing: 8) {
            icon()
            Text(verbatim: label)
                .font(.pixel(7))
                .foregroundColor(Pal.red)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "×\(count)")
                .font(.pixel(14))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(count) kez")
    }
}

/// VİTRİNİ DÜZENLE: önce bir yer seçilir, sonra kazanılmış bir rozete dokunulur
struct ShowcaseEditScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    @State private var earned: [BadgeStatus] = []
    @State private var slots: [String] = []
    @State private var active = 0
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "PROFİL", action: onBack)
                    Spacer()
                }
                ShadowText(text: "VİTRİNİ DÜZENLE", size: 12, color: Pal.yellow, shadow: Pal.red, offset: 2)
                if loaded && earned.isEmpty {
                    ArcadeNote(text: "Henüz rozet kazanmadın. Kazandığın rozetleri burada vitrinine koyabilirsin.")
                        .padding(.horizontal, 4)
                } else {
                    Text("Önce bir yer seç, sonra aşağıdan rozetine dokun.")
                        .font(.pixel(7))
                        .foregroundColor(Pal.grey)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                    slotRow
                    Text(verbatim: "KAZANDIĞIN ROZETLER · \(earned.count)")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 10) {
                        ForEach(earned, id: \.def.id) { b in
                            badgeButton(b)
                        }
                    }
                    Button("KAYDET") {
                        engine.setShowcase(slots)
                        onBack()
                    }
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .padding(.top, 8)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            guard !loaded else { return }
            let now = Date()
            earned = ProfileShowcase.earned(BadgeBook(engine.snapshot(at: now)))
            slots = ProfileShowcase.ids(engine, now: now)
            active = min(slots.count, 2)
            loaded = true
        }
    }

    private var slotRow: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                let def = i < slots.count ? ProfileShowcase.def(slots[i]) : nil
                Button {
                    active = min(i, slots.count)
                } label: {
                    VStack(spacing: 8) {
                        Text(verbatim: "\(i + 1). YER")
                            .font(.pixel(7))
                            .foregroundColor(i == active ? Pal.yellow : Pal.grey)
                        if let def {
                            CoinView(glyph: def.glyph, palette: def.tier.palette, unit: 2.5)
                            Text(verbatim: def.name)
                                .font(.pixel(6))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .lineSpacing(3)
                                .lineLimit(2)
                                .minimumScaleFactor(0.7)
                        } else {
                            CoinView(glyph: "?", palette: .w, on: false, unit: 2.5)
                            Text("BOŞ")
                                .font(.pixel(6))
                                .foregroundColor(Pal.grey)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 112)
                    .padding(.horizontal, 2)
                    .background(Pal.boxBG)
                    .overlay(Rectangle().strokeBorder(i == active ? Pal.yellow : Pal.boxLine, lineWidth: 3))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(i + 1). yer: \(def?.name ?? "boş")")
                .accessibilityAddTraits(i == active ? .isSelected : [])
            }
        }
    }

    private func badgeButton(_ b: BadgeStatus) -> some View {
        let id = b.def.id
        let inSlot = slots.firstIndex(of: id)
        let here = inSlot == active
        return Button {
            place(id)
        } label: {
            VStack(spacing: 5) {
                CoinView(glyph: b.def.glyph, palette: b.palette, unit: 2)
                    .padding(3)
                    .overlay(Rectangle().strokeBorder(here ? Pal.yellow : (inSlot != nil ? Pal.boxLine : .clear),
                                                      lineWidth: 2))
                Text(verbatim: b.def.name)
                    .font(.pixel(6))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(minHeight: 20, alignment: .top)
            }
            .opacity(inSlot != nil && !here ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rozet: \(b.def.name)")
        .accessibilityAddTraits(inSlot != nil ? .isSelected : [])
    }

    /// Seçili yere koyar; rozet başka bir yerdeyse yerler değişir. Sonra sıradaki yer seçilir.
    private func place(_ id: String) {
        var next = slots
        let i = min(active, next.count)
        if i == next.count {
            guard !next.contains(id) else { return }
            next.append(id)
        } else {
            if let other = next.firstIndex(of: id) {
                next[other] = next[i]
            }
            next[i] = id
        }
        slots = Array(next.prefix(3))
        active = min((i + 1) % 3, slots.count)
    }
}
