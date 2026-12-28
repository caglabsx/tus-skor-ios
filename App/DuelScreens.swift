import SwiftUI

// DÜELLO ekranları (1.4, şimdilik ARCADE): GRUP > DÜELLO sayfası (davetler, bugün, yaklaşan, bitenler),
// DÜELLO İSTE, düello günü VS ekranı (çok kişide sıralı liste) ve ertesi günün sonuç ekranı.

enum DuelPage: Equatable {
    case create
    case live(String)
    case result(String)
}

/// GRUP > DÜELLO: kendi alt sayfalarıyla
struct DuelHubScreen: View {
    let membership: GroupMembership
    @Binding var page: DuelPage?
    let onBack: () -> Void
    var onStopwatch: () -> Void = {}

    var body: some View {
        NavLayer(open: page != nil, onBack: { page = nil }) {
            DuelHomeScreen(membership: membership, onBack: onBack, onOpen: { page = $0 })
        } top: {
            switch page {
            case .create?:
                DuelCreateScreen(membership: membership, onBack: { page = nil })
            case .live(let id)?:
                DuelLiveScreen(membership: membership, duelID: id, onBack: { page = nil }, onStopwatch: onStopwatch)
            case .result(let id)?:
                DuelResultScreen(logID: id, onClose: { page = nil })
            case nil:
                EmptyView()
            }
        }
    }
}

/// Ortak parçalar
enum DuelUI {
    /// "SEN vs SELEN, AYŞE"
    static func versus(_ names: [String]) -> String {
        names.isEmpty ? "SEN" : "SEN vs " + names.joined(separator: ", ")
    }

    static func statusText(_ p: DuelCenter.Player, phase: DuelCenter.Phase) -> (String, Color) {
        switch p.answer {
        case .creator:
            return ("AÇAN", Pal.green)
        case .yes:
            return (p.me ? "KABUL ETTİN" : "KABUL ETTİ", Pal.green)
        case .no:
            return (p.me ? "REDDETTİN" : "REDDETTİ", Pal.red)
        case .waiting:
            if phase != .invite {
                return ("KATILMADI", Pal.grey)
            }
            return (p.me ? "CEVAP BEKLİYOR" : "CEVAP BEKLENİYOR", p.me ? Pal.yellow : Pal.grey)
        }
    }

    /// Önde olan ve fark
    static func lead(_ item: DuelCenter.Item) -> (title: String, detail: String) {
        let r = item.ranked
        guard let first = r.first else { return ("", "") }
        let second = r.count > 1 ? r[1].seconds : 0
        if r.count > 1 && first.seconds == second {
            return ("BERABERE GİDİYOR", "BİR DAKİKA ÇALIŞAN ÖNE GEÇER")
        }
        if first.me {
            return ("ÖNDESİN", "FARK +" + TimeText.hmsShort(first.seconds - second))
        }
        let mine = item.me?.seconds ?? 0
        return ("\(first.name) ÖNDE", "GEÇMEK İÇİN " + TimeText.hmsShort(first.seconds - mine + 1) + " DAHA")
    }
}

// MARK: DÜELLO sayfası

struct DuelHomeScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onBack: () -> Void
    let onOpen: (DuelPage) -> Void
    /// İPTAL ET ve VAZGEÇ iki dokunuşla: önce "EMİN MİSİN?"
    @State private var confirm: String? = nil

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            ScrollView {
                content(now: context.date)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await groups.refresh(membership.id)
            }
        }
    }

    private func content(now: Date) -> some View {
        let gid = membership.id
        let items = DuelCenter.items(gid: gid, snapshot: groups.snapshots[gid], membership: membership,
                                     engine: engine, now: now)
        let invites = items.filter { $0.phase == .invite && !$0.mine && $0.me?.answer != .yes }
        let today = items.filter { $0.phase == .live && $0.me?.inGame == true }
        let upcoming = items.filter { $0.phase == .invite && ($0.mine || $0.me?.answer == .yes) }
        let waiting = items.filter { $0.phase == .waitingResult && $0.me?.inGame == true }
        let logs = Array((engine.data.duelLog ?? []).filter { $0.g == gid }.sorted { $0.day > $1.day }.prefix(20))
        let busy = DuelCenter.busyDays(engine: engine, now: now)
        let rec = DuelCenter.record(gid: gid, engine: engine)
        return VStack(spacing: 14) {
            HStack {
                BackLink(label: "GRUP", action: onBack)
                Spacer()
            }
            VStack(spacing: 8) {
                ShadowText(text: "DÜELLO", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 3)
                Text(verbatim: groups.snapshots[gid]?.name ?? membership.name)
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                    .lineLimit(1)
            }
            HStack(spacing: 0) {
                recordCell("KAZANDI", rec[0], Pal.green)
                recordCell("KAYBETTİ", rec[1], Pal.red)
                recordCell("BERABERE", rec[2], .white)
            }
            .pixelBox(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
            Button {
                onOpen(.create)
            } label: {
                Text("DÜELLO İSTE")
            }
            .buttonStyle(PillButtonStyle(kind: .danger))
            if items.isEmpty && logs.isEmpty {
                ArcadeNote(text: "Henüz düellon yok. DÜELLO İSTE ile grubundan birini bir gün için düelloya çağır: "
                           + "o gün en çok çalışan kazanır.")
                    .padding(.horizontal, 4)
            }
            ForEach(invites) { item in
                inviteCard(item, busy: busy)
            }
            if !today.isEmpty {
                section("BUGÜN")
                ForEach(today) { item in
                    todayRow(item)
                }
            }
            if !upcoming.isEmpty {
                section("YAKLAŞAN")
                ForEach(upcoming) { item in
                    upcomingRow(item)
                }
            }
            if !waiting.isEmpty || !logs.isEmpty {
                section("BİTENLER")
                VStack(spacing: 0) {
                    ForEach(waiting) { item in
                        pastRow(day: item.day, names: item.rivals.map(\.name), result: nil)
                    }
                    ForEach(logs) { log in
                        Button {
                            onOpen(.result(log.id))
                        } label: {
                            pastRow(day: log.day, names: log.rows.filter { $0.me != true }.map(\.n), result: log.r)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .pixelBox(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    private func section(_ title: String) -> some View {
        Text(verbatim: title)
            .font(.pixel(8))
            .foregroundColor(Pal.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func recordCell(_ label: String, _ n: Int, _ color: Color) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(7))
                .foregroundColor(Pal.grey)
            Text(verbatim: "\(n)")
                .font(.pixel(12))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label.lowercased(with: Locale(identifier: "tr_TR"))): \(n)")
    }

    private func inviteCard(_ item: DuelCenter.Item, busy: Set<String>) -> some View {
        let creator = item.players.first { $0.answer == .creator }
        let mine = item.me?.answer
        let clash = busy.contains(item.day)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DÜELLO DAVETİ!")
                    .font(.pixel(9))
                    .foregroundColor(Pal.red)
                Spacer()
                if mine == .waiting {
                    Text("YENİ")
                        .font(.pixel(7))
                        .foregroundColor(Pal.grey)
                }
            }
            HStack(spacing: 10) {
                AvatarView(icon: creator?.icon, frame: creator?.frame, unit: 4.0 / 3.0)
                Text(verbatim: "\(creator?.name ?? "") seni düelloya çağırdı")
                    .font(.pixel(8))
                    .foregroundColor(.white)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: DuelCenter.dayText(item.day))
                .font(.pixel(10))
                .foregroundColor(Pal.yellow)
            VStack(spacing: 8) {
                ForEach(item.players.filter { $0.answer != .creator }) { p in
                    statusRow(p, phase: item.phase)
                }
            }
            if clash && mine != .yes {
                Text("Bu gün başka bir düellon var. Bir günde tek düello olur.")
                    .font(.pixel(7))
                    .foregroundColor(Pal.grey)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button("REDDET") {
                    answer(item, false)
                }
                .buttonStyle(PillButtonStyle(kind: .secondary))
                .disabled(mine == .no)
                Button("KABUL ET") {
                    answer(item, true)
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .disabled(clash)
            }
        }
        .padding(12)
        .background(Color(rgb: 0x1a0a0a))
        .overlay(Rectangle().strokeBorder(Pal.red, lineWidth: 3))
    }

    private func statusRow(_ p: DuelCenter.Player, phase: DuelCenter.Phase) -> some View {
        let s = DuelUI.statusText(p, phase: phase)
        return HStack(spacing: 8) {
            Text(verbatim: p.me ? "SEN" : p.name)
                .foregroundColor(p.me ? Pal.yellow : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 6)
            Text(verbatim: s.0)
                .foregroundColor(s.1)
                .lineLimit(1)
        }
        .font(.pixel(8))
        .accessibilityElement(children: .combine)
    }

    private func todayRow(_ item: DuelCenter.Item) -> some View {
        let lead = DuelUI.lead(item)
        return Button {
            onOpen(.live(item.id))
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(verbatim: DuelUI.versus(item.rivals.map(\.name)))
                        .font(.pixel(8))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(verbatim: lead.title + " · " + lead.detail)
                        .font(.pixel(7))
                        .foregroundColor(Pal.cyan)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("VS >")
                    .font(.pixel(8))
                    .foregroundColor(Pal.cyan)
            }
            .padding(10)
            .frame(minHeight: 52)
            .background(Pal.boxBG)
            .overlay(Rectangle().strokeBorder(Pal.cyan, lineWidth: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Düello ekranını açar")
    }

    private func upcomingRow(_ item: DuelCenter.Item) -> some View {
        let others = item.players.filter { !$0.me }
        let accepted = item.rivals.count
        let status: String
        if item.mine {
            status = accepted == 0 ? "CEVAP BEKLENİYOR" : "\(accepted) KİŞİ KABUL ETTİ"
        } else {
            status = "KABUL ETTİN"
        }
        let key = item.id
        let asking = confirm == key
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 7) {
                Text(verbatim: DuelCenter.dayText(item.day))
                    .font(.pixel(8))
                    .foregroundColor(Pal.yellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: DuelUI.versus(others.map(\.name)))
                    .font(.pixel(7))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: status)
                    .font(.pixel(6))
                    .foregroundColor(Pal.grey)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                if asking {
                    confirm = nil
                    if item.mine {
                        engine.cancelDuel(item.id)
                    } else {
                        engine.answerDuel(item.gid, item.id, false)
                    }
                    push()
                } else {
                    confirm = key
                }
            } label: {
                Text(verbatim: asking ? "EMİN MİSİN?" : (item.mine ? "İPTAL ET" : "VAZGEÇ"))
                    .font(.pixel(7))
                    .foregroundColor(Pal.red)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .overlay(Rectangle().strokeBorder(Pal.red, lineWidth: 2))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.mine ? "Düelloyu iptal et" : "Düellodan vazgeç")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Pal.boxBG)
        .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 3))
    }

    private func pastRow(day: String, names: [String], result: String?) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: DuelCenter.shortDay(day))
                .foregroundColor(Pal.grey)
                .frame(width: 58, alignment: .leading)
            Text(verbatim: DuelUI.versus(names))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let result {
                Text(verbatim: DuelCenter.resultText(result))
                    .foregroundColor(DuelCenter.resultColor(result))
            } else {
                Text("SONUÇ BEKLENİYOR")
                    .foregroundColor(Pal.grey)
            }
        }
        .font(.pixel(7))
        .padding(.horizontal, 10)
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Pal.boxLine)
                .frame(height: 2)
        }
        .accessibilityElement(children: .combine)
    }

    private func answer(_ item: DuelCenter.Item, _ yes: Bool) {
        engine.answerDuel(item.gid, item.id, yes)
        push()
    }

    private func push() {
        Task { @MainActor in
            await groups.pushMine()
        }
    }
}

// MARK: DÜELLO İSTE

struct DuelCreateScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let onBack: () -> Void
    @State private var picked: [String] = []
    @State private var day: String? = nil

    var body: some View {
        let now = Date()
        let snap = groups.snapshots[membership.id]
        let others = (snap?.members ?? [])
            .filter { !$0.me && !groups.blocked.contains($0.blockKey) }
            .sorted { $0.payload.n < $1.payload.n }
        let today = DayKey.key(now)
        let days = (1...DuelRules.daysAhead).map { DayKey.add(today, $0) }
        let busy = DuelCenter.busyDays(engine: engine, now: now)
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "DÜELLO", action: onBack)
                    Spacer()
                }
                VStack(spacing: 10) {
                    ShadowText(text: "DÜELLO İSTE", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 3)
                    Text("GÜNÜN SONUNDA EN ÇOK ÇALIŞAN KAZANIR")
                        .font(.pixel(7))
                        .foregroundColor(Pal.grey)
                        .multilineTextAlignment(.center)
                }
                HStack {
                    Text("KİMİNLE?")
                        .foregroundColor(Pal.red)
                    Spacer()
                    Text(verbatim: "\(picked.count) / \(DuelRules.maxInvites) SEÇİLDİ")
                        .foregroundColor(picked.isEmpty ? Pal.grey : Pal.green)
                }
                .font(.pixel(8))
                if others.isEmpty {
                    ArcadeNote(text: snap == nil ? "Grup yükleniyor..."
                               : "Grubunda henüz başka kimse yok. Önce arkadaşlarını DAVET ET ile gruba çağır.")
                        .padding(.horizontal, 4)
                } else {
                    VStack(spacing: 6) {
                        ForEach(others) { member in
                            friendRow(member)
                        }
                    }
                }
                Text("HANGİ GÜN?")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 4) {
                    ForEach(days, id: \.self) { key in
                        dayChip(key, first: key == days.first, busy: busy.contains(key))
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: summary(others: others))
                        .font(.pixel(7))
                        .foregroundColor(.white)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Sabah 04:00'ten ertesi sabah 04:00'e kadar çalışılan süre sayılır. Elle eklenen süre de "
                         + "sayılır, ama gün bittikten sonra eklenen sayılmaz. Gün başlayana kadar en az biri kabul "
                         + "etmezse düello iptal olur.")
                        .font(.pixel(6))
                        .foregroundColor(Pal.grey)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pixelBox(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                Button("DÜELLO İSTE") {
                    create()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .disabled(picked.isEmpty || day == nil)
                .padding(.top, 4)
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            if day == nil {
                day = days.first { !busy.contains($0) }
            }
        }
    }

    private func friendRow(_ member: GroupSync.Member) -> some View {
        let key = member.blockKey
        let on = picked.contains(key)
        let old = member.payload.du == nil
        let full = !on && picked.count >= DuelRules.maxInvites
        return Button {
            if on {
                picked.removeAll { $0 == key }
            } else if !old && !full {
                picked.append(key)
            }
        } label: {
            HStack(spacing: 10) {
                Rectangle()
                    .fill(on ? Pal.yellow : Color.clear)
                    .frame(width: 18, height: 18)
                    .overlay(Rectangle().strokeBorder(on ? Pal.yellow : Pal.grey, lineWidth: 3))
                AvatarView(icon: member.payload.i, frame: member.payload.f, unit: 4.0 / 3.0)
                Text(verbatim: member.payload.n)
                    .font(.pixel(10))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if old {
                    Text("1.4 GEREKİR")
                        .font(.pixel(6))
                        .foregroundColor(Pal.grey)
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 52)
            .background(Pal.boxBG)
            .overlay(Rectangle().strokeBorder(on ? Pal.yellow : Pal.boxLine, lineWidth: 3))
            .opacity(old || full ? 0.5 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(old)
        .accessibilityLabel(member.payload.n + (old ? ", Chronie 1.4 gerekir" : ""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func dayChip(_ key: String, first: Bool, busy: Bool) -> some View {
        let on = day == key
        let p = DayKey.parts(key)
        return Button {
            if !busy {
                day = key
            }
        } label: {
            VStack(spacing: 7) {
                Text(verbatim: DayFormat.weekdays[DayKey.weekdayIndex(key)])
                    .font(.pixel(6))
                Text(verbatim: "\(p.d)")
                    .font(.pixel(11))
                Text(verbatim: busy ? "DOLU" : (first ? "YARIN" : " "))
                    .font(.pixel(5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundColor(on ? Color(rgb: 0x2a1f00) : (busy ? Color(rgb: 0x5c5c78) : .white))
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(on ? Pal.yellow : Pal.boxBG)
            .overlay(Rectangle().strokeBorder(on ? Pal.yellow : Pal.boxLine, lineWidth: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .accessibilityLabel(DuelCenter.dayText(key) + (busy ? ", başka düellon var" : ""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func summary(others: [GroupSync.Member]) -> String {
        let names = others.filter { picked.contains($0.blockKey) }.map { $0.payload.n }
        guard !names.isEmpty else { return "Düello için en az bir arkadaşını seç." }
        guard let day else { return DuelUI.versus(names) }
        return DuelUI.versus(names) + " · " + DuelCenter.dayText(day)
    }

    private func create() {
        guard let day, !picked.isEmpty else { return }
        let id = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(16))
        engine.addDuel(Duel(id: id, g: membership.id, day: day, who: picked, at: Date().ms))
        Task { @MainActor in
            await groups.pushMine()
        }
        onBack()
    }
}

// MARK: Düello günü

struct DuelLiveScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let membership: GroupMembership
    let duelID: String
    let onBack: () -> Void
    let onStopwatch: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                content(now: context.date)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await groups.refresh(membership.id)
            }
        }
    }

    private func content(now: Date) -> some View {
        let item = DuelCenter.items(gid: membership.id, snapshot: groups.snapshots[membership.id],
                                    membership: membership, engine: engine, now: now)
            .first { $0.id == duelID }
        return VStack(spacing: 14) {
            HStack {
                BackLink(label: "DÜELLO", action: onBack)
                Spacer()
            }
            if let item {
                let ranked = item.ranked
                if ranked.count == 2, let me = ranked.first(where: \.me), let rival = ranked.first(where: { !$0.me }) {
                    versus(item, me: me, rival: rival, now: now)
                } else {
                    group(item, now: now)
                }
                Text("Elle eklenen süre de sayılır; gün bitmeden ekle.")
                    .font(.pixel(7))
                    .foregroundColor(Pal.grey)
                    .multilineTextAlignment(.center)
                Button("KRONOMETREYE GİT", action: onStopwatch)
                    .buttonStyle(PillButtonStyle(kind: .primary))
            } else {
                ArcadeNote(text: "Bu düello artık yok.")
                    .padding(.horizontal, 4)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    private func header(_ item: DuelCenter.Item, now: Date, size: CGFloat) -> some View {
        let end = DuelRules.span(item.day).end
        let left = max(0, Int((end - now.ms) / 1000))
        return VStack(spacing: 8) {
            ShadowText(text: "DÜELLO", size: size, color: Pal.yellow, shadow: Pal.red, offset: 3)
            Text(verbatim: DuelCenter.dayText(item.day) + (item.ranked.count > 2 ? " · \(item.ranked.count) KİŞİ" : ""))
                .font(.pixel(8))
                .foregroundColor(Pal.grey)
            Text(verbatim: item.phase == .live ? "BİTİŞE " + TimeText.hmsShort(left) : "DÜELLO BİTTİ")
                .font(.pixel(8))
                .foregroundColor(Pal.cyan)
        }
    }

    private func status(_ p: DuelCenter.Player) -> (String, Color) {
        if p.live {
            return ("ÇALIŞIYOR", Pal.green)
        }
        if p.me && engine.phase == .paused {
            return ("MOLADA", Pal.yellow)
        }
        return ("DURDU", Pal.grey)
    }

    // İki kişi: dövüş oyunu gibi
    private func versus(_ item: DuelCenter.Item, me: DuelCenter.Player, rival: DuelCenter.Player, now: Date) -> some View {
        let top = max(1, max(me.seconds, rival.seconds))
        let lead = DuelUI.lead(item)
        return VStack(spacing: 14) {
            VStack(spacing: 6) {
                HStack {
                    Text(verbatim: "SEN")
                        .foregroundColor(Pal.yellow)
                    Spacer()
                    Text(verbatim: rival.name)
                        .foregroundColor(Pal.cyan)
                        .lineLimit(1)
                }
                .font(.pixel(7))
                HStack(spacing: 6) {
                    bar(Double(me.seconds) / Double(top), color: Pal.yellow, fromRight: true)
                    Text("KO")
                        .font(.pixel(9))
                        .foregroundColor(Pal.red)
                    bar(Double(rival.seconds) / Double(top), color: Pal.cyan, fromRight: false)
                }
            }
            .accessibilityHidden(true)
            header(item, now: now, size: 18)
            HStack(alignment: .center, spacing: 4) {
                fighter(me, mirrored: false)
                ShadowText(text: "VS", size: 28, color: Pal.red, shadow: Pal.yellow, offset: 3)
                    .rotationEffect(.degrees(-8))
                    .accessibilityHidden(true)
                fighter(rival, mirrored: true)
            }
            VStack(spacing: 8) {
                Text(verbatim: lead.title)
                    .font(.pixel(9))
                    .foregroundColor(Pal.cyan)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(verbatim: lead.detail)
                    .font(.pixel(7))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(Pal.boxBG)
            .overlay(Rectangle().strokeBorder(Pal.cyan, lineWidth: 3))
            .accessibilityElement(children: .combine)
        }
    }

    private func fighter(_ p: DuelCenter.Player, mirrored: Bool) -> some View {
        let s = status(p)
        return VStack(spacing: 10) {
            AvatarView(icon: p.icon, frame: p.frame, unit: 4)
                .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            Text(verbatim: p.me ? "SEN" : p.name)
                .font(.pixel(10))
                .foregroundColor(p.me ? Pal.yellow : Pal.cyan)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(verbatim: TimeText.hmsShort(p.seconds))
                .font(.pixel(14))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 6) {
                if p.live {
                    LiveDot()
                }
                Text(verbatim: s.0)
                    .font(.pixel(7))
                    .foregroundColor(s.1)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.me ? "Sen" : p.name): \(TimeText.spoken(p.seconds)), \(s.0.lowercased(with: Locale(identifier: "tr_TR")))")
    }

    private func bar(_ fraction: Double, color: Color, fromRight: Bool) -> some View {
        GeometryReader { g in
            ZStack(alignment: fromRight ? .trailing : .leading) {
                Rectangle()
                    .fill(Color(rgb: 0x3a0000))
                Rectangle()
                    .fill(color)
                    .frame(width: g.size.width * CGFloat(min(1, max(0, fraction))))
            }
        }
        .frame(height: 14)
        .overlay(Rectangle().strokeBorder(Color.white, lineWidth: 3))
    }

    // Üç ve daha fazla kişi: sıralı liste
    private func group(_ item: DuelCenter.Item, now: Date) -> some View {
        let ranked = item.ranked
        let top = max(1, ranked.first?.seconds ?? 1)
        let out = item.players.filter { !$0.inGame }
        return VStack(spacing: 12) {
            header(item, now: now, size: 16)
            ForEach(Array(ranked.enumerated()), id: \.element.id) { i, p in
                let s = status(p)
                let c = GroupBoard.color(i)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Text(verbatim: "\(i + 1).")
                            .foregroundColor(c)
                            .frame(width: 30, alignment: .leading)
                        AvatarView(icon: p.icon, frame: p.frame, unit: 4.0 / 3.0)
                        Text(verbatim: p.me ? "SEN" : p.name)
                            .foregroundColor(p.me ? Pal.yellow : .white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(verbatim: TimeText.hmShort(p.seconds))
                            .foregroundColor(c)
                    }
                    .font(.pixel(10))
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color(rgb: 0x3a0000))
                            Rectangle()
                                .fill(p.me ? Pal.cyan : c)
                                .frame(width: g.size.width * CGFloat(p.seconds) / CGFloat(top))
                        }
                    }
                    .frame(height: 12)
                    .overlay(Rectangle().strokeBorder(Color.white, lineWidth: 2))
                    HStack(spacing: 6) {
                        if p.live {
                            LiveDot()
                        }
                        Text(verbatim: s.0)
                            .foregroundColor(s.1)
                        Spacer()
                        if i > 0, let first = ranked.first, p.me {
                            Text(verbatim: "1.'YE " + TimeText.hmShort(first.seconds - p.seconds))
                                .foregroundColor(Pal.cyan)
                        }
                    }
                    .font(.pixel(6))
                }
                .padding(10)
                .background(p.me ? Pal.yellow.opacity(0.08) : Pal.boxBG)
                .overlay(Rectangle().strokeBorder(i == 0 || p.me ? Pal.yellow : Pal.boxLine, lineWidth: 3))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(i + 1). \(p.me ? "sen" : p.name), \(TimeText.spoken(p.seconds))")
            }
            ForEach(out) { p in
                HStack(spacing: 10) {
                    AvatarView(icon: p.icon, frame: p.frame, unit: 1)
                    Text(verbatim: p.name)
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: p.answer == .no ? "REDDETTİ" : "KATILMADI")
                        .font(.pixel(6))
                        .foregroundColor(Pal.grey)
                }
                .padding(.horizontal, 10)
            }
            Text("Gün sonunda birinci olan kazanır. Birincilikte eşitlik olursa berabere.")
                .font(.pixel(6))
                .foregroundColor(Pal.grey)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: Sonuç

struct DuelResultScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let logID: String
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let log = (engine.data.duelLog ?? []).first(where: { $0.id == logID }) {
                    content(log)
                } else {
                    ArcadeNote(text: "Bu düellonun sonucu bulunamadı.")
                    Button("TAMAM", action: onClose)
                        .buttonStyle(PillButtonStyle(kind: .primary))
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            engine.markDuelSeen(logID)
        }
    }

    @ViewBuilder
    private func content(_ log: DuelLog) -> some View {
        let me = log.rows.first { $0.me == true }
        let winner = log.rows.first
        let wins = DuelCenter.wins(engine: engine)
        let rec = DuelCenter.record(gid: log.g, engine: engine)
        Text(verbatim: "DÜELLO BİTTİ · " + DuelCenter.dayText(log.day))
            .font(.pixel(8))
            .foregroundColor(Pal.grey)
            .multilineTextAlignment(.center)
        ShadowText(text: log.r == "w" ? "KAZANDIN!" : (log.r == "d" ? "BERABERE!" : "KAYBETTİN"), size: 20,
                   color: log.r == "l" ? Pal.red : Pal.yellow, shadow: log.r == "l" ? Color(rgb: 0x3a0000) : Pal.red,
                   offset: 3)
        VStack(spacing: 4) {
            if log.r == "w" {
                PixelArt(sprite: .crown, unit: 4, tint: Pal.yellow)
            }
            AvatarView(icon: me?.i, frame: me?.f, unit: 4)
        }
        .accessibilityHidden(true)
        if log.r == "l", let winner {
            Text(verbatim: "KAZANAN: \(winner.n)")
                .font(.pixel(9))
                .foregroundColor(Pal.yellow)
        }
        VStack(spacing: 4) {
            ForEach(Array(log.rows.enumerated()), id: \.offset) { i, row in
                HStack(spacing: 10) {
                    Text(verbatim: "\(i + 1).")
                        .foregroundColor(GroupBoard.color(i))
                        .frame(width: 30, alignment: .leading)
                    Text(verbatim: row.me == true ? "SEN" : row.n)
                        .foregroundColor(row.me == true ? Pal.yellow : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: TimeText.hmShort(row.s))
                        .foregroundColor(GroupBoard.color(i))
                }
                .font(.pixel(9))
                .frame(minHeight: 26)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Pal.boxBG)
        .overlay(Rectangle().strokeBorder(Pal.yellow, lineWidth: 3))
        Text(verbatim: log.r == "w" ? "+1 GALİBİYET" : (log.r == "d" ? "+1 BERABERLİK" : "BİR DAHAKİNE!"))
            .font(.pixel(8))
            .foregroundColor(log.r == "w" ? Pal.green : Pal.grey)
        VStack(alignment: .leading, spacing: 8) {
            Text("DÜELLOCU ROZETLERİ")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            HStack(spacing: 8) {
                ForEach(0..<BadgeCatalog.duelBadges.count, id: \.self) { i in
                    badgeBox(id: BadgeCatalog.duelBadges[i].0, need: BadgeCatalog.duelBadges[i].1, wins: wins)
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("PROFİLİNDE: DÜELLO")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            HStack(spacing: 8) {
                recordBox("KAZANDI", rec[0], Pal.green)
                recordBox("KAYBETTİ", rec[1], Pal.red)
                recordBox("BERABERE", rec[2], .white)
            }
        }
        Button("TAMAM", action: onClose)
            .buttonStyle(PillButtonStyle(kind: .primary))
            .padding(.top, 6)
    }

    private func badgeBox(id: String, need: Int, wins: Int) -> some View {
        let on = wins >= need
        let tier = BadgeCatalog.tiers[id] ?? .bronz
        return VStack(spacing: 7) {
            CoinView(glyph: "sword", palette: tier.palette, on: on, unit: 2)
            Text(verbatim: "\(need) GALİBİYET")
                .font(.pixel(6))
                .foregroundColor(on ? .white : Pal.grey)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: on ? "KAZANDIN" : "\(min(wins, need))/\(need)")
                .font(.pixel(6))
                .foregroundColor(on ? Pal.green : Pal.grey)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(Pal.boxBG)
        .overlay(Rectangle().strokeBorder(on ? Color(rgb: tier.palette.colors.face) : Pal.boxLine, lineWidth: 3))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(need) galibiyet rozeti: \(on ? "kazanıldı" : "\(min(wins, need)) / \(need)")")
    }

    private func recordBox(_ label: String, _ n: Int, _ color: Color) -> some View {
        VStack(spacing: 7) {
            Text(verbatim: label)
                .font(.pixel(6))
                .foregroundColor(Pal.grey)
            Text(verbatim: "\(n)")
                .font(.pixel(14))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(Pal.boxBG)
        .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 3))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label.lowercased(with: Locale(identifier: "tr_TR"))): \(n)")
    }
}

/// Ertesi gün açılışta ekranı kaplayan sonuç (ARCADE)
struct DuelResultOverlay: View {
    let logID: String
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            StarField()
            DuelResultScreen(logID: logID, onClose: onClose)
                .padding(.horizontal, 20)
        }
        .preferredColorScheme(.dark)
    }
}
