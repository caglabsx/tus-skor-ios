import SwiftUI

/// TAKVİM: ay görünümü, günler çalışılan süreye göre renkli.
struct CalendarScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    @Binding var month: MonthRef
    let onOpenDay: (String) -> Void

    private static let gap: CGFloat = 3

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
        let gap = Self.gap
        let cellW = max(30, (size.width - gap * 6) / 7)
        // Ekrana sığacak hücre boyu (tasarımda 74); küçük ekranlarda sayfa kayar.
        let room = size.height - 280 - gap * CGFloat(rows - 1)
        let cellH = min(74, max(50, (room / CGFloat(rows)).rounded(.down)))
        let minIndex = min(MonthRef.of(first).index, current.index - 12)
        let monthTotal = keys.reduce(0) { $0 + (totals[$1] ?? 0) }
        let avg = engine.average(of: keys, totals: totals, firstDay: first, today: today)
        let todayCol = month == current ? DayKey.weekdayIndex(today) : -1

        return VStack(spacing: 14) {
            HStack {
                ArrowButton(forward: false, enabled: month.index > minIndex) {
                    month = month.adding(-1)
                }
                Spacer(minLength: 8)
                ShadowText(text: month.title, size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                Spacer(minLength: 8)
                ArrowButton(forward: true, enabled: month.index < current.index) {
                    month = month.adding(1)
                }
            }
            HStack(spacing: 10) {
                StatBox(label: "TOPLAM", value: TimeText.hmShort(monthTotal))
                StatBox(label: "ORTALAMA", value: avg.map { TimeText.hmShort(Int(($0 / 60).rounded()) * 60) } ?? "-:--")
            }
            VStack(spacing: 8) {
                HStack(spacing: gap) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(verbatim: DayFormat.weekdays[i])
                            .font(.pixel(8))
                            .foregroundColor(i == todayCol ? Pal.yellow : Pal.cyan)
                            .fixedSize()
                            .frame(width: cellW)
                    }
                }
                .accessibilityHidden(true)
                VStack(spacing: gap) {
                    ForEach(0..<rows, id: \.self) { r in
                        HStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { c in
                                let i = r * 7 + c - lead
                                if i >= 0 && i < keys.count {
                                    dayCell(keys[i], today: today, first: first, totals: totals, hi: hi, height: cellH)
                                        .frame(width: cellW, height: cellH)
                                        .zIndex(keys[i] == today ? 1 : 0)
                                } else {
                                    Color.clear.frame(width: cellW, height: cellH)
                                }
                            }
                        }
                        .zIndex(rowHasToday(r, lead: lead, keys: keys, today: today) ? 1 : 0)
                    }
                }
            }
            CalendarLegend()
        }
        .padding(.top, 2)
        .padding(.bottom, 8)
    }

    private func rowHasToday(_ r: Int, lead: Int, keys: [String], today: String) -> Bool {
        (0..<7).contains { c in
            let i = r * 7 + c - lead
            return i >= 0 && i < keys.count && keys[i] == today
        }
    }

    @ViewBuilder
    private func dayCell(_ key: String, today: String, first: String, totals: [String: Int], hi: Int,
                         height: CGFloat) -> some View {
        let d = DayKey.parts(key).d
        if key > today {
            // Gelecek gün: dokunulmaz
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .strokeBorder(Color(rgb: 0x24243c), style: StrokeStyle(lineWidth: 2, dash: [2, 2]))
                Text(verbatim: String(d))
                    .font(.pixel(8))
                    .foregroundColor(Color(rgb: 0x4e4e6e))
                    .padding(.leading, 4)
                    .padding(.top, 6)
            }
            .accessibilityHidden(true)
        } else {
            let total = totals[key] ?? 0
            let izin = engine.isIzin(key)
            let empty = key < first && total < 60
            Button {
                onOpenDay(key)
            } label: {
                CalendarCell(day: d, total: total, izin: izin, empty: empty, isToday: key == today,
                             isHi: total >= 60 && total == hi, height: height)
                    .overlay(alignment: .topTrailing) {
                        if let st = engine.sticker(key) {
                            StickerView(id: st, unit: 0.75)
                                .padding(2)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(cellLabel(key, total: total, izin: izin, empty: empty))
        }
    }

    private func cellLabel(_ key: String, total: Int, izin: Bool, empty: Bool) -> String {
        let p = DayKey.parts(key)
        let name = "\(p.d) \(DayFormat.months[p.m - 1])"
        if izin { return "\(name), izin günü" }
        if empty { return "\(name), kayıt yok" }
        return "\(name), \(TimeText.hmShort(total))"
    }
}

struct CalendarCell: View {
    let day: Int
    let total: Int
    let izin: Bool
    /// İlk kayıttan önceki boş gün: noktalı çerçeve
    let empty: Bool
    let isToday: Bool
    let isHi: Bool
    let height: CGFloat

    var body: some View {
        let cat = DayCategory.of(total)
        let fg: Color = izin ? Pal.lav : (empty ? Pal.grey : cat.fg)
        let mid = (height / 2 - 3).rounded() + 1
        ZStack(alignment: .topLeading) {
            if izin {
                Rectangle()
                    .fill(Pal.lavBG)
                    .overlay(Rectangle().strokeBorder(Pal.lavLine, lineWidth: 2))
            } else if empty {
                Rectangle()
                    .strokeBorder(Color(rgb: 0x3c3c60), style: StrokeStyle(lineWidth: 2, dash: [2, 2]))
            } else {
                CategoryFill(cat: cat, bevelWidth: 3)
            }
            Text(verbatim: String(day))
                .font(.pixel(8))
                .foregroundColor(fg)
                .padding(.leading, 4)
                .padding(.top, 6)
            if izin {
                PixelArt(sprite: .cat, unit: 2)
                    .frame(maxWidth: .infinity)
                    .padding(.top, mid - 6)
            } else if !empty {
                Text(verbatim: TimeText.hmShort(total))
                    .font(.pixel(9))
                    .foregroundColor(fg)
                    .fixedSize()
                    .frame(maxWidth: .infinity)
                    .padding(.top, mid)
            }
            if isHi {
                Text(verbatim: "HI")
                    .font(.pixel(8))
                    .foregroundColor(.white)
                    .padding(2)
                    .background(Color(rgb: 0xd10000))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 3)
                    .padding(.trailing, 3)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .contentShape(Rectangle())
        .overlay {
            if isToday {
                Rectangle().strokeBorder(Pal.yellow, lineWidth: 3).padding(-3)
            }
        }
    }
}

struct StatBox: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 8) {
            Text(label)
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            Text(value)
                .font(.pixel(14))
                .foregroundColor(.white)
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 4))
        .accessibilityElement(children: .combine)
    }
}

struct CalendarLegend: View {
    private static let items: [(Int, String)] = [
        (0, "0 SAAT"), (3600, "<3 SAAT"), (4 * 3600, "3-5 SAAT"),
        (6 * 3600, "5-7 SAAT"), (8 * 3600, "7-10 SAAT"), (11 * 3600, "10+ SAAT"),
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                item(0)
                item(2)
                item(4)
                HStack(spacing: 8) {
                    PixelArt(sprite: .cat, unit: 1.5)
                    Text("İZİN GÜNÜ")
                        .font(.pixel(8))
                        .foregroundColor(Pal.lav)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 12) {
                item(1)
                item(3)
                item(5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .accessibilityHidden(true)
    }

    private func item(_ i: Int) -> some View {
        let it = Self.items[i]
        return HStack(spacing: 10) {
            CategoryFill(cat: DayCategory.of(it.0), bevelWidth: 2)
                .frame(width: 14, height: 14)
            Text(verbatim: it.1)
                .font(.pixel(8))
                .foregroundColor(.white)
        }
    }
}
