import SwiftUI

// GRUP TAKVİMİ ve HAFTANIN SONUÇLARI (1.3). Biten haftalar GroupSync.archiveWeeks ile telefona yazılır.
// Pazartesi (ya da haftanın ilk açılışında) her grup için geçen haftanın sonuçları bir kez tam ekran gösterilir;
// GRUP sekmesindeki GEÇMİŞ HAFTALAR'da bütün biten haftalar durur.

/// Gösterilecek hafta: grup ve pazartesi
struct GroupWeekRef: Identifiable, Equatable {
    let gid: String
    let ws: String

    var id: String { gid + "|" + ws }
}

/// Bir haftanın sıralaması
struct GroupWeekBoard {
    let week: GroupWeek
    /// Süreye göre sıralı (ENGELLE ile gizlenenler hariç)
    let rows: [GroupWeekRow]
    /// Senin sıran (1'den); listede yoksan nil
    let myRank: Int?
    let mySeconds: Int
    /// Grubun toplamı
    let total: Int
    /// Bir önceki haftadaki süren (arşivde varsa)
    let myPrevious: Int?

    @MainActor
    init(week: GroupWeek, engine: StopwatchEngine, blocked: Set<String>) {
        self.week = week
        let visible = week.rows.filter { $0.me == true || !blocked.contains($0.b ?? $0.id) }
        let sorted = visible.sorted {
            if $0.s != $1.s { return $0.s > $1.s }
            if ($0.me ?? false) != ($1.me ?? false) { return $0.me ?? false }
            return $0.n < $1.n
        }
        let i = sorted.firstIndex { $0.me == true }
        rows = sorted
        myRank = i.map { $0 + 1 }
        mySeconds = i.map { sorted[$0].s } ?? 0
        total = sorted.reduce(0) { $0 + $1.s }
        let prev = engine.groupWeek(week.g, DayKey.add(week.w, -7))
        myPrevious = prev?.rows.first { $0.me == true }?.s
    }

    /// Senin birinciliğin (sürenle birlikte; boş haftada sayılmaz)
    var iWon: Bool {
        myRank == 1 && mySeconds >= 60
    }
}

/// Sonuç penceresi: her grup için geçen hafta bir kez
@MainActor
enum GroupResults {
    private static func key(_ gid: String) -> String {
        "grup.sonucGosterildi." + gid
    }

    /// Gösterilmemiş geçen hafta sonucu (arşivde varsa ve biri en az 1 dakika çalıştıysa)
    static func pending(_ engine: StopwatchEngine, now: Date) -> GroupWeekRef? {
        let last = DayKey.add(DayKey.weekStart(DayKey.key(now)), -7)
        for m in engine.groups {
            let seen = UserDefaults.standard.string(forKey: key(m.id)) ?? ""
            guard seen < last else { continue }
            if let w = engine.groupWeek(m.id, last), w.rows.contains(where: { $0.s >= 60 }) {
                return GroupWeekRef(gid: m.id, ws: last)
            }
        }
        return nil
    }

    static func markShown(_ ref: GroupWeekRef) {
        UserDefaults.standard.set(ref.ws, forKey: key(ref.gid))
    }
}

// MARK: ARCADE

/// Bir haftanın sonuçları: kürsü, tam sıralama ve özet. `onClose` varsa HAFTANIN SONUÇLARI penceresidir (TAMAM ile
/// kapanır), yoksa GEÇMİŞ HAFTALAR'dan açılmış sayfadır (geri bağlantısıyla).
struct GroupWeekScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let ref: GroupWeekRef
    var onBack: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil

    var body: some View {
        ScrollView {
            if let week = engine.groupWeek(ref.gid, ref.ws) {
                content(GroupWeekBoard(week: week, engine: engine, blocked: groups.blocked))
            } else {
                VStack(spacing: 16) {
                    if let onBack {
                        HStack {
                            BackLink(label: "GEÇMİŞ HAFTALAR", action: onBack)
                            Spacer()
                        }
                    }
                    Text("BU HAFTANIN KAYDI YOK")
                        .font(.pixel(9))
                        .foregroundColor(Pal.grey)
                        .padding(.top, 40)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func content(_ board: GroupWeekBoard) -> some View {
        VStack(spacing: 14) {
            if let onBack {
                HStack {
                    BackLink(label: "GEÇMİŞ HAFTALAR", action: onBack)
                    Spacer()
                }
            }
            VStack(spacing: 10) {
                ShadowText(text: onClose == nil ? "HAFTA SONUCU" : "HAFTANIN SONUÇLARI", size: 15, color: Pal.yellow,
                           shadow: Pal.red, offset: 2)
                Text(verbatim: board.week.n)
                    .font(.pixel(10))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(verbatim: DayFormat.weekRange(board.week.w))
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            .padding(.top, onBack == nil ? 10 : 0)
            .accessibilityElement(children: .combine)
            if board.iWon {
                Text("TEBRİKLER, BU HAFTANIN BİRİNCİSİ SENSİN!")
                    .font(.pixel(8))
                    .foregroundColor(Pal.green)
                    .multilineTextAlignment(.center)
            }
            if let h = board.week.h {
                let all = board.week.rows.reduce(0) { $0 + $1.s }
                let won = all >= h
                let boss = Boss.of(board.week.w)
                HStack(spacing: 12) {
                    BossArt(boss: boss, defeated: won, cell: boss.big ? 2.5 : 3)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: boss.name)
                            .font(.pixel(7))
                            .foregroundColor(Pal.grey)
                        Text(won ? "TAKIM HEDEFİ TAMAM!" : "TAKIM HEDEFİ KAÇTI")
                            .font(.pixel(9))
                            .foregroundColor(won ? Pal.green : Color(rgb: 0xff8c5a))
                        Text(verbatim: "\(TimeText.hmShort(all)) / \(TeamGoal.hours(h))")
                            .font(.pixel(8))
                            .foregroundColor(.white)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14))
                .accessibilityElement(children: .combine)
            }
            podium(board)
                .padding(.top, 4)
            HStack(spacing: 10) {
                stat("SIRAN", board.myRank.map { "\($0)." } ?? "-", Pal.yellow)
                stat("SÜREN", TimeText.hmShort(board.mySeconds), .white)
                stat("GRUP", TimeText.hmShort(board.total), Pal.cyan)
            }
            if let prev = board.myPrevious {
                let diff = board.mySeconds - prev
                Text(verbatim: "ÖNCEKİ HAFTAYA GÖRE " + (diff >= 0 ? "+" : "-") + TimeText.hmShort(abs(diff)))
                    .font(.pixel(8))
                    .foregroundColor(diff >= 0 ? Pal.green : Color(rgb: 0xff8c5a))
            }
            VStack(spacing: 2) {
                HStack(spacing: 8) {
                    Text("SIRA").frame(width: 44, alignment: .leading)
                    Text("OYUNCU").frame(maxWidth: .infinity, alignment: .leading)
                    Text("SÜRE")
                }
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
                ForEach(Array(board.rows.enumerated()), id: \.element.id) { i, row in
                    rankRow(i, row)
                }
            }
            if let onClose {
                Button("TAMAM", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .padding(.top, 6)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    /// İlk üç: ortada birinci (en yüksek basamak), solda ikinci, sağda üçüncü
    @ViewBuilder
    private func podium(_ board: GroupWeekBoard) -> some View {
        let top = Array(board.rows.prefix(3).enumerated()).filter { $0.element.s >= 60 }
        if !top.isEmpty {
            let order = [1, 0, 2].compactMap { i in top.first { $0.offset == i } }
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(order, id: \.element.id) { item in
                    podiumColumn(item.offset, item.element)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func podiumColumn(_ i: Int, _ row: GroupWeekRow) -> some View {
        let color = GroupBoard.color(i)
        let height: CGFloat = i == 0 ? 84 : (i == 1 ? 60 : 44)
        return VStack(spacing: 6) {
            if i == 0 {
                PixelArt(sprite: .crown, unit: 3, tint: Pal.yellow)
            }
            AvatarView(icon: row.i, frame: row.f, unit: i == 0 ? 2.5 : 2)
            Text(verbatim: row.n)
                .font(.pixel(8))
                .foregroundColor(row.me == true ? Pal.yellow : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: TimeText.hmShort(row.s))
                .font(.pixel(9))
                .foregroundColor(color)
            ZStack {
                Rectangle()
                    .fill(color.opacity(0.18))
                Rectangle()
                    .strokeBorder(color, lineWidth: 3)
                Text(verbatim: "\(i + 1)")
                    .font(.pixel(18))
                    .foregroundColor(color)
            }
            .frame(height: height)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(i + 1). \(row.n), \(TimeText.hmShort(row.s))")
    }

    private func stat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            Text(verbatim: value)
                .font(.pixel(12))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
        .accessibilityElement(children: .combine)
    }

    private func rankRow(_ i: Int, _ row: GroupWeekRow) -> some View {
        let c = GroupBoard.color(i)
        let me = row.me == true
        return HStack(spacing: 8) {
            Text(verbatim: GroupBoard.ordinal(i + 1))
                .foregroundColor(c)
                .frame(width: 44, alignment: .leading)
            AvatarView(icon: row.i, frame: row.f, unit: 4.0 / 3.0)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(verbatim: row.n)
                        .foregroundColor(me ? Pal.yellow : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if me {
                        MeTag()
                    }
                }
                if row.u != nil {
                    TitleTag(key: row.u)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: TimeText.hmShort(row.s))
                .foregroundColor(c)
                .fixedSize()
        }
        .font(.pixel(10))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .background(me ? Pal.yellow.opacity(0.08) : Color.clear)
        .overlay(Rectangle().strokeBorder(me ? Pal.yellow : Color.clear, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

/// GEÇMİŞ HAFTALAR: grubun biten haftaları, yeniden eskiye. Satıra dokununca o haftanın sıralaması açılır.
struct GroupHistoryScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onBack: () -> Void
    let onWeek: (String) -> Void

    var body: some View {
        let weeks = engine.groupWeeks(membership.id)
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    BackLink(label: "GRUP", action: onBack)
                    Spacer()
                }
                VStack(spacing: 10) {
                    ShadowText(text: "GEÇMİŞ HAFTALAR", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    Text(verbatim: groups.snapshots[membership.id]?.name ?? membership.name)
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                        .lineLimit(1)
                }
                .padding(.bottom, 4)
                if weeks.isEmpty {
                    ArcadeNote(text: "Henüz biten bir hafta yok. Her pazartesi geçen hafta buraya eklenir: kim kaç saat "
                               + "çalıştı, kaçıncı oldu.")
                        .padding(.horizontal, 4)
                } else {
                    VStack(spacing: 8) {
                        ForEach(weeks, id: \.w) { w in
                            weekRow(GroupWeekBoard(week: w, engine: engine, blocked: groups.blocked))
                        }
                    }
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    private func weekRow(_ board: GroupWeekBoard) -> some View {
        let first = board.rows.first
        return Button {
            onWeek(board.week.w)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: DayFormat.weekRange(board.week.w))
                        .font(.pixel(9))
                        .foregroundColor(.white)
                    HStack(spacing: 6) {
                        PixelArt(sprite: .crown, unit: 2, tint: Pal.yellow)
                        Text(verbatim: (first?.n ?? "-") + " " + TimeText.hmShort(first?.s ?? 0))
                            .font(.pixel(8))
                            .foregroundColor(Pal.yellow)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 8) {
                    Text("SIRAN")
                        .font(.pixel(7))
                        .foregroundColor(Pal.red)
                    Text(verbatim: board.myRank.map { "\($0)/\(board.rows.count)" } ?? "-")
                        .font(.pixel(11))
                        .foregroundColor(board.myRank == 1 ? Pal.yellow : Pal.cyan)
                }
                PixelArt(sprite: .icBack, unit: 2, tint: Pal.grey)
                    .scaleEffect(x: -1, y: 1)
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(DayFormat.weekRange(board.week.w)). Birinci \(first?.n ?? ""), "
                            + "\(TimeText.hmShort(first?.s ?? 0)). Senin sıran \(board.myRank.map { "\($0)" } ?? "yok").")
        .accessibilityAddTraits(.isButton)
    }
}

/// HAFTANIN SONUÇLARI penceresi: ekranı kaplar (şimdilik her temada ARCADE görünümü)
struct GroupWeekResultOverlay: View {
    let ref: GroupWeekRef
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            StarField()
            GroupWeekScreen(ref: ref, onClose: onClose)
                .padding(.horizontal, 16)
        }
        .preferredColorScheme(.dark)
    }
}
