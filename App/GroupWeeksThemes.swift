import SwiftUI

// GRUP TAKVİMİ ve HAFTANIN SONUÇLARI: CHRONIE OS (haftalık rapor penceresi) ve UZAY (seyir raporu) görünümleri.
// Hesaplar GroupWeeks.swift'te (GroupWeekBoard, GroupResults).

extension GroupWeekRow {
    /// UZAY'ın filo satırı için
    var fleetRow: GroupBoard.Row {
        GroupBoard.Row(id: id, name: n, seconds: s, live: false, crown: false, me: me == true, icon: i, frame: f, title: u)
    }
}

// MARK: CHRONIE OS

/// Haftalık rapor: pencerenin içi. `onClose` varsa HAFTANIN SONUÇLARI'dır (Tamam düğmesiyle).
struct OSGroupWeekView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let ref: GroupWeekRef
    var onClose: (() -> Void)? = nil

    var body: some View {
        ScrollView {
            if let week = engine.groupWeek(ref.gid, ref.ws) {
                content(GroupWeekBoard(week: week, engine: engine, blocked: groups.blocked))
            } else {
                OSHelpText(text: "Bu haftanın kaydı yok.")
                    .padding(.top, 20)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func content(_ board: GroupWeekBoard) -> some View {
        VStack(spacing: 10) {
            VStack(spacing: 2) {
                Text(verbatim: board.week.n)
                    .font(OSPal.text(28))
                    .foregroundColor(OSPal.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: OSFmt.weekRange(board.week.w) + " · haftanın sonuçları")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
            }
            .accessibilityElement(children: .combine)
            .padding(.top, 8)
            if board.iWon {
                HStack(spacing: 8) {
                    PixelArt(sprite: .osCrown, unit: 2)
                    Text("Tebrikler, bu haftanın birincisi sensin!")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.green)
                }
            }
            if let h = board.week.h {
                OSTeamResult(week: board.week, goal: h)
            }
            if board.rows.contains(where: { $0.s >= 60 }) {
                OSGroupBox(title: "Kürsü") {
                    podium(board)
                }
            }
            HStack(spacing: 8) {
                OSGroupBox(title: "Sıran") {
                    big(board.myRank.map { "\($0)." } ?? "-", color: OSPal.navy)
                }
                OSGroupBox(title: "Süren") {
                    big(TimeText.hmShort(board.mySeconds), color: OSPal.ink)
                }
                OSGroupBox(title: "Grup") {
                    big(TimeText.hmShort(board.total), color: OSPal.ink)
                }
            }
            if let prev = board.myPrevious {
                let diff = board.mySeconds - prev
                HStack(spacing: 8) {
                    PixelArt(sprite: diff >= 0 ? .osTrendUp : .osTrendDown, unit: 2)
                    Text(verbatim: "Önceki haftaya göre " + (diff >= 0 ? "+" : "−") + OSDuration.text(abs(diff)))
                        .font(OSPal.text(22))
                        .foregroundColor(diff >= 0 ? OSPal.green : OSPal.red)
                }
                .accessibilityElement(children: .combine)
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
            if let onClose {
                Button(action: onClose) {
                    Text("Tamam")
                        .font(OSPal.text(24))
                }
                .buttonStyle(OSButtonStyle(isDefault: true))
                .frame(height: 44)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 12)
    }

    /// İlk üç: ortada birinci, solda ikinci, sağda üçüncü; kabarık basamaklar
    private func podium(_ board: GroupWeekBoard) -> some View {
        let top = Array(board.rows.prefix(3).enumerated()).filter { $0.element.s >= 60 }
        let order = [1, 0, 2].compactMap { i in top.first { $0.offset == i } }
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(order, id: \.element.id) { item in
                column(item.offset, item.element)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private func column(_ i: Int, _ row: GroupWeekRow) -> some View {
        let height: CGFloat = i == 0 ? 70 : (i == 1 ? 50 : 36)
        return VStack(spacing: 4) {
            if i == 0 {
                PixelArt(sprite: .osCrown, unit: 2)
            }
            AvatarView(icon: row.i, frame: row.f, unit: i == 0 ? 2.25 : 1.75, look: .os)
            Text(verbatim: row.n)
                .font(OSPal.text(20))
                .foregroundColor(row.me == true ? OSPal.navy : OSPal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
            Text(verbatim: TimeText.hmShort(row.s))
                .font(OSPal.text(22))
                .foregroundColor(OSPal.ink)
            Text(verbatim: "\(i + 1)")
                .font(.pixel(16))
                .foregroundColor(OSPal.medal(i))
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(OSPal.face)
                .osRaised()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(i + 1). \(row.n), \(OSDuration.text(row.s))")
    }

    private func big(_ text: String, color: Color) -> some View {
        Text(verbatim: text)
            .font(OSPal.text(26))
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity)
    }

    private func rankRow(_ i: Int, _ row: GroupWeekRow) -> some View {
        let me = row.me == true
        let fg = me ? OSPal.light : OSPal.ink
        return HStack(spacing: 0) {
            Text(verbatim: "\(i + 1).")
                .foregroundColor(me ? OSPal.light : OSPal.medal(i))
                .padding(.leading, 8)
                .frame(width: 40, alignment: .leading)
            AvatarView(icon: row.i, frame: row.f, unit: 4.0 / 3.0, look: .os)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(verbatim: row.n)
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if me {
                        Text("Sen")
                            .font(OSPal.text(18))
                            .foregroundColor(OSPal.navy)
                            .padding(.horizontal, 4)
                            .background(OSPal.light)
                    }
                }
                if row.u != nil {
                    TitleTag(key: row.u, look: .os)
                }
            }
            .padding(.leading, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: OSDuration.text(row.s))
                .foregroundColor(fg)
                .fixedSize()
                .padding(.trailing, 10)
        }
        .font(OSPal.text(24))
        .padding(.vertical, 3)
        .frame(minHeight: 40)
        .background(me ? OSPal.navy : Color.clear)
        .accessibilityElement(children: .combine)
    }
}

/// Geçmiş haftalar: tablo; satıra dokununca o haftanın raporu açılır
struct OSGroupHistoryView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onWeek: (String) -> Void

    var body: some View {
        let weeks = engine.groupWeeks(membership.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: groups.snapshots[membership.id]?.name ?? membership.name)
                    .font(OSPal.text(28))
                    .foregroundColor(OSPal.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                if weeks.isEmpty {
                    OSHelpText(text: "Henüz biten bir hafta yok. Her pazartesi geçen hafta buraya eklenir: kim kaç saat "
                               + "çalıştı, kaçıncı oldu.")
                } else {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            OSHeaderCell(title: "Hafta")
                                .frame(width: 112)
                            OSHeaderCell(title: "Birinci")
                            OSHeaderCell(title: "Sıran", alignment: .trailing)
                                .frame(width: 64)
                        }
                        .frame(height: 24)
                        .accessibilityHidden(true)
                        ForEach(weeks, id: \.w) { w in
                            row(GroupWeekBoard(week: w, engine: engine, blocked: groups.blocked))
                        }
                    }
                    .padding(2)
                    .osField()
                    OSHelpText(text: "Bir haftaya dokununca o haftanın sıralaması açılır.")
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func row(_ board: GroupWeekBoard) -> some View {
        let first = board.rows.first
        return Button {
            onWeek(board.week.w)
        } label: {
            HStack(spacing: 0) {
                Text(verbatim: OSFmt.weekRange(board.week.w))
                    .foregroundColor(OSPal.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.leading, 8)
                    .frame(width: 112, alignment: .leading)
                HStack(spacing: 6) {
                    PixelArt(sprite: .osCrown, unit: 2)
                    Text(verbatim: (first?.n ?? "-") + " · " + TimeText.hmShort(first?.s ?? 0))
                        .foregroundColor(OSPal.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.leading, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: board.myRank.map { "\($0)/\(board.rows.count)" } ?? "-")
                    .foregroundColor(board.myRank == 1 ? OSPal.medal(0) : OSPal.navy)
                    .padding(.trailing, 10)
                    .frame(width: 64, alignment: .trailing)
            }
            .font(OSPal.text(22))
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(OSFmt.weekRange(board.week.w)). Birinci \(first?.n ?? ""). "
                            + "Senin sıran \(board.myRank.map { "\($0)" } ?? "yok").")
        .accessibilityAddTraits(.isButton)
    }
}

/// HAFTANIN SONUÇLARI: masaüstünde ortada "Haftalık rapor" penceresi
struct OSGroupWeekResultOverlay: View {
    let ref: GroupWeekRef
    let onClose: () -> Void

    var body: some View {
        ZStack {
            OSWallpaper()
            OSWindow(title: "HAFTALIK RAPOR", icon: .osGrup, onClose: onClose) {
                OSGroupWeekView(ref: ref, onClose: onClose)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
    }
}

// MARK: UZAY

/// Seyir raporu: bir haftanın sonuçları (monitörde). `onClose` varsa HAFTANIN SONUÇLARI'dır (TAMAM düğmesiyle).
struct UzayGroupWeekView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let ref: GroupWeekRef
    let back: String
    let onBack: () -> Void
    var onClose: (() -> Void)? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayPageHeader.tallHeight) {
                if let week = engine.groupWeek(ref.gid, ref.ws) {
                    content(GroupWeekBoard(week: week, engine: engine, blocked: groups.blocked))
                } else {
                    UzayHelp(text: "Bu haftanın kaydı yok.", size: 12, center: true)
                        .frame(width: UzayM.w)
                        .padding(.top, 20)
                }
            }
            UzayPageHeader(back: back, title: onClose == nil ? "SEYİR RAPORU" : "HAFTANIN SONUÇLARI",
                           subtitle: UzayFmt.weekRange(ref.ws), onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private func content(_ board: GroupWeekBoard) -> some View {
        let lead = board.rows.first?.s ?? 0
        return VStack(spacing: 0) {
            Text(verbatim: board.week.n)
                .font(.pixel(13.33))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .uzayGlow(radius: 2.5)
                .frame(height: 21.33)
                .padding(.horizontal, UzayM.text)
            if board.iWon {
                UzayHelp(text: "TEBRİKLER, BU HAFTANIN BİRİNCİSİ SENSİN!", color: UzayPal.amber, size: 11.33, center: true)
                    .padding(.top, 2)
            }
            if let h = board.week.h {
                UzayTeamResult(week: board.week, goal: h)
                    .padding(.top, 6)
            }
            if board.rows.contains(where: { $0.s >= 60 }) {
                podium(board)
                    .padding(.horizontal, UzayM.box)
                    .padding(.top, 6)
            }
            HStack(spacing: 6.67) {
                statBox("SIRAN", board.myRank.map { "\($0) / \(board.rows.count)" } ?? "-")
                statBox("SÜREN", TimeText.hmShort(board.mySeconds))
                statBox("GRUP", TimeText.hmShort(board.total))
            }
            .padding(.horizontal, UzayM.box)
            .frame(height: 33.33)
            .padding(.top, 8.67)
            if let prev = board.myPrevious {
                let diff = board.mySeconds - prev
                Text(verbatim: "ÖNCEKİ HAFTAYA GÖRE " + (diff >= 0 ? "+" : "-") + UzayFmt.dur(abs(diff)))
                    .font(UzayPal.vt(11.33))
                    .foregroundColor(diff >= 0 ? UzayPal.bright : UzayPal.amber)
                    .frame(height: 14)
                    .padding(.top, 6)
            }
            Rectangle()
                .fill(UzayPal.line)
                .frame(height: 0.67)
                .padding(.horizontal, UzayM.box)
                .padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(Array(board.rows.enumerated()), id: \.element.id) { i, row in
                    UzayFleetRow(rank: i, row: row.fleetRow, lead: lead)
                }
            }
            .padding(.top, 0.67)
            if let onClose {
                Button("TAMAM") {
                    Feedback.shared.tap()
                    onClose()
                }
                .buttonStyle(UzayButtonStyle(height: 29.33))
                .padding(.horizontal, UzayM.box)
                .padding(.top, 10.33)
            }
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// İlk üç: yeşil basamaklar; birincinin üstünde taç
    private func podium(_ board: GroupWeekBoard) -> some View {
        let top = Array(board.rows.prefix(3).enumerated()).filter { $0.element.s >= 60 }
        let order = [1, 0, 2].compactMap { i in top.first { $0.offset == i } }
        return HStack(alignment: .bottom, spacing: 5.33) {
            ForEach(order, id: \.element.id) { item in
                column(item.offset, item.element)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func column(_ i: Int, _ row: GroupWeekRow) -> some View {
        let height: CGFloat = i == 0 ? 34 : (i == 1 ? 24 : 17.33)
        return VStack(spacing: 2.67) {
            if i == 0 {
                PixelArt(sprite: .uzayCrown, unit: 1.3333)
            }
            AvatarView(icon: row.i, frame: row.f, unit: i == 0 ? 1.1667 : 1, look: .uzay)
            Text(verbatim: row.n)
                .font(UzayPal.vt(11.33))
                .foregroundColor(row.me == true ? UzayPal.bright : UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
            Text(verbatim: TimeText.hmShort(row.s))
                .font(UzayPal.vt(12.67))
                .foregroundColor(UzayPal.bright)
                .uzayGlow(radius: 1.5)
            ZStack {
                Rectangle()
                    .fill(i == 0 ? UzayPal.fill2 : UzayPal.dark)
                Rectangle()
                    .strokeBorder(i == 0 ? UzayPal.bright : UzayPal.text, lineWidth: 0.67)
                Text(verbatim: "\(i + 1)")
                    .font(.pixel(10.67))
                    .foregroundColor(UzayPal.bright)
                    .uzayGlow(radius: 2)
            }
            .frame(height: height)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(i + 1). \(row.n), \(UzayFmt.dur(row.s))")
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
}

/// Geçmiş haftalar (Filo'dan)
struct UzayGroupHistoryView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onBack: () -> Void
    let onWeek: (String) -> Void

    var body: some View {
        let weeks = engine.groupWeeks(membership.id)
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayPageHeader.tallHeight) {
                VStack(alignment: .leading, spacing: 5.33) {
                    if weeks.isEmpty {
                        UzayHelp(text: "Henüz biten bir hafta yok. Her pazartesi geçen hafta buraya eklenir: kim kaç saat "
                                 + "çalıştı, kaçıncı oldu.", size: 12)
                            .padding(.horizontal, UzayM.text)
                            .padding(.top, 4)
                    } else {
                        ForEach(weeks, id: \.w) { w in
                            row(GroupWeekBoard(week: w, engine: engine, blocked: groups.blocked))
                        }
                    }
                    Color.clear.frame(height: 10)
                }
                .padding(.top, 2.67)
                .frame(width: UzayM.w, alignment: .leading)
            }
            UzayPageHeader(back: "FİLO", title: "GEÇMİŞ HAFTALAR",
                           subtitle: groups.snapshots[membership.id]?.name ?? membership.name, onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private func row(_ board: GroupWeekBoard) -> some View {
        let first = board.rows.first
        return Button {
            Feedback.shared.tap()
            onWeek(board.week.w)
        } label: {
            HStack(spacing: 6.67) {
                VStack(alignment: .leading, spacing: 3.33) {
                    Text(verbatim: UzayFmt.weekRange(board.week.w))
                        .font(UzayPal.vt(13.33))
                        .foregroundColor(UzayPal.text)
                    HStack(spacing: 4) {
                        UzayStar()
                            .fill(UzayPal.amber)
                            .frame(width: 7.33, height: 7.33)
                        Text(verbatim: (first?.n ?? "-") + " " + TimeText.hmShort(first?.s ?? 0))
                            .font(UzayPal.vt(12))
                            .foregroundColor(UzayPal.bright)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("SIRAN")
                        .font(.pixel(7.33))
                        .foregroundColor(UzayPal.dim)
                    Text(verbatim: board.myRank.map { "\($0)/\(board.rows.count)" } ?? "-")
                        .font(UzayPal.vt(16))
                        .foregroundColor(UzayPal.bright)
                        .uzayGlow(radius: 2)
                }
                UzayTriangle(left: false)
                    .fill(UzayPal.text)
                    .frame(width: 6, height: 8)
            }
            .padding(.horizontal, 6.67)
            .padding(.vertical, 5.33)
            .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, UzayM.box)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(UzayFmt.weekRange(board.week.w)). Birinci \(first?.n ?? ""). "
                            + "Senin sıran \(board.myRank.map { "\($0)" } ?? "yok").")
        .accessibilityAddTraits(.isButton)
    }
}
