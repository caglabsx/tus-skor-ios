import SwiftUI

// MARK: Takvim (SEYİR DEFTERİ)

/// UZAY: ay görünümü. Günler çalışılan süreye göre yeşilin tonlarıyla dolar; en iyi gün yıldızlı, bugün çift çerçeveli.
struct UzayCalendarView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @Binding var month: MonthRef
    let onOpenDay: (String) -> Void

    /// Gün kutularının dolgusu: 0 boş, 1 (<3 sa) ... 5 (10+ sa)
    static let fills: [Color] = [.clear, UzayPal.fill1, UzayPal.fill2, UzayPal.fill3, UzayPal.fill4, UzayPal.bright]

    static func level(_ total: Int) -> Int {
        if total < 60 { return 0 }
        let m = total / 60
        if m < 180 { return 1 }
        if m < 300 { return 2 }
        if m < 420 { return 3 }
        if m < 600 { return 4 }
        return 5
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 30)) { context in
            page(now: context.date)
        }
    }

    private func page(now: Date) -> some View {
        let today = DayKey.key(now)
        let current = MonthRef.of(today)
        let totals = engine.dayTotals(at: now)
        let first = engine.firstDay(at: now)
        let hi = totals.values.max() ?? 0
        let keys = month.keys
        let lead = DayKey.weekdayIndex(keys[0])
        let rows = (lead + keys.count + 6) / 7
        let minIndex = min(MonthRef.of(first).index, current.index - 12)
        let monthTotal = keys.reduce(0) { $0 + (totals[$1] ?? 0) }
        let avg = engine.average(of: keys, totals: totals, firstDay: first, today: today)
        let todayCol = month == current ? DayKey.weekdayIndex(today) : -1
        let w = UzayM.w
        let gx: CGFloat = 2.67
        let cw = (w - gx * 2) / 7
        let gridTop: CGFloat = 110.67
        let ch = min(44, (340.5 - gridTop) / CGFloat(rows))
        let gridBottom = gridTop + ch * CGFloat(rows)
        return ZStack(alignment: .topLeading) {
            UzayTabTitle(text: "SEYİR DEFTERİ")
            monthRow(canBack: month.index > minIndex, canForward: month.index < current.index)
                .position(x: w / 2, y: 34.67)
            VStack(spacing: 0) {
                UzayLeader(label: "TOPLAM", value: UzayFmt.dur(monthTotal), size: 14.67)
                    .frame(height: 15.33)
                UzayLeader(label: "ORTALAMA", value: avg.map { UzayFmt.dur(Int(($0 / 60).rounded()) * 60) } ?? "-", size: 14.67)
                    .frame(height: 15.33)
            }
            .frame(width: w)
            .position(x: w / 2, y: 67)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    Text(verbatim: DayFormat.weekdays[i])
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(i == todayCol ? UzayPal.text : UzayPal.dim)
                        .frame(width: cw)
                }
            }
            .frame(width: w - gx * 2, height: 12)
            .position(x: w / 2, y: 97.33)
            .accessibilityHidden(true)
            Rectangle()
                .fill(UzayPal.line)
                .frame(width: w - gx * 2, height: 0.67)
                .position(x: w / 2, y: 105.33)
            VStack(spacing: 0) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let i = r * 7 + c - lead
                            if i >= 0 && i < keys.count {
                                dayCell(keys[i], today: today, first: first, totals: totals, hi: hi)
                                    .padding(1.33)
                                    .frame(width: cw, height: ch)
                                    .zIndex(keys[i] == today ? 1 : 0)
                            } else {
                                Color.clear.frame(width: cw, height: ch)
                            }
                        }
                    }
                    .zIndex(rowHasToday(r, lead: lead, keys: keys, today: today) ? 1 : 0)
                }
            }
            .frame(width: w - gx * 2, height: gridBottom - gridTop)
            .position(x: w / 2, y: (gridTop + gridBottom) / 2)
            legend
                .frame(width: w, height: 12)
                .position(x: w / 2, y: gridBottom + 14.67)
        }
        .frame(width: w, height: UzayM.h, alignment: .topLeading)
    }

    private func rowHasToday(_ r: Int, lead: Int, keys: [String], today: String) -> Bool {
        for c in 0..<7 {
            let i = r * 7 + c - lead
            if i >= 0 && i < keys.count && keys[i] == today {
                return true
            }
        }
        return false
    }

    private func monthRow(canBack: Bool, canForward: Bool) -> some View {
        HStack(spacing: 0) {
            arrow(left: true, enabled: canBack) {
                month = month.adding(-1)
            }
            Spacer(minLength: 4)
            Text(verbatim: month.title)
                .font(.pixel(14))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2.5)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            arrow(left: false, enabled: canForward) {
                month = month.adding(1)
            }
        }
        .frame(width: UzayM.w, height: 30)
    }

    private func arrow(left: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            UzayTriangle(left: left)
                .fill(enabled ? UzayPal.text : UzayPal.faint)
                .frame(width: 12, height: 14.67)
                .frame(width: 40, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(left ? "Önceki ay" : "Sonraki ay")
    }

    @ViewBuilder
    private func dayCell(_ key: String, today: String, first: String, totals: [String: Int], hi: Int) -> some View {
        let d = DayKey.parts(key).d
        if key > today {
            UzayDayCell(day: d, total: 0, izin: false, future: true, isToday: false, isHi: false)
                .accessibilityHidden(true)
        } else {
            let total = totals[key] ?? 0
            let izin = engine.isIzin(key)
            Button {
                Feedback.shared.tap()
                onOpenDay(key)
            } label: {
                UzayDayCell(day: d, total: total, izin: izin, future: false, isToday: key == today,
                            isHi: total >= 60 && total == hi)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(cellLabel(key, total: total, izin: izin))
        }
    }

    private func cellLabel(_ key: String, total: Int, izin: Bool) -> String {
        let p = DayKey.parts(key)
        let name = "\(p.d) \(DayFormat.months[p.m - 1])"
        if izin {
            return "\(name), izin günü"
        }
        if total < 60 {
            return "\(name), kayıt yok"
        }
        return "\(name), \(TimeText.hmShort(total))"
    }

    private var legend: some View {
        HStack(spacing: 0) {
            Text("AZ")
            HStack(spacing: 2.67) {
                ForEach(1..<6, id: \.self) { l in
                    Rectangle()
                        .fill(Self.fills[l])
                        .frame(width: 10, height: 10)
                }
            }
            .padding(.leading, 4.67)
            Text("ÇOK")
                .padding(.leading, 4.67)
            Spacer(minLength: 4)
            UzayDashedBox()
                .frame(width: 10, height: 10)
            Text("İZİN")
                .padding(.leading, 4.67)
        }
        .font(UzayPal.vt(10.67))
        .foregroundColor(UzayPal.dim)
        .padding(.horizontal, UzayM.text)
        .accessibilityHidden(true)
    }
}

/// Takvimdeki gün kutusu
struct UzayDayCell: View {
    let day: Int
    let total: Int
    let izin: Bool
    let future: Bool
    let isToday: Bool
    let isHi: Bool

    var body: some View {
        let level = izin ? 0 : UzayCalendarView.level(total)
        let dark = level >= 3
        let numberColor = dark ? UzayPal.dark : (future ? UzayPal.faint : UzayPal.text)
        ZStack(alignment: .topLeading) {
            if izin {
                UzayDashedBox()
            } else if level > 0 {
                Rectangle()
                    .fill(UzayCalendarView.fills[level])
            } else {
                Rectangle()
                    .strokeBorder(UzayPal.line, lineWidth: 0.67)
            }
            Text(verbatim: "\(day)")
                .font(UzayPal.vt(10.67))
                .foregroundColor(numberColor)
                .padding(.leading, 3)
                .padding(.top, 0.67)
            if izin {
                Text("İZİN")
                    .font(UzayPal.vt(10))
                    .foregroundColor(UzayPal.dim)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 3)
            } else if level > 0 {
                Text(verbatim: TimeText.hmShort(total))
                    .font(UzayPal.vt(14.67))
                    .foregroundColor(dark ? UzayPal.dark : UzayPal.bright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 1.67)
            }
            if isHi {
                UzayStar()
                    .fill(dark ? UzayPal.dark : UzayPal.bright)
                    .frame(width: 8.67, height: 8.67)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 2.33)
                    .padding(.trailing, 2.33)
            }
        }
        .overlay {
            if isToday {
                ZStack {
                    Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1).padding(-2)
                    Rectangle().strokeBorder(UzayPal.bright, lineWidth: 0.67).padding(0.33)
                }
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: Gün sayfası

/// UZAY: bir günün sayfası. Büyük yeşil rakamlar, ayın sırası, izin, oturumlar, not ve süre ekleme.
struct UzayDayView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let route: DayRoute
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    private var backLabel: String {
        switch route.from {
        case .saat: return "KOKPİT"
        case .rekor: return "ONUR PANOSU"
        default: return "SEYİR DEFTERİ"
        }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 30)) { context in
            ZStack(alignment: .topLeading) {
                UzayScrollArea(top: 18) {
                    content(now: context.date)
                }
                UzayBackLink(label: backLabel, action: onBack)
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        }
    }

    private func content(now: Date) -> some View {
        let key = route.key
        let today = DayKey.key(now)
        let totals = engine.dayTotals(at: now)
        let total = totals[key] ?? 0
        let sessions = engine.sessions(on: key)
        let live = engine.livePart(on: key, at: now)
        let count = sessions.count + (live == nil ? 0 : 1)
        let izin = engine.isIzin(key)
        let rank = DayStats.monthRank(key, totals: totals)
        let running = engine.phase == .running
        let rankText = count == 0 && izin ? "İYİ DİNLENMELER" : DayStats.rankText(rank)
        return VStack(spacing: 0) {
            Text(verbatim: UzayFmt.dayTitle(key))
                .font(.pixel(11))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2.5)
                .padding(.horizontal, UzayM.text)
                .frame(height: 16)
                .padding(.top, 4.67)
                .accessibilityAddTraits(.isHeader)
            UzaySegmentTime(text: TimeText.hm(total),
                            color: count == 0 ? Color(rgb: 0x3e914e) : Color(rgb: 0x8cff8c))
                .frame(width: UzayM.w * 0.44, height: 44)
                .padding(.top, 13.33)
            Text(verbatim: rankText)
                .font(UzayPal.vt(14))
                .foregroundColor(UzayPal.text)
                .padding(.top, 9.33)
            if ReleaseCut.allows(key) {
                UzayCheck(label: "İZİN GÜNÜ", on: izin) {
                    engine.setIzin(key, !izin)
                    Feedback.shared.tap()
                }
                .padding(.top, 8)
            }
            UzaySection(title: "OTURUMLAR", right: count > 0 ? "\(count) KAYIT" : nil)
                .padding(.top, 8)
            if count == 0 {
                Text("KAYIT YOK")
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.dim)
                    .frame(height: 24)
            }
            ForEach(sessions) { s in
                UzaySessionRow(session: s, onEdit: { onDialog(.edit(s)) }, onDelete: { onDialog(.delete(s)) })
            }
            if let part = live {
                UzayLiveRow(label: liveLabel(part, key: key, today: today, running: running), running: running,
                            seconds: Int(part.ms / 1000))
            }
            if count > 0 {
                UzayLeader(label: "TOPLAM", value: UzayFmt.dur(total), size: 14.67)
                    .frame(height: 22)
                    .padding(.top, 2)
                let rest = engine.breaks(key, at: now)
                if rest.count > 0 {
                    UzayLeader(label: "MOLA (\(rest.count) KEZ)", value: UzayFmt.dur(rest.seconds), size: 14.67)
                        .frame(height: 22)
                }
            }
            if ReleaseCut.allows(key) {
                UzaySection(title: "NOT")
                    .padding(.top, 10)
                UzayNoteField(dayKey: key)
                    .padding(.horizontal, UzayM.box)
                    .padding(.top, 6)
            } else {
                // Çıkıştan (12 Aralık 2026) önceki günlere kayıt girilmez
                Text(verbatim: ReleaseCut.notice.uppercased(with: Locale(identifier: "tr_TR")))
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, UzayM.box)
                    .padding(.top, 10)
            }
            HStack(spacing: 6.67) {
                if ReleaseCut.allows(key) {
                    Button("+ SÜRE EKLE") {
                        onDialog(.add(key))
                    }
                    .buttonStyle(UzayButtonStyle(height: 29.33))
                }
                if count > 0 && total > 0 {
                    UzaySaveToPhotos(onDialog: onDialog) {
                        UzayShare.dayPNG(key: key, total: total, rankText: rankText)
                    }
                }
            }
            .padding(.horizontal, UzayM.box)
            .padding(.top, 12)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// Süren oturum: bugünse "15:02–", gece yarısını geçen önceki gün için saat aralığı
    private func liveLabel(_ part: DayPart, key: String, today: String, running: Bool) -> String {
        if key == today {
            return "\(DayFormat.clock(part.s))–"
        }
        return "\(DayFormat.clock(part.s))–\(DayFormat.clock(part.e))"
    }
}

/// Oturum satırı: saat aralığı, süre, düzelt ve sil düğmeleri
struct UzaySessionRow: View {
    let session: StudySession
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let label = DayFormat.sessionLabel(session).replacingOccurrences(of: "-", with: "–")
        let dur = UzayFmt.dur(session.dur)
        HStack(spacing: 0) {
            Text(verbatim: label)
                .font(UzayPal.vt(13.33))
                .foregroundColor(UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 105.33 - UzayM.text, alignment: .leading)
            Text(verbatim: dur)
                .font(UzayPal.vt(13.33))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            iconButton(spoken: "\(label), \(dur), düzelt", action: onEdit) {
                UzayPencil()
                    .stroke(UzayPal.text, lineWidth: 1.33)
                    .frame(width: 9, height: 9)
            }
            iconButton(spoken: "Kaydı sil", action: onDelete) {
                UzayCross()
                    .stroke(UzayPal.text, lineWidth: 1.67)
                    .frame(width: 8, height: 8)
            }
            .padding(.leading, 4.67)
        }
        .padding(.leading, UzayM.text)
        .padding(.trailing, 9.33)
        .frame(height: 22)
    }

    private func iconButton<I: View>(spoken: String, action: @escaping () -> Void,
                                     @ViewBuilder icon: () -> I) -> some View {
        Button(action: action) {
            icon()
                .frame(width: 17.33, height: 17.33)
                .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken)
    }
}

/// Kalem simgesi
struct UzayPencil: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let s = min(r.width, r.height)
        let x = r.minX
        let y = r.minY
        p.move(to: CGPoint(x: x, y: y + s))
        p.addLine(to: CGPoint(x: x, y: y + s * 0.72))
        p.addLine(to: CGPoint(x: x + s * 0.72, y: y))
        p.addLine(to: CGPoint(x: x + s, y: y + s * 0.28))
        p.addLine(to: CGPoint(x: x + s * 0.28, y: y + s))
        p.closeSubpath()
        p.move(to: CGPoint(x: x + s * 0.56, y: y + s * 0.16))
        p.addLine(to: CGPoint(x: x + s * 0.84, y: y + s * 0.44))
        return p
    }
}

/// Çarpı simgesi
struct UzayCross: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// Şu an süren oturum: parlak, ters renkli satır
struct UzayLiveRow: View {
    let label: String
    let running: Bool
    let seconds: Int

    var body: some View {
        HStack(spacing: 0) {
            Text(verbatim: label)
                .font(UzayPal.vt(13.33))
                .lineLimit(1)
                .frame(width: 105.33 - UzayM.text, alignment: .leading)
            Text(verbatim: UzayFmt.dur(seconds))
                .font(UzayPal.vt(13.33))
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(running ? "ÇALIŞIYOR" : "MOLADA")
                .font(.pixel(7.33))
        }
        .foregroundColor(UzayPal.dark)
        .padding(.leading, UzayM.text - UzayM.box)
        .padding(.trailing, 6)
        .frame(height: 20)
        .background(running ? UzayPal.fill3 : UzayPal.amber.opacity(0.85))
        .padding(.horizontal, UzayM.box)
        .padding(.vertical, 1)
        .accessibilityElement(children: .combine)
    }
}

/// Günün notu: çerçeveli yazı alanı. Klavyedeki "Bitti" notu kaydedip kapatır.
struct UzayNoteField: View {
    @EnvironmentObject var engine: StopwatchEngine
    let dayKey: String
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            field
            if focused {
                Button("BİTTİ") {
                    focused = false
                }
                .buttonStyle(UzayButtonStyle(height: 22))
                .frame(width: 80)
                .accessibilityLabel("Notu bitir, klavyeyi kapat")
            }
        }
    }

    /// Çok satırlı: satır başı yeni satıra geçer, BİTTİ klavyeyi kapatır (not yazdıkça kaydedilir)
    private var field: some View {
        TextField("", text: $text, axis: .vertical)
            .textFieldStyle(.plain)
            .font(UzayPal.vt(13.33))
            .foregroundColor(UzayPal.bright)
            .tint(UzayPal.bright)
            .lineLimit(1...8)
            .focused($focused)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            .overlay(Rectangle().strokeBorder(focused ? UzayPal.text : UzayPal.line, lineWidth: 0.67))
            .accessibilityLabel("Günün notu")
            .onAppear {
                text = engine.note(dayKey)
            }
            .onChange(of: text) { _, newValue in
                if newValue.count > 2000 {
                    text = String(newValue.prefix(2000))
                    return
                }
                if newValue != engine.note(dayKey) {
                    engine.setNote(dayKey, newValue)
                }
            }
    }
}

/// FOTOĞRAFLARA KAYDET: UZAY paylaşım görselini (UzayShare) Fotoğraflar'a ekler
struct UzaySaveToPhotos: View {
    let onDialog: (AppDialog) -> Void
    /// Kaydedilecek görsel (UzayShare)
    let make: @MainActor () -> Data?
    @State var busy = false

    var body: some View {
        Button(busy ? "KAYDEDİLİYOR" : "FOTOĞRAFLARA KAYDET", action: save)
            .buttonStyle(UzayButtonStyle(height: 29.33))
            .disabled(busy)
            .accessibilityLabel("Fotoğraflara kaydet")
    }

    private func save() {
        guard let png = make() else {
            onDialog(.notice("KAYDEDİLEMEDİ", "Görsel hazırlanamadı. Bir daha dene."))
            return
        }
        busy = true
        Task { @MainActor in
            let outcome = await PhotoSaver.save(png: png)
            busy = false
            switch outcome {
            case .saved:
                Feedback.shared.notify(.success)
                onDialog(.notice("KAYDEDİLDİ", "Görsel Fotoğraflar'a eklendi."))
            case .denied:
                onDialog(.notice("İZİN GEREKLİ",
                                 "Görseli kaydetmek için iPhone Ayarları > Chronie > Fotoğraflar'dan izin ver."))
            case .failed:
                onDialog(.notice("KAYDEDİLEMEDİ", "Görsel kaydedilemedi. Bir daha dene."))
            }
        }
    }
}
