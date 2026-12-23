import SwiftUI

// UZAY: Filo (GRUP sekmesi), grup ayarları ve grup pencereleri.
// Hesaplar ve iCloud işleri ARCADE'deki grup ekranlarıyla aynı (GroupBoard, GroupSync).

// MARK: Ortak parçalar

/// Kesik çizgi (satır araları)
struct UzayDashLine: View {
    var color: Color = UzayPal.line
    var dash: CGFloat = 1.67
    var step: CGFloat = 3.33
    var thickness: CGFloat = 0.67

    var body: some View {
        GeometryReader { g in
            Path { p in
                var x: CGFloat = 0
                while x + dash <= g.size.width {
                    p.addRect(CGRect(x: x, y: 0, width: dash, height: thickness))
                    x += step
                }
            }
            .fill(color)
        }
        .frame(height: thickness)
        .accessibilityHidden(true)
    }
}

/// Küçük etiket: SEN, KURUCU, ENGELLİ
struct UzayTag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(verbatim: text)
            .font(UzayPal.vt(9.33))
            .foregroundColor(UzayPal.dark)
            .lineLimit(1)
            .padding(.horizontal, 3.33)
            .frame(height: 10)
            .background(color)
            .fixedSize()
    }
}

/// Paylaş simgesi: açık kutu ve yukarı ok (9,33 x 12,67 noktalık çizime göre)
struct UzayShareIcon: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 9.33
        let sy = r.height / 12.67
        var p = Path()
        p.addRect(CGRect(x: r.minX, y: r.minY + 6.67 * sy, width: 1.33 * sx, height: 6 * sy))
        p.addRect(CGRect(x: r.minX + 8 * sx, y: r.minY + 6.67 * sy, width: 1.33 * sx, height: 6 * sy))
        p.addRect(CGRect(x: r.minX, y: r.minY + 11.33 * sy, width: 9.33 * sx, height: 1.33 * sy))
        p.addRect(CGRect(x: r.minX + 4 * sx, y: r.minY + 2 * sy, width: 1.33 * sx, height: 7.33 * sy))
        p.move(to: CGPoint(x: r.minX + 4.67 * sx, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + 1.67 * sx, y: r.minY + 3.33 * sy))
        p.addLine(to: CGPoint(x: r.minX + 7.67 * sx, y: r.minY + 3.33 * sy))
        p.closeSubpath()
        return p
    }
}

/// Burnu sağda gemi: `nose` burnun x'i, `y` ortası
struct UzayShipMark: View {
    let sprite: Sprite
    let unit: CGFloat
    let nose: CGFloat
    let y: CGFloat

    var body: some View {
        let w = CGFloat(sprite.w) * unit
        let h = CGFloat(sprite.h) * unit
        PixelArt(sprite: sprite, unit: unit)
            .frame(width: w, height: h)
            .position(x: nose - w / 2, y: y)
    }
}

// MARK: Filo

/// UZAY: Filo. Grup yoksa tanıtım, varsa sıralama; GRUP AYARLARI ayrı sayfada açılır.
struct UzayGroupTab: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    @Binding var settings: Bool
    let onDialog: (AppDialog) -> Void
    /// GEÇMİŞ HAFTALAR açık mı; açıksa seçili hafta
    @State var history = false
    @State var historyWeek: String? = nil

    var body: some View {
        let list = engine.groups
        Group {
            if list.isEmpty {
                UzayGroupEmptyView(onCreate: { onDialog(.groupCreate) })
            } else {
                let index = list.firstIndex { $0.id == groups.selectedID } ?? 0
                let current = list[index]
                NavLayer(uzay: settings || history, swipe: historyWeek == nil,
                         onBack: { settings = false; history = false }) {
                    UzayGroupRankView(membership: current, index: index, count: list.count,
                                      onMove: { step in
                                          let i = min(max(0, index + step), list.count - 1)
                                          groups.selectedID = list[i].id
                                      },
                                      onSettings: { settings = true },
                                      onHistory: { history = true },
                                      onGoal: { onDialog(.groupGoal(current.id)) })
                } top: {
                    if settings {
                        UzayGroupSettingsView(membership: current, onBack: { settings = false }, onDialog: onDialog)
                    } else {
                        NavLayer(uzay: historyWeek != nil, onBack: { historyWeek = nil }) {
                            UzayGroupHistoryView(membership: current, onBack: { history = false },
                                                 onWeek: { historyWeek = $0 })
                        } top: {
                            if let ws = historyWeek {
                                UzayGroupWeekView(ref: GroupWeekRef(gid: current.id, ws: ws), back: "GEÇMİŞ HAFTALAR",
                                                  onBack: { historyWeek = nil })
                            }
                        }
                    }
                }
            }
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        .onChange(of: list.count) { _, _ in
            // Gruptan çıkınca ya da grup silinince sıralamaya dön
            settings = false
            history = false
            historyWeek = nil
        }
    }
}

/// Grubu olmayanın Filo ekranı: önde bir gemi, arkasında boş yerleri bekleyen soluk gemiler
struct UzayGroupEmptyView: View {
    let onCreate: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            UzayTabTitle(text: "FİLO")
            UzayScrollArea(top: UzayM.tabTop) {
                content
            }
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private var content: some View {
        VStack(spacing: 0) {
            formation
            Text("HENÜZ GRUBUN YOK")
                .font(.pixel(10.67))
                .foregroundColor(UzayPal.bright)
                .uzayGlow(radius: 2.5)
                .frame(height: 10.67)
                .padding(.top, 9.33)
                .accessibilityAddTraits(.isHeader)
            UzayHelp(text: "Bir grup kur, davet bağlantısını arkadaşlarına gönder. Kim kaç saat çalıştı, kaçıncı oldu, "
                     + "her gün birlikte görün.", color: UzayPal.text, size: 10.67, center: true)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 7.33)
            UzaySection(title: "NASIL ÇALIŞIR?")
                .padding(.top, 9.67)
            step("1", "GRUBU KUR VE ADINI KOY")
            step("2", "DAVET BAĞLANTISINI GÖNDER")
            step("3", "HER GÜN BİRLİKTE YARIŞIN")
            Button {
                Feedback.shared.tap()
                onCreate()
            } label: {
                Text("GRUP KUR")
                    .font(.pixel(9.33))
            }
            .buttonStyle(UzayButtonStyle(height: 30.67))
            .padding(.horizontal, UzayM.box)
            .padding(.top, 13.33)
            UzaySection(title: "DAVET Mİ ALDIN?")
                .padding(.top, 6.33)
            UzayHelp(text: "Sana gelen bağlantıya dokun, açılan pencerede adını yaz ve gruba katıl.",
                     color: UzayPal.text, size: 10.67)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 2.33)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// V düzeninde beş gemi: öndeki parlak ve alevli
    private var formation: some View {
        let cx = UzayM.w / 2
        let cy: CGFloat = 56.67
        return ZStack(alignment: .topLeading) {
            UzayShipMark(sprite: .uzayShipFaint, unit: 1.6667, nose: cx - 50, y: cy - 48)
            UzayShipMark(sprite: .uzayShipFaint, unit: 1.6667, nose: cx + 6.67, y: cy - 24)
            UzayShipMark(sprite: .uzayShipRight, unit: 2.3333, nose: cx + 63.33, y: cy)
            UzayShipMark(sprite: .uzayShipFaint, unit: 1.6667, nose: cx + 6.67, y: cy + 24)
            UzayShipMark(sprite: .uzayShipFaint, unit: 1.6667, nose: cx - 50, y: cy + 48)
        }
        .frame(width: UzayM.w, height: 112, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: n)
                .font(UzayPal.vt(10.67))
                .foregroundColor(UzayPal.dark)
                .frame(width: 12, height: 12)
                .background(UzayPal.fill3)
                .padding(.leading, UzayM.text)
            Text(verbatim: text)
                .font(UzayPal.vt(12.67))
                .foregroundColor(UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, 6)
            Spacer(minLength: 0)
        }
        .frame(height: 17.33)
        .accessibilityElement(children: .combine)
    }
}

/// UZAY: Filo sıralaması. Grup adı ve oklar, BUGÜN / BU HAFTA, SIRAN ve LİDERE, gemiler, DAVET ET ve GRUP AYARLARI.
struct UzayGroupRankView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let index: Int
    let count: Int
    let onMove: (Int) -> Void
    let onSettings: () -> Void
    let onHistory: () -> Void
    @State var weekly = false
    /// FİLO GÖREVİ'ni değiştir (kurucu)
    var onGoal: () -> Void = {}

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ZStack(alignment: .topLeading) {
                UzayTabTitle(text: "FİLO")
                UzayScrollArea(top: UzayM.tabTop) {
                    page(now: context.date)
                }
                .refreshable {
                    await groups.refreshByHand(membership.id)
                }
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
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
        let name = snap?.name ?? membership.name
        let lead = board.rows.first?.seconds ?? 0
        let crown = board.rows.contains { $0.crown }
        let status = Self.status(loaded: snap != nil, offline: groups.offline)
        return VStack(spacing: 0) {
            nameRow(name)
            segments
                .padding(.top, 7.33)
            if weekly, let snap {
                UzayTeamGoalBlock(snap: snap, owner: membership.owner, now: now, onEdit: onGoal)
                    .padding(.top, 8)
            }
            statBoxes(board)
                .padding(.top, 8.67)
            Rectangle()
                .fill(UzayPal.line)
                .frame(height: 0.67)
                .padding(.horizontal, UzayM.box)
                .padding(.top, 12)
            VStack(spacing: 0) {
                ForEach(Array(board.rows.enumerated()), id: \.element.id) { i, row in
                    UzayFleetRow(rank: i, row: row, lead: lead)
                }
            }
            .padding(.top, 0.67)
            if let status = status {
                Text(verbatim: status.text)
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(status.color)
                    .frame(height: 14)
                    .padding(.top, 6)
            }
            legend(crown: crown)
                .padding(.top, 9)
            Button("GEÇMİŞ HAFTALAR") {
                Feedback.shared.tap()
                onHistory()
            }
            .buttonStyle(UzayButtonStyle(height: 29.33))
            .padding(.horizontal, UzayM.box)
            .padding(.top, 10.33)
            HStack(spacing: 6.67) {
                ShareLink(item: GroupSync.inviteURL(membership),
                          message: Text(verbatim: "Chronie'de \(name) grubuma katıl:")) {
                    Text("DAVET ET")
                }
                .buttonStyle(UzayButtonStyle(height: 29.33))
                .accessibilityLabel("Davet et")
                Button("GRUP AYARLARI") {
                    Feedback.shared.tap()
                    onSettings()
                }
                .buttonStyle(UzayButtonStyle(height: 29.33))
            }
            .padding(.horizontal, UzayM.box)
            .padding(.top, 6.67)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// "◀ TUS EKİBİ ▶": birden çok grup varsa oklarla geçilir
    private func nameRow(_ name: String) -> some View {
        HStack(spacing: 0) {
            arrow(left: true, enabled: index > 0) {
                onMove(-1)
            }
            .accessibilityLabel("Önceki grup")
            Text(verbatim: name)
                .font(.pixel(13.33))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .uzayGlow(radius: 2.5)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(count > 1 ? "\(name), grup \(index + 1) / \(count)" : name)
                .accessibilityAddTraits(.isHeader)
            arrow(left: false, enabled: index < count - 1) {
                onMove(1)
            }
            .accessibilityLabel("Sonraki grup")
        }
        .frame(height: 21.33)
    }

    private func arrow(left: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            UzayTriangle(left: left)
                .fill(enabled ? UzayPal.text : UzayPal.line)
                .frame(width: 12, height: 14.67)
                .padding(.horizontal, 8.67)
                .frame(height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(count > 1 ? 1 : 0)
        .accessibilityHidden(count < 2)
    }

    private var segments: some View {
        HStack(spacing: 0) {
            segment("BUGÜN", on: !weekly) {
                weekly = false
            }
            segment("BU HAFTA", on: weekly) {
                weekly = true
            }
        }
        .padding(.horizontal, UzayM.box)
        .frame(height: 20)
    }

    private func segment(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            Text(verbatim: label)
                .font(UzayPal.vt(13.33))
                .foregroundColor(on ? UzayPal.dark : UzayPal.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(on ? UzayPal.fill3 : Color.clear)
                .overlay(Rectangle().strokeBorder(on ? UzayPal.fill3 : UzayPal.line, lineWidth: 0.67))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : [])
    }

    private func statBoxes(_ board: GroupBoard) -> some View {
        HStack(spacing: 6.67) {
            statBox("SIRAN", "\(board.rank) / \(board.rows.count)")
            if board.leader {
                statBox("2.'YE FARK", board.gap.map { "+" + UzayFmt.dur($0) } ?? "-")
            } else {
                statBox("LİDERE", board.gap.map { UzayFmt.dur($0) } ?? "-")
            }
        }
        .padding(.horizontal, UzayM.box)
        .frame(height: 33.33)
    }

    private func statBox(_ label: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: label)
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 7.33)
                .padding(.top, 5)
            Text(verbatim: value)
                .font(UzayPal.vt(16))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2)
                .frame(height: 16)
                .padding(.top, 2.33)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(Rectangle().strokeBorder(UzayPal.text, lineWidth: 0.67))
        .accessibilityElement(children: .combine)
    }

    /// "▸ ŞU AN ÇALIŞIYOR" ve geçen haftanın birincisi varsa "★ GEÇEN HAFTANIN BİRİNCİSİ"
    private func legend(crown: Bool) -> some View {
        HStack(spacing: 6.67) {
            PixelArt(sprite: .uzayShipRight, unit: 1.3333)
            Text("ŞU AN ÇALIŞIYOR")
            if crown {
                UzayStar()
                    .fill(UzayPal.amber)
                    .frame(width: 7.33, height: 7.33)
                    .padding(.leading, 6)
                Text("GEÇEN HAFTANIN BİRİNCİSİ")
            }
            Spacer(minLength: 0)
        }
        .font(UzayPal.vt(10.67))
        .foregroundColor(UzayPal.dim)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.leading, 13.33)
        .padding(.trailing, UzayM.text)
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    /// Grup bilgisi gelmediyse ya da çevrimdışıysa sıralamanın altındaki yazı
    static func status(loaded: Bool, offline: Bool) -> (text: String, color: Color)? {
        if offline {
            return (text: "ÇEVRİMDIŞI", color: UzayPal.amber)
        }
        if !loaded {
            return (text: "YÜKLENİYOR...", color: UzayPal.dim)
        }
        return nil
    }
}

/// Filo sıralamasındaki satır: sıra (birinci taçlı), ad, gemi ve süre.
/// Gemi lidere göre ilerler; şu an çalışanın gemisi alevli.
struct UzayFleetRow: View {
    let rank: Int
    let row: GroupBoard.Row
    let lead: Int

    var body: some View {
        let w = UzayM.w
        let tx0: CGFloat = 106
        let tx1: CGFloat = w - 46.67
        let fraction: CGFloat = lead > 0 ? min(1, max(0, CGFloat(row.seconds) / CGFloat(lead))) : 0
        let nose = tx0 + 40 + (tx1 - tx0 - 40) * fraction
        let sprite: Sprite = row.live ? .uzayShipRight : .uzayShipDim
        ZStack(alignment: .topLeading) {
            if row.me {
                Rectangle()
                    .strokeBorder(UzayPal.dim, lineWidth: 0.67)
                    .frame(width: w - 5.33, height: 30)
                    .offset(x: 2.67, y: 2)
            }
            UzayDots(color: UzayPal.faint, dot: 1.33, step: 4)
                .frame(width: tx1 - tx0)
                .offset(x: tx0, y: 16.33)
            rankMark
            AvatarView(icon: row.icon, frame: row.frame, unit: 0.75, look: .uzay)
                .offset(x: 20, y: 8)
            nameLine
                .frame(width: 64, height: 34, alignment: .leading)
                .offset(x: 41.33)
            UzayShipMark(sprite: sprite, unit: 2, nose: nose, y: 17)
            Text(verbatim: TimeText.hmShort(row.seconds))
                .font(UzayPal.vt(14.67))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .frame(width: 44, alignment: .trailing)
                .position(x: w - 29.33, y: 17)
        }
        .frame(width: w, height: 34, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    @ViewBuilder
    private var rankMark: some View {
        if rank == 0 {
            PixelArt(sprite: .uzayCrown, unit: 1.3333)
                .offset(x: 5.33, y: 14.33)
        } else {
            Text(verbatim: "\(rank + 1)")
                .font(UzayPal.vt(13.33))
                .foregroundColor(UzayPal.dim)
                .frame(width: 18)
                .position(x: 10.67, y: 17)
        }
    }

    private var nameLine: some View {
        VStack(alignment: .leading, spacing: 1.33) {
            HStack(spacing: 3) {
                Text(verbatim: row.name)
                    .font(UzayPal.vt(13.33))
                    .foregroundColor(row.me ? UzayPal.bright : UzayPal.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if row.crown {
                    UzayStar()
                        .fill(UzayPal.amber)
                        .frame(width: 7.33, height: 7.33)
                }
                if row.me {
                    UzayTag(text: "SEN", color: UzayPal.fill3)
                }
            }
            if row.title != nil {
                TitleTag(key: row.title, look: .uzay)
                    .minimumScaleFactor(0.6)
            }
        }
    }

    private var spoken: String {
        var s = "\(rank + 1). \(row.name), \(UzayFmt.dur(row.seconds))"
        if row.me {
            s += ", sen"
        }
        if row.live {
            s += ", şu an çalışıyor"
        }
        if row.crown {
            s += ", geçen haftanın birincisi"
        }
        return s
    }
}

// MARK: Grup ayarları

/// UZAY: Grup ayarları. Grup ve oyuncu adı, davet bağlantısı, üyeler, ÇALIŞTIĞIMI GÖSTER, yeni grup ve çıkış.
struct UzayGroupSettingsView: View {
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayM.subTop) {
                content
            }
            UzayPageHeader(back: "FİLO", title: "GRUP AYARLARI", onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private var content: some View {
        let snap = groups.snapshots[membership.id]
        let name = snap?.name ?? membership.name
        let members = (snap?.members ?? []).sorted {
            if $0.founder != $1.founder { return $0.founder }
            if $0.me != $1.me { return $0.me }
            return $0.payload.n < $1.payload.n
        }
        let live = membership.live ?? true
        return VStack(spacing: 0) {
            editRow("GRUP ADI", name, editable: membership.owner) {
                onDialog(.groupEdit(membership.id, .groupName))
            }
            .padding(.top, 4.67)
            editRow("OYUNCU ADIN", membership.player, editable: true) {
                onDialog(.groupEdit(membership.id, .player))
            }
            .padding(.top, 4.67)
            UzaySection(title: "DAVET BAĞLANTISI")
                .padding(.top, 6.33)
            UzayHelp(text: "Bu bağlantıyı alan gruba katılabilir.", color: UzayPal.text, size: 10.67)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 2.33)
            shareButton(name)
                .padding(.top, 12)
            UzaySection(title: "ÜYELER", right: "\(members.count) KİŞİ")
                .padding(.top, 7.67)
            VStack(spacing: 0) {
                if members.isEmpty {
                    Text(verbatim: groups.offline ? "ÇEVRİMDIŞI" : "YÜKLENİYOR...")
                        .font(UzayPal.vt(12))
                        .foregroundColor(groups.offline ? UzayPal.amber : UzayPal.dim)
                        .padding(.leading, UzayM.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 20)
                }
                ForEach(members) { mem in
                    memberRow(mem)
                }
            }
            .padding(.top, 7.67)
            UzayHelp(text: "Engellemek ya da bildirmek için kişiye dokun.", size: 10)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 5)
            UzayCheck(label: "ÇALIŞTIĞIMI GÖSTER", on: live) {
                groups.setLive(membership.id, !live)
                Feedback.shared.tap()
            }
            .padding(.top, 10.33)
            UzayHelp(text: "Kapalıysa çalıştığını kimse göremez.", size: 10)
                .padding(.leading, 26)
                .padding(.trailing, UzayM.text)
                .padding(.top, 0.33)
            HStack(spacing: 6.67) {
                Button("YENİ GRUP KUR") {
                    onDialog(.groupCreate)
                }
                .buttonStyle(UzayButtonStyle(height: 28))
                if membership.owner {
                    Button("GRUBU SİL") {
                        onDialog(.groupConfirm(.delete(membership.id)))
                    }
                    .buttonStyle(UzayButtonStyle(kind: .danger, height: 28))
                } else {
                    Button("GRUPTAN ÇIK") {
                        onDialog(.groupConfirm(.leave(membership.id)))
                    }
                    .buttonStyle(UzayButtonStyle(kind: .danger, height: 28))
                }
            }
            .padding(.horizontal, UzayM.box)
            .padding(.top, 19.67)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// "GRUP ADI [TUS EKİBİ] [DEĞİŞTİR]": grup adını yalnızca kurucu değiştirebilir
    private func editRow(_ label: String, _ value: String, editable: Bool, action: @escaping () -> Void) -> some View {
        let fieldX: CGFloat = 77.33
        let fieldW: CGFloat = editable ? UzayM.w - 63.33 - fieldX : UzayM.w - UzayM.box - fieldX
        return HStack(spacing: 0) {
            Text(verbatim: label)
                .font(UzayPal.vt(10.67))
                .foregroundColor(UzayPal.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, UzayM.text)
                .frame(width: fieldX, alignment: .leading)
            Text(verbatim: value)
                .font(UzayPal.vt(13.33))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 5.33)
                .frame(width: fieldW, height: 20, alignment: .leading)
                .overlay(Rectangle().strokeBorder(UzayPal.text, lineWidth: 0.67))
                .accessibilityLabel("\(label.lowercased(with: UzayFmt.tr)): \(value)")
            if editable {
                Button(action: action) {
                    Text("DEĞİŞTİR")
                        .font(UzayPal.vt(10))
                }
                .buttonStyle(UzayButtonStyle(kind: .normal, height: 20))
                .frame(width: 54)
                .padding(.leading, 4.67)
                .accessibilityLabel("\(label.lowercased(with: UzayFmt.tr)) değiştir")
            }
            Spacer(minLength: 0)
        }
        .frame(width: UzayM.w, height: 24)
    }

    private func shareButton(_ name: String) -> some View {
        ShareLink(item: GroupSync.inviteURL(membership),
                  message: Text(verbatim: "Chronie'de \(name) grubuma katıl:")) {
            HStack(spacing: 8) {
                UzayShareIcon()
                    .fill(UzayPal.bright)
                    .frame(width: 9.33, height: 12.67)
                Text("PAYLAŞ")
                    .font(UzayPal.vt(12.67))
            }
        }
        .buttonStyle(UzayButtonStyle(height: 25.33))
        .frame(width: 100)
        .padding(.leading, UzayM.box)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Davet bağlantısını paylaş")
    }

    /// Başkasının satırına dokununca BİLDİR / ENGELLE (kurucuya ÇIKAR da) penceresi açılır.
    @ViewBuilder
    private func memberRow(_ mem: GroupSync.Member) -> some View {
        if mem.me {
            memberContent(mem, blocked: false)
                .accessibilityElement(children: .combine)
        } else {
            let blocked = groups.blocked.contains(mem.blockKey)
            Button {
                onDialog(.groupMember(membership.id, mem.id))
            } label: {
                memberContent(mem, blocked: blocked)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(membership.owner ? "Bildir, çıkar ya da engelle" : "Bildir ya da engelle")
        }
    }

    private func memberContent(_ mem: GroupSync.Member, blocked: Bool) -> some View {
        let color: Color = blocked ? UzayPal.dim : (mem.me ? UzayPal.bright : UzayPal.text)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                PixelArt(sprite: mem.me ? Sprite.uzayShipBody : Sprite.uzayShipDim, unit: 1.3333)
                    .frame(width: 20, height: 9.33)
                    .padding(.leading, 9.33)
                Text(verbatim: mem.payload.n)
                    .font(UzayPal.vt(13.33))
                    .foregroundColor(color)
                    .lineLimit(1)
                    .padding(.leading, 8)
                Spacer(minLength: 4)
                HStack(spacing: 3.33) {
                    if mem.me {
                        UzayTag(text: "SEN", color: UzayPal.fill3)
                    }
                    if blocked {
                        UzayTag(text: "ENGELLİ", color: UzayPal.red)
                    } else if mem.founder {
                        UzayTag(text: "KURUCU", color: UzayPal.amber)
                    }
                }
                .padding(.trailing, UzayM.text)
            }
            .frame(height: 19.33)
            UzayDashLine()
                .padding(.horizontal, UzayM.box)
        }
    }
}

// MARK: Grup pencereleri

/// Pencerelerdeki yazı alanı: büyük harf, sınırlı uzunluk
struct UzayField: View {
    let label: String
    @Binding var text: String
    let maxLength: Int
    var autofocus = false
    var onSubmit: () -> Void = {}
    @FocusState var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: label)
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(UzayPal.vt(16))
                .foregroundColor(UzayPal.bright)
                .tint(UzayPal.bright)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($focused)
                .onSubmit(onSubmit)
                .padding(.horizontal, 8)
                .frame(height: 34)
                .overlay(Rectangle().strokeBorder(focused ? UzayPal.bright : UzayPal.line, lineWidth: 1))
                .accessibilityLabel(label.lowercased(with: UzayFmt.tr))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: text) { _, newValue in
            let clean = PixelField.clean(newValue, max: maxLength)
            if clean != newValue {
                text = clean
            }
        }
        .task { @MainActor in
            if autofocus {
                try? await Task.sleep(nanoseconds: 350_000_000)
                focused = true
            }
        }
    }
}

/// Uygunsuz ad uyarısı
struct UzayBadName: View {
    var body: some View {
        Text("BU AD KULLANILAMAZ")
            .font(UzayPal.vt(12))
            .foregroundColor(UzayPal.red)
            .accessibilityLabel("Bu ad kullanılamaz, başka bir ad yaz")
    }
}

/// GRUP KURALLARI: ilk kez grup kurarken ya da gruba katılırken
struct UzayGroupRulesView: View {
    let onAccept: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            UzayDialogTitle(text: "GRUP KURALLARI")
            UzayHelp(text: GroupRules.rules, color: UzayPal.text, size: 11.33)
            UzayHelp(text: GroupRules.enforcement, color: UzayPal.dim, size: 11.33)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "KABUL EDİYORUM", onCancel: onCancel, onConfirm: onAccept)
                .padding(.top, 4)
        }
    }
}

/// GRUP KUR
struct UzayGroupCreateDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var name = ""
    @State var player = ""
    @State var busy = false
    @State var rulesOK = GroupRules.accepted
    @State var badName = false

    var body: some View {
        let ready = !name.trimmed.isEmpty && !player.trimmed.isEmpty && !busy
        Group {
            if !rulesOK {
                UzayGroupRulesView(onAccept: {
                    GroupRules.accept()
                    rulesOK = true
                }, onCancel: onClose)
            } else {
                VStack(spacing: 12) {
                    UzayDialogTitle(text: "GRUP KUR")
                    UzayField(label: "GRUP ADI", text: $name, maxLength: 14, autofocus: true)
                    UzayField(label: "OYUNCU ADIN", text: $player, maxLength: 10) {
                        if ready {
                            create()
                        }
                    }
                    if badName {
                        UzayBadName()
                    } else {
                        UzayHelp(text: "Grup adı en çok 14, oyuncu adın en çok 10 harf olabilir.", size: 10.67)
                    }
                    UzayDialogButtons(cancel: "VAZGEÇ", confirm: busy ? "KURULUYOR" : "KUR", confirmEnabled: ready,
                                      onCancel: onClose, onConfirm: create)
                        .padding(.top, 4)
                }
            }
        }
        .onAppear {
            if player.isEmpty {
                player = engine.groups.last?.player ?? ""
            }
        }
        .onChange(of: name) { _, _ in
            badName = false
        }
        .onChange(of: player) { _, _ in
            badName = false
        }
    }

    private func create() {
        guard !busy else { return }
        guard NameFilter.allows(name) && NameFilter.allows(player) else {
            badName = true
            return
        }
        busy = true
        Task { @MainActor in
            do {
                try await groups.createGroup(name: name.trimmed, player: player.trimmed)
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// Davet bağlantısına dokununca: GRUP DAVETİ
struct UzayGroupJoinDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let key: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var info: GroupSync.InviteInfo? = nil
    @State var player = ""
    @State var busy = false
    @State var rulesOK = GroupRules.accepted
    @State var badName = false

    var body: some View {
        let ready = !player.trimmed.isEmpty && !busy
        Group {
            if !rulesOK {
                UzayGroupRulesView(onAccept: {
                    GroupRules.accept()
                    rulesOK = true
                }, onCancel: onClose)
            } else if let info = info {
                VStack(spacing: 12) {
                    UzayDialogTitle(text: "GRUP DAVETİ")
                    VStack(spacing: 4) {
                        UzayDialogLine(text: "\(info.founder) SENİ", color: UzayPal.dim, size: 11.33)
                        Text(verbatim: info.name)
                            .font(.pixel(12))
                            .foregroundColor(UzayPal.bright)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .uzayGlow(radius: 2.5)
                            .padding(.vertical, 2)
                        UzayDialogLine(text: "GRUBUNA ÇAĞIRIYOR · \(info.count) OYUNCU", color: UzayPal.dim, size: 11.33)
                    }
                    .accessibilityElement(children: .combine)
                    UzayField(label: "OYUNCU ADIN", text: $player, maxLength: 10, autofocus: true) {
                        if ready {
                            join(info)
                        }
                    }
                    if badName {
                        UzayBadName()
                    }
                    UzayDialogButtons(cancel: "VAZGEÇ", confirm: busy ? "KATILINIYOR" : "KATIL", confirmEnabled: ready,
                                      onCancel: onClose, onConfirm: { join(info) })
                        .padding(.top, 4)
                }
            } else {
                VStack(spacing: 12) {
                    UzayDialogTitle(text: "GRUP DAVETİ")
                    UzayDialogLine(text: "DAVET YÜKLENİYOR...", color: UzayPal.dim)
                    Button("VAZGEÇ", action: onClose)
                        .buttonStyle(UzayButtonStyle(kind: .normal, height: 32))
                        .padding(.top, 4)
                }
            }
        }
        .task { @MainActor in
            if player.isEmpty {
                player = engine.groups.last?.player ?? ""
            }
            do {
                info = try await groups.inviteInfo(key)
            } catch {
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
        .onChange(of: player) { _, _ in
            badName = false
        }
    }

    private func join(_ info: GroupSync.InviteInfo) {
        guard !busy else { return }
        guard NameFilter.allows(player) else {
            badName = true
            return
        }
        busy = true
        Task { @MainActor in
            do {
                try await groups.join(info, player: player.trimmed)
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// GRUP ADI ya da OYUNCU ADIN değiştir
struct UzayGroupEditDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let groupID: String
    let field: GroupField
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var text = ""
    @State var busy = false
    @State var badName = false

    var body: some View {
        let isGroup = field == .groupName
        let ready = !text.trimmed.isEmpty && !busy
        VStack(spacing: 12) {
            UzayDialogTitle(text: isGroup ? "GRUP ADI" : "OYUNCU ADIN")
            UzayField(label: isGroup ? "YENİ GRUP ADI" : "YENİ OYUNCU ADIN", text: $text, maxLength: isGroup ? 14 : 10,
                      autofocus: true) {
                if ready {
                    save()
                }
            }
            if badName {
                UzayBadName()
            }
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: busy ? "KAYDEDİLİYOR" : "KAYDET", confirmEnabled: ready,
                              onCancel: onClose, onConfirm: save)
                .padding(.top, 4)
        }
        .onAppear {
            let m = engine.groups.first { $0.id == groupID }
            if isGroup {
                text = groups.snapshots[groupID]?.name ?? m?.name ?? ""
            } else {
                text = m?.player ?? ""
            }
        }
        .onChange(of: text) { _, _ in
            badName = false
        }
    }

    private func save() {
        guard !busy else { return }
        guard NameFilter.allows(text) else {
            badName = true
            return
        }
        busy = true
        let value = text.trimmed
        Task { @MainActor in
            do {
                if field == .groupName {
                    try await groups.renameGroup(groupID, to: value)
                } else {
                    try await groups.renamePlayer(groupID, to: value)
                }
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// GRUPTAN ÇIKILSIN MI? / GRUP SİLİNSİN Mİ? / ÜYE ÇIKARILSIN MI? / ÜYE ENGELLENSİN Mİ?
struct UzayGroupConfirmDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let kind: GroupConfirm
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var busy = false

    private var title: String {
        switch kind {
        case .leave: return "GRUPTAN ÇIKILSIN MI?"
        case .delete: return "GRUP SİLİNSİN Mİ?"
        case .kick: return "ÜYE ÇIKARILSIN MI?"
        case .ban: return "ÜYE ENGELLENSİN Mİ?"
        }
    }

    private var warning: String {
        switch kind {
        case .delete: return "TÜM OYUNCULAR GRUPTAN ÇIKAR.\nGERİ ALINAMAZ."
        case .ban: return "GRUPTAN ÇIKAR. DAVET BAĞLANTISIYLA\nGERİ DÖNEMEZ."
        default: return "TEKRAR KATILMAK İÇİN DAVET GEREKİR."
        }
    }

    private var button: String {
        switch kind {
        case .leave: return "ÇIK"
        case .delete: return "SİL"
        case .kick: return "ÇIKAR"
        case .ban: return "ENGELLE"
        }
    }

    var body: some View {
        let gid = kind.groupID
        let name = groups.snapshots[gid]?.name ?? engine.groups.first { $0.id == gid }?.name ?? ""
        let count = groups.snapshots[gid]?.members.count ?? 0
        let detail = Self.detail(kind, name: name, count: count)
        return VStack(spacing: 12) {
            UzayDialogTitle(text: title, color: UzayPal.red)
            VStack(spacing: 6) {
                UzayDialogLine(text: detail, color: UzayPal.dim, size: 11.33)
                UzayDialogLine(text: warning, color: UzayPal.text, size: 12)
            }
            .accessibilityElement(children: .combine)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: busy ? "..." : button, danger: true, confirmEnabled: !busy,
                              onCancel: onClose, onConfirm: run)
                .padding(.top, 4)
        }
    }

    static func detail(_ kind: GroupConfirm, name: String, count: Int) -> String {
        switch kind {
        case .kick(_, _, let player), .ban(_, _, let player):
            return "\(player) · \(name)"
        default:
            return count > 0 ? "\(name) · \(count) OYUNCU" : name
        }
    }

    private func run() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            do {
                switch kind {
                case .leave(let g):
                    try await groups.leave(g)
                case .delete(let g):
                    try await groups.deleteGroup(g)
                case .kick(let g, let member, _):
                    try await groups.kick(g, memberID: member)
                case .ban(let g, let member, _):
                    try await groups.ban(g, memberID: member)
                }
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// ÜYELER listesinde birine dokununca: BİLDİR, ENGELLE; kurucuysan ÇIKAR
struct UzayGroupMemberDialog: View {
    @EnvironmentObject var groups: GroupSync
    @Environment(\.openURL) var openURL
    let groupID: String
    let memberID: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let snap = groups.snapshots[groupID]
        let owner = groups.memberships.first { $0.id == groupID }?.owner ?? false
        let member = snap?.members.first { $0.id == memberID && !$0.me }
        return VStack(spacing: 12) {
            if let mem = member {
                memberBody(mem, groupName: snap?.name ?? "", owner: owner)
            } else {
                UzayDialogTitle(text: "ÜYE")
                UzayHelp(text: "Bu oyuncu artık grupta değil.", color: UzayPal.text, size: 12, center: true)
                UzayDialogOK(action: onClose)
                    .padding(.top, 4)
            }
        }
    }

    private func memberBody(_ mem: GroupSync.Member, groupName: String, owner: Bool) -> some View {
        let blocked = groups.blocked.contains(mem.blockKey)
        return VStack(spacing: 12) {
            VStack(spacing: 6) {
                UzayDialogTitle(text: mem.payload.n)
                UzayDialogLine(text: groupName, color: UzayPal.dim, size: 11.33)
            }
            .accessibilityElement(children: .combine)
            UzayHelp(text: Self.help(owner: owner, blocked: blocked), color: UzayPal.text, size: 11.33, center: true)
            VStack(spacing: 6.67) {
                Button("BİLDİR") {
                    report(mem, groupName: groupName)
                }
                .buttonStyle(UzayButtonStyle(kind: .normal, height: 30))
                if owner {
                    Button("ÇIKAR") {
                        onDialog(.groupConfirm(.kick(groupID, mem.id, mem.payload.n)))
                    }
                    .buttonStyle(UzayButtonStyle(kind: .normal, height: 30))
                    Button("ENGELLE") {
                        onDialog(.groupConfirm(.ban(groupID, mem.id, mem.payload.n)))
                    }
                    .buttonStyle(UzayButtonStyle(kind: .danger, height: 30))
                } else if !blocked {
                    Button("ENGELLE") {
                        groups.setBlocked(mem, true)
                        onClose()
                    }
                    .buttonStyle(UzayButtonStyle(kind: .danger, height: 30))
                }
                if blocked {
                    Button("ENGELİ KALDIR") {
                        groups.setBlocked(mem, false)
                        onClose()
                    }
                    .buttonStyle(UzayButtonStyle(kind: .normal, height: 30))
                }
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(UzayButtonStyle(kind: .normal, height: 30))
            }
            .padding(.top, 4)
        }
    }

    static func help(owner: Bool, blocked: Bool) -> String {
        let report = "BİLDİR: uygunsuz bir adı ya da davranışı bize bildirir."
        if owner {
            return "ÇIKAR: davet bağlantısıyla geri dönebilir. ENGELLE: bir daha katılamaz. " + report
        }
        if blocked {
            return "Bu oyuncuyu engelledin, sıralamada görmüyorsun. " + report
        }
        return "ENGELLE: bu oyuncuyu artık sıralamada görmezsin. " + report
    }

    private func report(_ mem: GroupSync.Member, groupName: String) {
        guard let url = GroupReport.mailURL(groupID: groupID, groupName: groupName, member: mem) else { return }
        openURL(url) { accepted in
            if accepted {
                onClose()
            } else {
                onDialog(.notice("E-POSTA AÇILAMADI",
                                 "Bildirimini \(GroupReport.address) adresine gönder. Grubun ve oyuncunun adını yazman yeterli."))
            }
        }
    }
}
