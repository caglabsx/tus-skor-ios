import SwiftUI

// MARK: GRUP

/// GRUP sekmesi: grup yoksa tanıtım, varsa sıralama; ayarlar ayrı pencerede açılır.
struct OSGroupTab: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    @Binding var settings: Bool
    /// GEÇMİŞ HAFTALAR açık mı; açıksa seçili hafta (pencerenin başlığı ve × RootView'da)
    @Binding var history: Bool
    @Binding var historyWeek: String?
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let list = engine.groups
        Group {
            if list.isEmpty {
                OSGroupEmptyView(onCreate: { onDialog(.groupCreate) })
            } else {
                let index = list.firstIndex { $0.id == groups.selectedID } ?? 0
                let current = list[index]
                let face = AnyView(OSPal.face)
                NavLayer(open: settings || history, swipe: historyWeek == nil, inset: 0, edgeOut: 12, backdrop: face, style: .window,
                         onBack: { settings = false; history = false }) {
                    OSGroupRankView(membership: current, index: index, count: list.count,
                                    onMove: { step in
                                        let i = min(max(0, index + step), list.count - 1)
                                        groups.selectedID = list[i].id
                                    },
                                    onSettings: { settings = true },
                                    onHistory: { history = true },
                                    onGoal: { onDialog(.groupGoal(current.id)) })
                } top: {
                    if settings {
                        OSGroupSettingsView(membership: current, onDialog: onDialog)
                    } else {
                        NavLayer(open: historyWeek != nil, inset: 0, edgeOut: 12, backdrop: face, style: .window,
                                 onBack: { historyWeek = nil }) {
                            OSGroupHistoryView(membership: current, onWeek: { historyWeek = $0 })
                        } top: {
                            if let ws = historyWeek {
                                OSGroupWeekView(ref: GroupWeekRef(gid: current.id, ws: ws))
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
        }
    }
}

/// Grubun yokken
struct OSGroupEmptyView: View {
    let onCreate: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PixelArt(sprite: .osGrup, unit: 6)
                    .padding(.top, 16)
                    .accessibilityHidden(true)
                Text("Henüz grubun yok")
                    .font(OSPal.text(32))
                    .foregroundColor(OSPal.ink)
                OSHelpText(text: "Bir grup kur, davet bağlantısını arkadaşlarına gönder. Kim kaç saat çalıştı, kaçıncı oldu, her gün birlikte görün.",
                           size: 21, alignment: .center)
                    .padding(.horizontal, 16)
                OSGroupBox(title: "Nasıl çalışır?") {
                    VStack(alignment: .leading, spacing: 8) {
                        step("1", "Grubu kur ve adını koy")
                        step("2", "Davet bağlantısını gönder")
                        step("3", "Her gün birlikte yarışın")
                    }
                }
                OSWideButton(icon: .osGrup, iconUnit: 1, title: "Grup kur…", isDefault: true, height: 48,
                             action: onCreate)
                OSGroupBox(title: "Davet mi aldın?") {
                    OSHelpText(text: "Sana gelen bağlantıya dokun, açılan pencerede adını yaz ve gruba katıl.",
                               size: 21, color: OSPal.ink)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: n)
                .font(OSPal.text(22))
                .foregroundColor(OSPal.light)
                .frame(width: 22, height: 22)
                .background(OSPal.navy)
            Text(verbatim: text)
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Sıralama: Bugün / Bu hafta sekmeleri, sıran, fark ve oyuncular
struct OSGroupRankView: View {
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

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                page(now: context.date)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await groups.refreshByHand(membership.id)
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
        let name = snap?.name ?? membership.name
        let subtitle: String
        if snap == nil {
            subtitle = groups.offline ? "Çevrimdışı" : "Yükleniyor…"
        } else if weekly {
            subtitle = OSFmt.weekRange(DayKey.weekStart(today)) + " · pazartesiden beri"
        } else {
            subtitle = OSFmt.cap(DayFormat.long(today)) + (groups.offline ? " · çevrimdışı" : " · canlı")
        }

        return VStack(spacing: 10) {
            HStack {
                OSArrowButton(forward: false, enabled: index > 0) { onMove(-1) }
                    .opacity(count > 1 ? 1 : 0)
                    .accessibilityLabel("Önceki grup")
                Spacer(minLength: 8)
                VStack(spacing: 2) {
                    Text(verbatim: name)
                        .font(OSPal.text(28))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(verbatim: "\(board.rows.count) oyuncu · grup \(index + 1)/\(count)")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                OSArrowButton(forward: true, enabled: index < count - 1) { onMove(1) }
                    .opacity(count > 1 ? 1 : 0)
                    .accessibilityLabel("Sonraki grup")
            }
            .padding(.top, 8)
            OSTabPanel(names: ["Bugün", "Bu hafta"], selected: weekly ? 1 : 0, onSelect: { weekly = $0 == 1 }) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if snap != nil && !groups.offline && !weekly {
                            PixelArt(sprite: .osLedOn, unit: 2)
                        }
                        Text(verbatim: subtitle)
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.label)
                    }
                    if weekly, let snap {
                        OSTeamGoalBox(snap: snap, owner: membership.owner, now: now, onEdit: onGoal)
                    }
                    HStack(spacing: 10) {
                        OSGroupBox(title: "Sıran") {
                            bigValue("\(board.rank).", color: OSPal.navy)
                        }
                        if board.leader {
                            OSGroupBox(title: "2.'ye fark") {
                                bigValue(board.gap.map { "+" + OSDuration.text($0) } ?? "-", color: OSPal.green)
                            }
                        } else {
                            OSGroupBox(title: "Lidere") {
                                bigValue(board.gap.map { OSDuration.text($0) } ?? "-", color: OSPal.ink)
                            }
                        }
                    }
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            OSHeaderCell(title: "Sıra")
                                .frame(width: 52)
                            OSHeaderCell(title: "Oyuncu")
                            OSHeaderCell(title: "Süre", alignment: .trailing)
                                .frame(width: 104)
                        }
                        .frame(height: 24)
                        .accessibilityHidden(true)
                        ForEach(Array(board.rows.enumerated()), id: \.element.id) { i, row in
                            rankRow(i, row)
                        }
                    }
                    .padding(2)
                    .osField()
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            PixelArt(sprite: .osLedOn, unit: 2)
                            Text("Şu an çalışıyor")
                        }
                        HStack(spacing: 8) {
                            PixelArt(sprite: .osCrown, unit: 2)
                            Text("Geçen haftanın birincisi")
                        }
                    }
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
                    .accessibilityHidden(true)
                    ShareLink(item: GroupSync.inviteURL(membership),
                              message: Text(verbatim: "Chronie'de \(name) grubuma katıl:")) {
                        HStack(spacing: 10) {
                            PixelArt(sprite: .osShare, unit: 2)
                            Text("Davet et…")
                                .font(OSPal.text(24))
                        }
                    }
                    .buttonStyle(OSButtonStyle(isDefault: true))
                    .frame(height: 44)
                    OSWideButton(icon: .osCal, title: "Geçmiş haftalar…", action: onHistory)
                    OSWideButton(icon: .osGear, title: "Grup ayarları…", action: onSettings)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 12)
    }

    private func bigValue(_ text: String, color: Color) -> some View {
        Text(verbatim: text)
            .font(OSPal.text(30))
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
    }

    private func rankRow(_ i: Int, _ row: GroupBoard.Row) -> some View {
        let fg = row.me ? OSPal.light : OSPal.ink
        return HStack(spacing: 0) {
            Text(verbatim: "\(i + 1).")
                .foregroundColor(row.me ? OSPal.light : OSPal.medal(i))
                .padding(.leading, 8)
                .frame(width: 40, alignment: .leading)
            AvatarView(icon: row.icon, frame: row.frame, unit: 4.0 / 3.0, look: .os)
            VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(verbatim: row.name)
                    .foregroundColor(fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if row.me {
                    Text("Sen")
                        .font(OSPal.text(18))
                        .foregroundColor(OSPal.navy)
                        .padding(.horizontal, 4)
                        .background(OSPal.light)
                }
                if row.crown {
                    PixelArt(sprite: .osCrown, unit: 2)
                        .accessibilityLabel("geçen haftanın birincisi")
                }
                if row.live {
                    PixelArt(sprite: .osLedOn, unit: 2)
                        .accessibilityLabel("şu an çalışıyor")
                }
            }
            if row.title != nil {
                TitleTag(key: row.title, look: .os)
            }
            }
            .padding(.leading, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: OSDuration.text(row.seconds))
                .foregroundColor(fg)
                .fixedSize()
                .padding(.trailing, 10)
        }
        .font(OSPal.text(24))
        .padding(.vertical, 3)
        .frame(minHeight: 40)
        .background(row.me ? OSPal.navy : Color.clear)
        .accessibilityElement(children: .combine)
    }
}

/// GRUP AYARLARI: adlar, davet bağlantısı, üyeler, çalıştığımı göster, yeni grup ve çıkış
struct OSGroupSettingsView: View {
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let snap = groups.snapshots[membership.id]
        let name = snap?.name ?? membership.name
        let members = (snap?.members ?? []).sorted {
            if $0.founder != $1.founder { return $0.founder }
            if $0.me != $1.me { return $0.me }
            return $0.payload.n < $1.payload.n
        }
        let live = membership.live ?? true
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                editRow("Grup adı", name, editable: membership.owner) {
                    onDialog(.groupEdit(membership.id, .groupName))
                }
                .padding(.top, 8)
                editRow("Oyuncu adın", membership.player, editable: true) {
                    onDialog(.groupEdit(membership.id, .player))
                }
                OSGroupBox(title: "Davet bağlantısı") {
                    VStack(alignment: .leading, spacing: 8) {
                        OSHelpText(text: "Bu bağlantıyı alan gruba katılabilir.")
                        ShareLink(item: GroupSync.inviteURL(membership),
                                  message: Text(verbatim: "Chronie'de \(name) grubuma katıl:")) {
                            HStack(spacing: 10) {
                                PixelArt(sprite: .osShare, unit: 2)
                                Text("Paylaş…")
                                    .font(OSPal.text(22))
                            }
                        }
                        .buttonStyle(OSButtonStyle())
                        .frame(height: 34)
                    }
                }
                OSSectionLabel(title: "Üyeler", detail: "\(members.count) kişi")
                    .padding(.top, 4)
                VStack(spacing: 0) {
                    if members.isEmpty {
                        Text(verbatim: groups.offline ? "Çevrimdışı" : "Yükleniyor…")
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.inkDim)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    ForEach(members) { mem in
                        memberRow(mem)
                    }
                }
                .padding(2)
                .osField()
                OSHelpText(text: "Engellemek ya da bildirmek için kişiye dokun.", size: 18)
                    .padding(.leading, 4)
                VStack(alignment: .leading, spacing: 0) {
                    OSCheckbox(label: "Çalıştığımı göster", on: live) {
                        groups.setLive(membership.id, !live)
                    }
                    OSHelpText(text: "Kapalıysa çalıştığını kimse göremez.", size: 18)
                        .padding(.leading, 26)
                }
                .padding(.leading, 4)
                .padding(.top, 4)
                HStack(spacing: 10) {
                    OSWideButton(icon: .osGrup, iconUnit: 1, title: "Yeni grup kur…", height: 40) {
                        onDialog(.groupCreate)
                    }
                    if membership.owner {
                        OSWideButton(icon: nil, title: "Grubu sil…", color: OSPal.red, height: 40) {
                            onDialog(.groupConfirm(.delete(membership.id)))
                        }
                    } else {
                        OSWideButton(icon: nil, title: "Gruptan çık…", color: OSPal.red, height: 40) {
                            onDialog(.groupConfirm(.leave(membership.id)))
                        }
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func editRow(_ label: String, _ value: String, editable: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: label)
                .font(OSPal.text(22))
                .foregroundColor(OSPal.label)
                .frame(width: 112, alignment: .leading)
            Text(verbatim: value)
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                .osField()
            if editable {
                Button(action: action) {
                    Text("Değiştir")
                        .font(OSPal.text(20))
                }
                .buttonStyle(OSButtonStyle())
                .frame(width: 80, height: 34)
                .accessibilityLabel("\(label) değiştir")
            }
        }
        .padding(.horizontal, 4)
    }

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
        }
    }

    private func memberRowContent(_ mem: GroupSync.Member, blocked: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                PixelArt(sprite: .osGrup, unit: 1)
                Text(verbatim: mem.payload.n)
                    .font(OSPal.text(24))
                    .foregroundColor(blocked ? OSPal.inkDim : OSPal.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if mem.me {
                    tag("Sen", bg: OSPal.navy, fg: OSPal.light)
                }
                if blocked {
                    tag("Engelli", bg: OSPal.red, fg: OSPal.light)
                } else if mem.founder {
                    tag("Kurucu", bg: OSPal.mustard, fg: OSPal.ink)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            Rectangle().fill(OSPal.rowLine).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }

    private func tag(_ text: String, bg: Color, fg: Color) -> some View {
        Text(verbatim: text)
            .font(OSPal.text(18))
            .foregroundColor(fg)
            .padding(.horizontal, 4)
            .background(bg)
    }
}
