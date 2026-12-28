import SwiftUI

/// GRUP sekmesi: grup yokken tanıtım, varsa sıralama, grup ayarları ya da GEÇMİŞ HAFTALAR
struct GroupTab: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let onDialog: (AppDialog) -> Void
    /// DÜELLO ekranındaki KRONOMETREYE GİT
    var onStopwatch: () -> Void = {}
    @State var settings = false
    /// GEÇMİŞ HAFTALAR açık mı; açıksa seçili hafta (pazartesi)
    @State var history = false
    @State var historyWeek: String? = nil
    /// PROFİL (1.4): açık profilin üyelik kaydı; VİTRİNİ DÜZENLE açık mı
    @State var profile: String? = nil
    @State var showcaseEdit = false
    /// DÜELLO (1.4): sayfa açık mı; içinde açık alt sayfa
    @State var duelOpen = false
    @State var duelPage: DuelPage? = nil

    var body: some View {
        let list = engine.groups
        Group {
            if list.isEmpty {
                GroupEmptyScreen(onCreate: { onDialog(.groupCreate) })
            } else {
                let index = list.firstIndex { $0.id == groups.selectedID } ?? 0
                let current = list[index]
                NavLayer(open: settings || history || profile != nil || duelOpen,
                         swipe: historyWeek == nil && !showcaseEdit && duelPage == nil,
                         onBack: { settings = false; history = false; profile = nil; duelOpen = false; duelPage = nil }) {
                    GroupRankScreen(membership: current, index: index, count: list.count,
                                    onMove: { step in
                                        let i = min(max(0, index + step), list.count - 1)
                                        groups.selectedID = list[i].id
                                    },
                                    onSettings: { settings = true },
                                    onHistory: { history = true },
                                    onGoal: { onDialog(.groupGoal(current.id)) },
                                    onProfile: { profile = $0 },
                                    onDuel: { duelOpen = true })
                } top: {
                    if duelOpen {
                        DuelHubScreen(membership: current, page: $duelPage,
                                      onBack: { duelOpen = false; duelPage = nil }, onStopwatch: onStopwatch)
                    } else if let who = profile {
                        NavLayer(open: showcaseEdit, onBack: { showcaseEdit = false }) {
                            ProfileScreen(membership: current, memberID: who, onBack: { profile = nil },
                                          onEdit: { showcaseEdit = true })
                        } top: {
                            if showcaseEdit {
                                ShowcaseEditScreen(onBack: { showcaseEdit = false })
                            }
                        }
                    } else if settings {
                        GroupSettingsScreen(membership: current, onBack: { settings = false }, onDialog: onDialog)
                    } else {
                        NavLayer(open: historyWeek != nil, onBack: { historyWeek = nil }) {
                            GroupHistoryScreen(membership: current, onBack: { history = false },
                                               onWeek: { historyWeek = $0 })
                        } top: {
                            if let ws = historyWeek {
                                GroupWeekScreen(ref: GroupWeekRef(gid: current.id, ws: ws), onBack: { historyWeek = nil })
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: list.count) { _, _ in
            // Gruptan çıkınca ya da grup silinince sıralamaya dön
            settings = false
            history = false
            historyWeek = nil
            profile = nil
            showcaseEdit = false
            duelOpen = false
            duelPage = nil
        }
    }
}

/// HENÜZ GRUBUN YOK
struct GroupEmptyScreen: View {
    let onCreate: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    ShadowText(text: "GRUP", size: 18, color: Pal.yellow, shadow: Pal.red, offset: 3)
                    Text("BİRLİKTE ÇALIŞ")
                        .font(.pixel(8))
                        .foregroundColor(Pal.cyan)
                }
                PixelArt(sprite: .players, unit: 8)
                    .padding(.vertical, 8)
                    .accessibilityHidden(true)
                VStack(spacing: 12) {
                    Text("HENÜZ GRUBUN YOK")
                        .font(.pixel(10))
                        .foregroundColor(.white)
                    HelpText(text: "Grup kur, davet bağlantısını arkadaşlarına gönder. Kim kaç saat çalıştı, kaçıncı oldu, her gün birlikte görün.")
                }
                HStack(spacing: 8) {
                    step("1", "KUR")
                    step("2", "DAVET ET")
                    step("3", "YARIŞ")
                }
                Button("GRUP KUR", action: onCreate)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                VStack(alignment: .leading, spacing: 8) {
                    Text("DAVET Mİ ALDIN?")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                    Text(verbatim: "Sana gelen bağlantıya dokun, açılan pencerede adını yaz ve gruba katıl.")
                        .font(.custom("VT323-Regular", fixedSize: 19))
                        .foregroundColor(Color(rgb: 0xb8b8d0))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pixelBox(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                .accessibilityElement(children: .combine)
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .background(StarField().ignoresSafeArea())
    }

    private func step(_ n: String, _ label: String) -> some View {
        VStack(spacing: 10) {
            ShadowText(text: n, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 12, leading: 4, bottom: 12, trailing: 4))
        .accessibilityElement(children: .combine)
    }
}

/// Yeşil "şu an çalışıyor" noktası
struct LiveDot: View {
    var body: some View {
        Rectangle()
            .fill(Pal.green)
            .frame(width: 7, height: 7)
            .shadow(color: Pal.green, radius: 3)
            .accessibilityLabel("şu an çalışıyor")
    }
}

/// Sarı SEN etiketi
struct MeTag: View {
    var body: some View {
        Text("SEN")
            .font(.pixel(8))
            .foregroundColor(Color(rgb: 0x2a1f00))
            .padding(.horizontal, 3)
            .padding(.vertical, 2)
            .background(Pal.yellow)
    }
}

/// Sıralama hesapları: bugün ya da bu hafta
struct GroupBoard {
    struct Row: Identifiable {
        let id: String
        let name: String
        let seconds: Int
        let live: Bool
        let crown: Bool
        let me: Bool
        /// Profil simgesi, çerçevesi ve grup unvanı (dükkândan)
        var icon: String? = nil
        var frame: String? = nil
        var title: String? = nil
    }

    let rows: [Row]
    let rank: Int
    let leader: Bool
    /// Lidere (ya da lider sensen 2.'ye) fark
    let gap: Int?

    /// blocked: ENGELLE ile gizlenen kişiler sıralamada görünmez.
    @MainActor
    init(snapshot: GroupSync.Snapshot?, membership m: GroupMembership, engine: StopwatchEngine, weekly: Bool, now: Date,
         blocked: Set<String> = []) {
        let today = DayKey.key(now)
        let dayStart = DayKey.nextDayStartMs(DayKey.add(today, -1))
        let ws = DayKey.weekStart(today)
        let week = StatsSnapshot.weekKeys(ws)
        let lastWeek = StatsSnapshot.weekKeys(DayKey.add(ws, -7))
        let mine = engine.dayTotals(at: now)
        let myLive = engine.phase == .running && (m.live ?? true)

        struct Entry {
            let id: String
            let name: String
            let seconds: Int
            let lastWeek: Int
            let live: Bool
            let me: Bool
            var icon: String? = nil
            var frame: String? = nil
            var title: String? = nil
        }
        var entries: [Entry] = []
        let members = snapshot?.members ?? []
        for member in members where !member.me && !blocked.contains(member.blockKey) {
            let d = member.payload.d
            var live = 0
            if let s = member.liveStart(at: now) {
                live = max(0, Int((now.ms - max(s, dayStart)) / 1000))
            }
            let weekSum = week.reduce(0) { $0 + (d[$1] ?? 0) }
            let daySum = d[today] ?? 0
            let total = (weekly ? weekSum : daySum) + live
            let previous = lastWeek.reduce(0) { $0 + (d[$1] ?? 0) }
            entries.append(Entry(id: member.id, name: member.payload.n, seconds: total, lastWeek: previous,
                                 live: member.liveStart(at: now) != nil, me: false, icon: member.payload.i,
                                 frame: member.payload.f, title: member.payload.u))
        }
        let myWeek = week.reduce(0) { $0 + (mine[$1] ?? 0) }
        let myDay = mine[today] ?? 0
        let myPrevious = lastWeek.reduce(0) { $0 + (mine[$1] ?? 0) }
        entries.append(Entry(id: m.member, name: m.player, seconds: weekly ? myWeek : myDay, lastWeek: myPrevious,
                             live: myLive, me: true, icon: ShopChoice.currentKey("profil"),
                             frame: ShopChoice.currentKey("cerceve"), title: ShopChoice.currentKey("unvan")))

        let crownID = entries.filter { $0.lastWeek >= 60 }.max { $0.lastWeek < $1.lastWeek }?.id
        let sorted = entries.sorted {
            if $0.seconds != $1.seconds { return $0.seconds > $1.seconds }
            if $0.me != $1.me { return $0.me }
            return $0.name < $1.name
        }
        rows = sorted.map {
            Row(id: $0.id, name: $0.name, seconds: $0.seconds, live: $0.live, crown: $0.id == crownID, me: $0.me,
                icon: $0.icon, frame: $0.frame, title: $0.title)
        }
        let i = sorted.firstIndex { $0.me } ?? 0
        rank = i + 1
        leader = i == 0
        if sorted.count < 2 {
            gap = nil
        } else if i == 0 {
            gap = sorted[0].seconds - sorted[1].seconds
        } else {
            gap = sorted[0].seconds - sorted[i].seconds
        }
    }

    static func ordinal(_ n: Int) -> String {
        let suffix: String
        if (11...13).contains(n % 100) {
            suffix = "TH"
        } else {
            switch n % 10 {
            case 1: suffix = "ST"
            case 2: suffix = "ND"
            case 3: suffix = "RD"
            default: suffix = "TH"
            }
        }
        return "\(n)\(suffix)"
    }

    static func color(_ i: Int) -> Color {
        switch i {
        case 0: return Pal.yellow
        case 1: return .white
        case 2: return Color(rgb: 0xff8c5a)
        default: return Pal.cyan
        }
    }
}

/// BUGÜN / BU HAFTA sıralaması
struct GroupRankScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let index: Int
    let count: Int
    let onMove: (Int) -> Void
    let onSettings: () -> Void
    let onHistory: () -> Void
    @State var weekly = false
    /// TAKIM HEDEFİ'ni değiştir (kurucu)
    var onGoal: () -> Void = {}
    /// PROFİL (1.4): birinin profilini aç (üyelik kaydı)
    var onProfile: (String) -> Void = { _ in }
    /// DÜELLO (1.4)
    var onDuel: () -> Void = {}

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                page(now: context.date)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await groups.refresh(membership.id)
            }
        }
        .task(id: membership.id) { @MainActor in
            while !Task.isCancelled {
                await groups.refresh(membership.id)
                try? await Task.sleep(nanoseconds: 30_000_000_000)
            }
        }
    }

    private func page(now: Date) -> some View {
        let snap = groups.snapshots[membership.id]
        let board = GroupBoard(snapshot: snap, membership: membership, engine: engine, weekly: weekly, now: now,
                               blocked: groups.blocked)
        let today = DayKey.key(now)
        let subtitle: String
        if snap == nil {
            subtitle = groups.offline ? "ÇEVRİMDIŞI" : "YÜKLENİYOR..."
        } else if weekly {
            subtitle = DayFormat.weekRange(DayKey.weekStart(today)) + " · PAZARTESİDEN BERİ"
        } else {
            subtitle = DayFormat.long(today) + (groups.offline ? " · ÇEVRİMDIŞI" : " · CANLI")
        }
        return VStack(spacing: 14) {
            HStack {
                ArrowButton(forward: false, enabled: index > 0) { onMove(-1) }
                    .accessibilityLabel("Önceki grup")
                Spacer(minLength: 8)
                VStack(spacing: 8) {
                    ShadowText(text: snap?.name ?? membership.name, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    Text(verbatim: "\(board.rows.count) OYUNCU · GRUP \(index + 1)/\(count)")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
                Spacer(minLength: 8)
                ArrowButton(forward: true, enabled: index < count - 1) { onMove(1) }
                    .accessibilityLabel("Sonraki grup")
            }
            HStack(spacing: 10) {
                SegmentButton(label: "BUGÜN", on: !weekly) { weekly = false }
                SegmentButton(label: "BU HAFTA", on: weekly) { weekly = true }
            }
            Text(verbatim: subtitle)
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
            if weekly, let snap {
                TeamGoalBox(snap: snap, owner: membership.owner, now: now, onEdit: onGoal)
            }
            HStack(spacing: 10) {
                statBox("SIRAN", "\(board.rank).", Pal.yellow)
                if board.leader {
                    statBox("2.'YE FARK", board.gap.map { "+" + TimeText.hmShort($0) } ?? "-", Pal.green)
                } else {
                    statBox("LİDERE", board.gap.map { TimeText.hmShort($0) } ?? "-", .white)
                }
            }
            VStack(spacing: 2) {
                HStack(spacing: 8) {
                    Text("SIRA").frame(width: 52, alignment: .leading)
                    Text("OYUNCU").frame(maxWidth: .infinity, alignment: .leading)
                    Text("SÜRE")
                }
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
                ForEach(Array(board.rows.enumerated()), id: \.element.id) { i, row in
                    Button {
                        onProfile(row.id)
                    } label: {
                        rankRow(i, row)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Profili açar")
                }
            }
            Text("Bir oyuncuya dokun: profili açılır.")
                .font(.pixel(7))
                .foregroundColor(Pal.cyan)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
            HStack(spacing: 10) {
                LiveDot()
                Text("ŞU AN ÇALIŞIYOR")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityHidden(true)
            Button {
                onProfile(membership.member)
            } label: {
                HStack(spacing: 10) {
                    AvatarView(icon: ShopChoice.currentKey("profil"), frame: ShopChoice.currentKey("cerceve"), unit: 1)
                    Text("PROFİLİM")
                }
            }
            .buttonStyle(PillButtonStyle(kind: .primary))
            .accessibilityLabel("Profilim: rekorun, haftan, vitrinin ve şampiyonlukların")
            let duelCount = DuelCenter.inbox(gid: membership.id, engine: engine, now: now)
            Button(action: onDuel) {
                HStack(spacing: 10) {
                    Text("DÜELLO")
                    if duelCount > 0 {
                        Text(verbatim: "\(duelCount)")
                            .font(.pixel(8))
                            .foregroundColor(Color(rgb: 0x2a1f00))
                            .padding(.horizontal, 5)
                            .frame(minWidth: 22, minHeight: 22)
                            .background(Pal.yellow)
                    }
                }
            }
            .buttonStyle(PillButtonStyle(kind: .danger))
            .accessibilityLabel(duelCount > 0 ? "Düello, \(duelCount) yeni" : "Düello")
            Button(action: onHistory) {
                HStack(spacing: 10) {
                    PixelArt(sprite: .icCal, unit: 2, tint: Pal.yellow)
                    Text("GEÇMİŞ HAFTALAR")
                }
            }
            .buttonStyle(PillButtonStyle(kind: .secondary))
            .accessibilityLabel("Geçmiş haftalar: kim kaç saat çalıştı, kaçıncı oldu")
            ShareLink(item: GroupSync.inviteURL(membership),
                      message: Text(verbatim: "Chronie'de \(snap?.name ?? membership.name) grubuma katıl:")) {
                HStack(spacing: 10) {
                    PixelArt(sprite: .share, unit: 2, tint: Color(rgb: 0xd8d8f0))
                    Text("DAVET ET")
                }
            }
            .buttonStyle(PillButtonStyle(kind: .secondary))
            Button(action: onSettings) {
                HStack(spacing: 8) {
                    PixelArt(sprite: .gear, unit: 2, tint: Pal.grey)
                    Text("GRUP AYARLARI")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    private func statBox(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            Text(verbatim: value)
                .font(.pixel(14))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
        .accessibilityElement(children: .combine)
    }

    private func rankRow(_ i: Int, _ row: GroupBoard.Row) -> some View {
        let c = GroupBoard.color(i)
        return HStack(spacing: 8) {
            Text(verbatim: GroupBoard.ordinal(i + 1))
                .foregroundColor(c)
                .frame(width: 44, alignment: .leading)
            AvatarView(icon: row.icon, frame: row.frame, unit: 4.0 / 3.0)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(verbatim: row.name)
                        .foregroundColor(row.me ? Pal.yellow : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if row.crown {
                        PixelArt(sprite: .crown, unit: 2, tint: Pal.yellow)
                            .accessibilityLabel("geçen haftanın birincisi")
                    }
                    if row.live {
                        LiveDot()
                    }
                    if row.me {
                        MeTag()
                    }
                }
                if row.title != nil {
                    TitleTag(key: row.title)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: TimeText.hmShort(row.seconds))
                .foregroundColor(c)
                .fixedSize()
        }
        .font(.pixel(10))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .background(row.me ? Pal.yellow.opacity(0.08) : Color.clear)
        .overlay(Rectangle().strokeBorder(row.me ? Pal.yellow : Color.clear, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

/// BUGÜN / BU HAFTA düğmesi
struct SegmentButton: View {
    let label: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: label)
                .font(.pixel(9))
                .foregroundColor(on ? Color(rgb: 0x2a1f00) : Pal.grey)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(on ? Pal.yellow : Pal.boxBG)
                .overlay(Rectangle().strokeBorder(on ? Pal.yellow : Pal.boxLine, lineWidth: 3))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : [])
    }
}

/// Piksel açma/kapama anahtarı
struct PixelSwitch: View {
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PixelArt(sprite: on ? .switchOn : .switchOff, unit: 2)
                .frame(width: 44, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(on ? "açık" : "kapalı")
        .accessibilityAddTraits(.isToggle)
    }
}

/// GRUP AYARLARI
struct GroupSettingsScreen: View {
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let snap = groups.snapshots[membership.id]
        let members = (snap?.members ?? []).sorted {
            if $0.founder != $1.founder { return $0.founder }
            if $0.me != $1.me { return $0.me }
            return $0.payload.n < $1.payload.n
        }
        let live = membership.live ?? true
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "GRUP", action: onBack)
                    Spacer()
                }
                ShadowText(text: "GRUP AYARLARI", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                VStack(spacing: 0) {
                    editRow("GRUP ADI", snap?.name ?? membership.name, editable: membership.owner) {
                        onDialog(.groupEdit(membership.id, .groupName))
                    }
                    Rectangle().fill(Pal.rowLine).frame(height: 2)
                    editRow("OYUNCU ADIN", membership.player, editable: true) {
                        onDialog(.groupEdit(membership.id, .player))
                    }
                    Rectangle().fill(Pal.rowLine).frame(height: 2)
                    ShareLink(item: GroupSync.inviteURL(membership),
                              message: Text(verbatim: "Chronie'de \(snap?.name ?? membership.name) grubuma katıl:")) {
                        HStack {
                            Text("DAVET BAĞLANTISI")
                                .font(.pixel(8))
                                .foregroundColor(Pal.red)
                            Spacer()
                            PixelArt(sprite: .share, unit: 2, tint: Pal.yellow)
                            Text("PAYLAŞ")
                                .font(.pixel(10))
                                .foregroundColor(Pal.yellow)
                        }
                        .frame(height: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                VStack(spacing: 4) {
                    HStack {
                        Text("ÜYELER").foregroundColor(Pal.red)
                        Spacer()
                        Text(verbatim: "\(members.count) KİŞİ").foregroundColor(Pal.grey)
                    }
                    .font(.pixel(8))
                    if members.isEmpty {
                        Text(groups.offline ? "ÇEVRİMDIŞI" : "YÜKLENİYOR...")
                            .font(.pixel(8))
                            .foregroundColor(Pal.grey)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 34)
                    }
                    ForEach(members) { mem in
                        memberRow(mem)
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 12, leading: 12, bottom: 6, trailing: 12))
                HStack {
                    Text("ÇALIŞTIĞIMI GÖSTER")
                        .font(.pixel(9))
                        .foregroundColor(.white)
                    Spacer()
                    PixelSwitch(on: live) {
                        groups.setLive(membership.id, !live)
                    }
                    .accessibilityLabel("Çalıştığımı göster")
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                HStack(spacing: 12) {
                    Button("YENİ GRUP KUR") {
                        onDialog(.groupCreate)
                    }
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                    if membership.owner {
                        Button("GRUBU SİL") {
                            onDialog(.groupConfirm(.delete(membership.id)))
                        }
                        .buttonStyle(PillButtonStyle(kind: .danger))
                    } else {
                        Button("GRUPTAN ÇIK") {
                            onDialog(.groupConfirm(.leave(membership.id)))
                        }
                        .buttonStyle(PillButtonStyle(kind: .danger))
                    }
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    private func editRow(_ label: String, _ value: String, editable: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(verbatim: label)
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                Spacer()
                Text(verbatim: value)
                    .font(.pixel(10))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if editable {
                    PixelArt(sprite: .pencil, unit: 2, tint: Pal.grey)
                }
            }
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!editable)
        .accessibilityLabel("\(label): \(value)")
    }

    /// Başkasının satırına dokununca BİLDİR / ENGELLE (kurucuya ÇIKAR da) penceresi açılır.
    @ViewBuilder
    private func memberRow(_ mem: GroupSync.Member) -> some View {
        if mem.me {
            memberRowContent(mem, blocked: false)
        } else {
            let blocked = groups.blocked.contains(mem.blockKey)
            Button {
                onDialog(.groupMember(membership.id, mem.id))
            } label: {
                memberRowContent(mem, blocked: blocked)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(membership.owner ? "Bildir, çıkar ya da engelle" : "Bildir ya da engelle")
        }
    }

    private func memberRowContent(_ mem: GroupSync.Member, blocked: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(verbatim: mem.payload.n)
                    .font(.pixel(9))
                    .foregroundColor(blocked ? Pal.grey : .white)
                    .lineLimit(1)
                if mem.me {
                    MeTag()
                }
                Spacer()
                if blocked {
                    Text("ENGELLİ")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                } else if mem.founder {
                    Text("KURUCU")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
                if !mem.me {
                    PixelArt(sprite: .chevron, unit: 2, tint: Pal.grey)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 34)
            Rectangle().fill(Pal.rowLine).frame(height: 2)
        }
    }
}
