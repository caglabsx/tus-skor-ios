import SwiftUI

// MARK: REKOR

/// En iyi 10 gün, en iyi hafta, toplam skor; Rozetler ve Bitirdiklerim
struct OSRecordsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onOpenDay: (String) -> Void
    let onPage: (RekorPage) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let snap = engine.snapshot(at: context.date)
            ScrollView {
                page(RecordsModel(snap), book: BadgeBook(snap), today: snap.today, doneCount: snap.data.done?.count ?? 0,
                     balance: engine.shopBalance(at: context.date))
            }
            .scrollIndicators(.hidden)
        }
    }

    private func page(_ r: RecordsModel, book: BadgeBook, today: String, doneCount: Int, balance: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            OSSectionLabel(title: "En iyi 10 gün")
                .padding(.top, 6)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    OSHeaderCell(title: "Sıra")
                        .frame(width: 64)
                    OSHeaderCell(title: "Süre")
                    OSHeaderCell(title: "Tarih", alignment: .trailing)
                        .frame(width: 116)
                }
                .frame(height: 24)
                .accessibilityHidden(true)
                ForEach(0..<10, id: \.self) { i in
                    if i < r.top.count {
                        let e = r.top[i]
                        Button {
                            onOpenDay(e.key)
                        } label: {
                            row(i, OSDuration.text(e.total), OSFmt.short(e.key, today: today), filled: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(i + 1). \(OSDuration.spoken(e.total)), \(OSFmt.short(e.key, today: today))")
                    } else {
                        row(i, "-", "-", filled: false)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(2)
            .osField()
            .padding(.top, 4)
            HStack(spacing: 10) {
                OSGroupBox(title: "En iyi hafta") {
                    stat(r.bestWeek.map { OSDuration.text($0.total) } ?? "-",
                         r.bestWeek.map { OSFmt.weekRange($0.ws) } ?? "Henüz yok")
                }
                OSGroupBox(title: "Toplam skor") {
                    stat(OSDuration.text(r.totalScore), "Tüm zamanlar")
                }
            }
            .padding(.top, 14)
            VStack(spacing: 10) {
                Button {
                    onPage(.shop)
                } label: {
                    door {
                        OSCoinView(glyph: "P", palette: .y, unit: 1)
                        Text("Dükkân")
                        Spacer(minLength: 4)
                        Text(verbatim: "\(balance) puan")
                            .foregroundColor(OSPal.navy)
                    }
                }
                .buttonStyle(OSDoorStyle())
                .accessibilityLabel("Dükkân, \(balance) puan")
                Button {
                    onPage(.badges)
                } label: {
                    door {
                        OSCoinView(glyph: "trophy", palette: .y, unit: 1)
                        Text("Rozetler")
                        Spacer(minLength: 4)
                        HStack(spacing: 4) {
                            ForEach(0..<book.recent.count, id: \.self) { i in
                                OSCoinView(glyph: book.recent[i].shownGlyph, palette: book.recent[i].palette, unit: 1)
                            }
                        }
                        Text(verbatim: "\(book.earnedCount)/\(book.totalCount)")
                            .foregroundColor(OSPal.navy)
                    }
                }
                .buttonStyle(OSDoorStyle())
                .accessibilityLabel("Rozetler, \(book.earnedCount) / \(book.totalCount)")
                Button {
                    onPage(.done)
                } label: {
                    door {
                        PixelArt(sprite: .osFlag, unit: 2, tint: OSPal.green)
                        Text("Bitirdiklerim")
                        Spacer(minLength: 4)
                        Text(verbatim: "\(doneCount)")
                            .foregroundColor(OSPal.navy)
                    }
                }
                .buttonStyle(OSDoorStyle())
                .accessibilityLabel("Bitirdiklerim, \(doneCount)")
            }
            .padding(.top, 14)
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 12)
    }

    private func row(_ i: Int, _ duration: String, _ date: String, filled: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Group {
                    if i == 0 && filled {
                        PixelArt(sprite: .osTrophy, unit: 1)
                    } else {
                        Text(verbatim: "\(i + 1).")
                            .foregroundColor(filled ? OSPal.medal(i) : OSPal.inkDim)
                    }
                }
                .padding(.leading, 8)
                .frame(width: 64, alignment: .leading)
                Text(verbatim: duration)
                    .foregroundColor(filled ? OSPal.ink : OSPal.inkDim)
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: date)
                    .foregroundColor(filled ? OSPal.label : OSPal.inkDim)
                    .padding(.trailing, 10)
                    .frame(width: 116, alignment: .trailing)
            }
            .font(OSPal.text(24))
            .frame(height: 29)
            .contentShape(Rectangle())
            Rectangle().fill(OSPal.rowLine).frame(height: 1)
        }
    }

    private func stat(_ value: String, _ sub: String) -> some View {
        VStack(spacing: 4) {
            Text(verbatim: value)
                .font(OSPal.text(28))
                .foregroundColor(OSPal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: sub)
                .font(OSPal.text(20))
                .foregroundColor(OSPal.label)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func door<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 10) {
            content()
            PixelArt(sprite: .osPlay, unit: 2)
        }
        .font(OSPal.text(26))
        .foregroundColor(OSPal.ink)
        .padding(.horizontal, 12)
        .frame(height: 48)
    }
}

// MARK: ROZETLER

struct OSBadgesView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBadge: (BadgeStatus) -> Void

    var body: some View {
        let book = BadgeBook(engine.snapshot(at: Date()))
        ScrollView {
            VStack(spacing: 14) {
                (Text(verbatim: "\(book.earnedCount)").foregroundColor(OSPal.navy)
                    + Text(verbatim: " / \(book.totalCount) kazanıldı").foregroundColor(OSPal.ink))
                    .font(OSPal.text(26))
                    .padding(.top, 10)
                Text(verbatim: "Rozet puanın: \(engine.badgePoints) · bronz 10, gümüş 25, altın 50, elmas 100")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
                    .multilineTextAlignment(.center)
                ForEach(0..<book.sections.count, id: \.self) { si in
                    let sec = book.sections[si]
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            Text(verbatim: OSFmt.sentence(sec.group.name))
                                .font(OSPal.text(22))
                                .foregroundColor(OSPal.label)
                            OSEtchedLine(vertical: false)
                                .frame(height: 2)
                            Text(verbatim: "\(sec.items.filter { $0.earned != nil }.count)/\(sec.items.count)")
                                .font(OSPal.text(20))
                                .foregroundColor(OSPal.inkDim)
                        }
                        .padding(.horizontal, 4)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4),
                                  spacing: 12) {
                            ForEach(0..<sec.items.count, id: \.self) { i in
                                badgeCell(sec.items[i])
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func badgeCell(_ b: BadgeStatus) -> some View {
        let on = b.earned != nil
        return Button {
            onBadge(b)
        } label: {
            VStack(spacing: 6) {
                OSCoinView(glyph: b.shownGlyph, palette: b.palette, on: on, unit: 2)
                Text(verbatim: OSFmt.sentence(b.shownName))
                    .font(OSPal.text(19))
                    .foregroundColor(on ? OSPal.ink : OSPal.inkDim)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(OSFmt.sentence(b.shownName)), \(on ? "kazanıldı" : "kilitli")")
    }
}

// MARK: BİTİRDİKLERİM

struct OSDoneView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let items = engine.doneItems
        let today = DayKey.key(Date())
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    PixelArt(sprite: .osFlag, unit: 2, tint: OSPal.green)
                    Text(verbatim: items.isEmpty ? "Henüz bitirdiğin büyük iş yok" : "\(items.count) büyük iş bitirdin")
                        .font(OSPal.text(24))
                        .foregroundColor(OSPal.green)
                }
                .padding(.leading, 6)
                .padding(.top, 10)
                OSCoursesBox(onDialog: onDialog)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        OSHeaderCell(title: "")
                            .frame(width: 44)
                        OSHeaderCell(title: "İş")
                        OSHeaderCell(title: "Tarih", alignment: .trailing)
                            .frame(width: 110)
                    }
                    .frame(height: 24)
                    .accessibilityHidden(true)
                    if items.isEmpty {
                        Text("İlk büyük işini aşağıdan ekle")
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.inkDim)
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                    }
                    ForEach(0..<items.count, id: \.self) { i in
                        let it = items[i]
                        Button {
                            onDialog(.deleteDone(it))
                        } label: {
                            VStack(spacing: 0) {
                                HStack(spacing: 0) {
                                    Text(verbatim: "\(i + 1).")
                                        .foregroundColor(OSPal.navy)
                                        .padding(.leading, 8)
                                        .frame(width: 44, alignment: .leading)
                                    Text(verbatim: OSFmt.sentence(it.t))
                                        .foregroundColor(OSPal.ink)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                        .padding(.leading, 8)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(verbatim: OSFmt.short(DayKey.key(ms: it.at), today: today))
                                        .font(OSPal.text(22))
                                        .foregroundColor(OSPal.label)
                                        .padding(.trailing, 10)
                                        .frame(width: 110, alignment: .trailing)
                                }
                                .font(OSPal.text(24))
                                .frame(height: 34)
                                Rectangle().fill(OSPal.rowLine).frame(height: 1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(i + 1). \(OSFmt.sentence(it.t)). Silmek için dokun")
                    }
                    Color.clear.frame(height: 8)
                }
                .padding(2)
                .osField()
                .padding(.top, 12)
                OSWideButton(icon: .osPlus, title: "İş ekle…") {
                    onDialog(.addDone)
                }
                .padding(.top, 14)
                if !items.isEmpty {
                    Text("Silmek için işe dokun")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }
}
