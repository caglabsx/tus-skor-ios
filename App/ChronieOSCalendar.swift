import SwiftUI

// MARK: TAKVİM

/// CHRONIE OS takvimi: ay seçimi, toplam ve ortalama, renkli günler ve açıklama
struct OSCalendarView: View {
    @EnvironmentObject var engine: StopwatchEngine
    @Binding var month: MonthRef
    let onOpenDay: (String) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 30)) { context in
            GeometryReader { geo in
                ScrollView {
                    page(now: context.date, size: geo.size)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func page(now: Date, size: CGSize) -> some View {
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
        let cellW = max(36, floor((size.width - 12) / 7))
        // Ekrana sığacak satır boyu; küçük ekranlarda sayfa kayar
        let room = size.height - (8 + 36 + 12 + 66 + 10 + 30 + 12 + 84 + 8)
        let cellH = min(68, max(46, floor(room / CGFloat(rows))))

        return VStack(spacing: 0) {
            HStack {
                OSArrowButton(forward: false, enabled: month.index > minIndex) {
                    month = month.adding(-1)
                }
                Spacer(minLength: 8)
                Text(verbatim: OSFmt.cap(month.title))
                    .font(OSPal.text(30))
                    .foregroundColor(OSPal.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                OSArrowButton(forward: true, enabled: month.index < current.index) {
                    month = month.adding(1)
                }
            }
            .padding(.top, 8)
            VStack(spacing: 6) {
                OSLeaderRow(label: "Toplam", value: OSDuration.text(monthTotal))
                OSLeaderRow(label: "Ortalama", value: avg.map { OSDuration.text(Int(($0 / 60).rounded()) * 60) } ?? "-")
            }
            .padding(.horizontal, 8)
            .padding(.top, 12)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(verbatim: OSFmt.weekdays[i])
                            .font(OSPal.text(20))
                            .foregroundColor(i == todayCol ? OSPal.navy : OSPal.ink)
                            .frame(width: cellW)
                    }
                }
                .frame(height: 26)
                .frame(maxWidth: .infinity)
                .background(OSPal.face)
                .osRaised()
                .accessibilityHidden(true)
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let i = r * 7 + c - lead
                            if i >= 0 && i < keys.count {
                                dayCell(keys[i], today: today, first: first, totals: totals, hi: hi)
                                    .frame(width: cellW, height: cellH)
                            } else {
                                Color.clear.frame(width: cellW, height: cellH)
                            }
                        }
                    }
                }
            }
            .padding(2)
            .frame(maxWidth: .infinity)
            .osField()
            .padding(.top, 10)
            legend
                .padding(.top, 12)
                .padding(.horizontal, 8)
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func dayCell(_ key: String, today: String, first: String, totals: [String: Int], hi: Int) -> some View {
        let d = DayKey.parts(key).d
        if key > today {
            // Gelecek gün: dokunulmaz
            Text(verbatim: "\(d)")
                .font(OSPal.text(20))
                .foregroundColor(Color(rgb: 0xbdb5a2))
                .padding(.leading, 5)
                .padding(.top, 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .overlay(OSGridLines())
                .accessibilityHidden(true)
        } else {
            let total = totals[key] ?? 0
            let izin = engine.isIzin(key)
            let empty = key < first && total < 60
            Button {
                onOpenDay(key)
            } label: {
                OSCalendarCell(day: d, total: total, izin: izin, empty: empty, isToday: key == today,
                               isHi: total >= 60 && total == hi)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(cellLabel(key, total: total, izin: izin, empty: empty))
        }
    }

    private func cellLabel(_ key: String, total: Int, izin: Bool, empty: Bool) -> String {
        let p = DayKey.parts(key)
        let name = "\(p.d) \(OSFmt.cap(DayFormat.months[p.m - 1]))"
        if izin { return "\(name), izin günü" }
        if empty { return "\(name), kayıt yok" }
        return "\(name), \(OSDuration.spoken(total))"
    }

    private var legend: some View {
        let items: [(Double, String)] = [(0, "0"), (3600, "3 sa altı"), (4 * 3600, "3-5 sa"),
                                         (6 * 3600, "5-7 sa"), (8 * 3600, "7-10 sa"), (11 * 3600, "10+ sa")]
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { col in
                        let it = items[row * 3 + col]
                        legendItem(color: OSPal.ramp(it.0), text: it.1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            HStack(spacing: 0) {
                legendItem(color: OSPal.izin, text: "İzin günü")
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    PixelArt(sprite: .osTrophy, unit: 1)
                    Text("En iyi gün")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .accessibilityHidden(true)
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(color)
                .frame(width: 16, height: 16)
                .overlay(Rectangle().strokeBorder(OSPal.inkDim, lineWidth: 1))
            Text(verbatim: text)
                .font(OSPal.text(20))
                .foregroundColor(OSPal.ink)
        }
    }
}

/// Takvim ızgarasının ince çizgileri (üst ve sol)
struct OSGridLines: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                Rectangle().fill(OSPal.face).frame(height: 1)
                Spacer(minLength: 0)
            }
            HStack(spacing: 0) {
                Rectangle().fill(OSPal.face).frame(width: 1)
                Spacer(minLength: 0)
            }
        }
        .allowsHitTesting(false)
    }
}

struct OSCalendarCell: View {
    let day: Int
    let total: Int
    let izin: Bool
    let empty: Bool
    let isToday: Bool
    let isHi: Bool

    var body: some View {
        let seconds = Double(total)
        let bg: Color = izin ? OSPal.izin : (empty ? OSPal.paper : OSPal.ramp(seconds))
        let fg: Color = izin ? OSPal.ink : (empty ? OSPal.inkDim : OSPal.rampInk(seconds))
        ZStack(alignment: .topLeading) {
            bg
            Text(verbatim: "\(day)")
                .font(OSPal.text(20))
                .foregroundColor(fg)
                .padding(.leading, 5)
                .padding(.top, 2)
            if izin {
                PixelArt(sprite: .osCup, unit: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 14)
            } else if !empty {
                Text(verbatim: TimeText.hmShort(total))
                    .font(OSPal.text(22))
                    .foregroundColor(fg)
                    .fixedSize()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 5)
            }
            if isHi {
                PixelArt(sprite: .osTrophy, unit: 1)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 3)
                    .padding(.trailing, 2)
            }
        }
        .overlay(OSGridLines())
        .overlay {
            if isToday {
                Rectangle()
                    .strokeBorder(OSPal.ink, lineWidth: 2)
                    .padding(1)
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: GÜN

/// Gün sayfası: izin günü, günün skoru, oturumlar, notlar, süre ekleme ve fotoğraf
struct OSDayView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let route: DayRoute
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 30)) { context in
            ScrollView {
                page(now: context.date)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func page(now: Date) -> some View {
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

        return VStack(alignment: .leading, spacing: 0) {
            if ReleaseCut.allows(key) {
                OSCheckbox(label: "İzin günü", on: izin) {
                    engine.setIzin(key, !izin)
                }
                .padding(.leading, 4)
                .padding(.top, 6)
            }
            OSSectionLabel(title: "Günün skoru")
                .padding(.top, 8)
            score(total: total, count: count, izin: izin, rank: rank)
                .padding(.top, 4)
            OSSectionLabel(title: "Oturumlar", detail: "\(count) kayıt")
                .padding(.top, 16)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    OSHeaderCell(title: "Saat")
                    OSHeaderCell(title: "Süre", alignment: .trailing)
                        .frame(width: 106)
                    OSHeaderCell(title: "")
                        .frame(width: 44)
                }
                .frame(height: 24)
                .accessibilityHidden(true)
                if count == 0 {
                    Text("Kayıt yok")
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.inkDim)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                } else {
                    ForEach(sessions) { s in
                        sessionRow(s)
                    }
                    if let part = live {
                        liveRow(part, key: key, today: today, running: running)
                    }
                    OSLeaderRow(label: "Toplam", value: OSDuration.text(total), size: 24)
                        .padding(.leading, 10)
                        .padding(.trailing, 54)
                        .frame(height: 36)
                    let rest = engine.breaks(key, at: now)
                    if rest.count > 0 {
                        OSLeaderRow(label: "Mola (\(rest.count) kez)", value: OSDuration.text(rest.seconds), size: 24)
                            .padding(.leading, 10)
                            .padding(.trailing, 54)
                            .frame(height: 36)
                    }
                }
            }
            .padding(2)
            .osField()
            .padding(.top, 4)
            if ReleaseCut.allows(key) {
                OSSectionLabel(title: "Notlar")
                    .padding(.top, 16)
                OSNoteField(dayKey: key)
                    .padding(.top, 4)
            } else {
                // Çıkıştan (12 Aralık 2026) önceki günlere kayıt girilmez
                Text(verbatim: ReleaseCut.notice)
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .padding(.top, 16)
            }
            VStack(spacing: 10) {
                if ReleaseCut.allows(key) {
                    OSWideButton(icon: .osPlus, title: "Süre ekle…") {
                        onDialog(.add(key))
                    }
                }
                if count > 0 && total > 0 {
                    OSSaveToPhotosButton(onDialog: onDialog) {
                        OSShare.dayPNG(key: key, total: total, rank: rank, sessions: sessions, live: live)
                    }
                }
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private func score(total: Int, count: Int, izin: Bool, rank: Int) -> some View {
        if count == 0 && izin {
            VStack(spacing: 10) {
                PixelArt(sprite: .osCup, unit: 5)
                Text("İzin günü · iyi dinlenmeler")
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(OSPal.izin)
            .osSunken()
        } else {
            let text = TimeText.hm(total)
            VStack(spacing: 8) {
                PixelArt(sprite: OSDigits.sprite(text, rgb: count == 0 ? 0x8c8473 : 0x1e1b16), unit: 8)
                HStack(spacing: 6) {
                    PixelArt(sprite: .osTrophy, unit: 1)
                    Text(verbatim: rankText(rank))
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.ink)
                }
                .opacity(count == 0 ? 0 : 1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .osField()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Günün skoru \(OSDuration.spoken(total)). \(count == 0 ? "" : rankText(rank))")
        }
    }

    private func rankText(_ r: Int) -> String {
        if r == 0 { return "Henüz skor yok" }
        if r == 1 { return "Ayın en iyi günü" }
        return "Ayın \(r). en iyi günü"
    }

    private func sessionRow(_ s: StudySession) -> some View {
        let manual = s.k == "man"
        let label = manual ? "Elle eklenen" : DayFormat.sessionLabel(s)
        let dur = OSDuration.text(s.dur)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button {
                    onDialog(.edit(s))
                } label: {
                    HStack(spacing: 10) {
                        PixelArt(sprite: manual ? .osPlus : .osPlay, unit: 2, tint: OSPal.inkDim)
                            .frame(width: 12)
                        Text(verbatim: label)
                            .font(OSPal.text(24))
                            .foregroundColor(OSPal.ink)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(verbatim: dur)
                            .font(OSPal.text(24))
                            .foregroundColor(OSPal.ink)
                            .fixedSize()
                    }
                    .padding(.leading, 10)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(label), \(dur), düzelt")
                Button {
                    onDialog(.delete(s))
                } label: {
                    PixelArt(sprite: .osX, unit: 2, tint: OSPal.inkDim)
                        .frame(width: 44, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Kaydı sil")
            }
            .frame(height: 40)
            Rectangle().fill(OSPal.rowLine).frame(height: 1)
        }
    }

    private func liveRow(_ part: DayPart, key: String, today: String, running: Bool) -> some View {
        let label: String
        if key == today {
            label = "\(DayFormat.clock(part.s))-\(running ? "şimdi" : "mola")"
        } else {
            label = "\(DayFormat.clock(part.s))-\(DayFormat.clock(part.e))"
        }
        let color = running ? OSPal.green : OSPal.label
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                PixelArt(sprite: running ? .osPlay : .osPause, unit: 2, tint: color)
                    .frame(width: 12)
                Text(verbatim: label)
                    .font(OSPal.text(24))
                    .foregroundColor(color)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: OSDuration.text(Int(part.ms / 1000)))
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
                    .fixedSize()
            }
            .padding(.leading, 10)
            .padding(.trailing, 54)
            .frame(height: 40)
            Rectangle().fill(OSPal.rowLine).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Gün notu: kâğıt renkli kutu, lacivert yazı. Klavyedeki "Bitti" notu kaydedip kapatır.
struct OSNoteField: View {
    @EnvironmentObject var engine: StopwatchEngine
    let dayKey: String
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            field
            if focused {
                OSWideButton(icon: nil, title: "Bitti", height: 32) {
                    focused = false
                }
                .frame(width: 110)
                .accessibilityLabel("Notu bitir, klavyeyi kapat")
            }
        }
    }

    /// Çok satırlı: satır başı yeni satıra geçer, Bitti klavyeyi kapatır (not yazdıkça kaydedilir)
    private var field: some View {
        TextField("Not ekle…", text: $text, axis: .vertical)
            .textFieldStyle(.plain)
            .font(OSPal.text(24))
            .foregroundColor(OSPal.navy)
            .tint(OSPal.navy)
            .lineLimit(2...12)
            .focused($focused)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .topLeading)
            .osField()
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
