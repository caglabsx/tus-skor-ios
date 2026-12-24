import SwiftUI

/// REKOR sekmesinin alt sayfaları
enum RekorPage {
    case badges, done
    /// ÖDÜL DÜKKANI ve TEMALAR
    case shop, shopThemes
    /// Dükkânın diğer bölümleri (RootView.shopCategory)
    case shopItems
    /// UZAY: yolculuk haritası
    case harita
}

/// REKOR: en iyi 10 gün, en iyi hafta, toplam skor; rozetler ve bitirdiklerim
struct RecordsScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onOpenDay: (String) -> Void
    let onPage: (RekorPage) -> Void

    private static let ords = ["1ST", "2ND", "3RD", "4TH", "5TH", "6TH", "7TH", "8TH", "9TH", "10TH"]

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

    private func rowColor(_ i: Int) -> Color {
        switch i {
        case 0: return Pal.yellow
        case 1: return .white
        case 2: return Color(rgb: 0xff8c5a)
        default: return Pal.cyan
        }
    }

    private func page(_ r: RecordsModel, book: BadgeBook, today: String, doneCount: Int, balance: Int) -> some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                ShadowText(text: "HIGH SCORES", size: 22, color: Pal.yellow, shadow: Pal.red, offset: 3)
                Text("EN İYİ 10 GÜN")
                    .font(.pixel(8))
                    .foregroundColor(Pal.cyan)
            }
            VStack(spacing: 6) {
                tableRow("SIRA", "SÜRE", "TARİH")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                    .accessibilityHidden(true)
                ForEach(0..<10, id: \.self) { i in
                    if i < r.top.count {
                        let e = r.top[i]
                        Button {
                            onOpenDay(e.key)
                        } label: {
                            tableRow(Self.ords[i], TimeText.hmShort(e.total), DayFormat.short(e.key, today: today))
                                .font(.pixel(11))
                                .foregroundColor(rowColor(i))
                                .frame(height: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(i + 1). \(TimeText.hmShort(e.total)), \(DayFormat.short(e.key, today: today))")
                    } else {
                        tableRow(Self.ords[i], "--:--", "------")
                            .font(.pixel(11))
                            .foregroundColor(Pal.boxLine)
                            .frame(height: 30)
                            .accessibilityHidden(true)
                    }
                }
            }
            HStack(spacing: 10) {
                VStack(spacing: 8) {
                    Text("EN İYİ HAFTA")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                    Text(verbatim: r.bestWeek.map { TimeText.hmShort($0.total) } ?? "-")
                        .font(.pixel(16))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: r.bestWeek.map { DayFormat.weekRange($0.ws) } ?? "HENÜZ YOK")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 12, leading: 4, bottom: 12, trailing: 4))
                .accessibilityElement(children: .combine)
                VStack(spacing: 8) {
                    Text("TOPLAM SKOR")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                    ShadowText(text: TimeText.hmShort(r.totalScore), size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    Text("TÜM ZAMANLAR")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 12, leading: 4, bottom: 12, trailing: 4))
                .accessibilityElement(children: .combine)
            }
            VStack(spacing: 10) {
                Door(action: { onPage(.shop) }) {
                    CoinView(glyph: "P", palette: .y, unit: 1)
                    Text("ÖDÜL DÜKKANI")
                    Spacer(minLength: 4)
                    Text(verbatim: "\(balance) P")
                        .foregroundColor(Pal.yellow)
                }
                .accessibilityLabel("Ödül dükkanı, \(balance) puan")
                Door(action: { onPage(.badges) }) {
                    CoinView(glyph: "trophy", palette: .y, unit: 1)
                    Text("ROZETLER")
                    Spacer(minLength: 4)
                    HStack(spacing: 4) {
                        ForEach(0..<book.recent.count, id: \.self) { i in
                            CoinView(glyph: book.recent[i].shownGlyph, palette: book.recent[i].palette, unit: 1)
                        }
                    }
                    Text(verbatim: "\(book.earnedCount)/\(book.totalCount)")
                        .foregroundColor(Pal.yellow)
                }
                .accessibilityLabel("Rozetler, \(book.earnedCount) / \(book.totalCount)")
                Door(action: { onPage(.done) }) {
                    PixelArt(sprite: .flag, unit: 2, tint: Pal.green)
                    Text("BİTİRDİKLERİM")
                    Spacer(minLength: 4)
                    Text(verbatim: "\(doneCount)")
                        .foregroundColor(Pal.yellow)
                }
                .accessibilityLabel("Bitirdiklerim, \(doneCount)")
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    private func tableRow(_ a: String, _ b: String, _ c: String) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: a).frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: b).frame(maxWidth: .infinity, alignment: .center)
            Text(verbatim: c).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .lineLimit(1)
        .padding(.horizontal, 8)
    }
}

/// Başka bir sayfaya açılan çerçeveli satır
struct Door<Content: View>: View {
    let action: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                content()
                PixelArt(sprite: .playS, unit: 2, tint: Pal.grey)
            }
            .font(.pixel(9))
            .foregroundColor(.white)
            .padding(.horizontal, 17)
            .frame(height: 48)
            .frame(maxWidth: .infinity)
            .background(Pal.boxBG)
            .overlay(Rectangle().strokeBorder(Pal.boxLine, lineWidth: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// ROZETLER: 50 rozet, gruplar hâlinde
struct BadgesScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onBadge: (BadgeStatus) -> Void

    var body: some View {
        let book = BadgeBook(engine.snapshot(at: Date()))
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "REKOR", action: onBack)
                    Spacer()
                }
                VStack(spacing: 10) {
                    ShadowText(text: "ROZETLER", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    HStack(spacing: 0) {
                        Text(verbatim: "\(book.earnedCount)").foregroundColor(Pal.yellow)
                        Text(verbatim: " / \(book.totalCount) KAZANILDI").foregroundColor(Pal.grey)
                    }
                    .font(.pixel(10))
                    .accessibilityElement(children: .combine)
                    Text(verbatim: "ROZET PUANIN \(engine.badgePoints)")
                        .font(.pixel(8))
                        .foregroundColor(Pal.cyan)
                    HStack(spacing: 10) {
                        ForEach([BadgeTier.bronz, .gumus, .altin, .elmas], id: \.rawValue) { t in
                            HStack(spacing: 4) {
                                Rectangle()
                                    .fill(Color(rgb: t.palette.colors.face))
                                    .frame(width: 8, height: 8)
                                Text(verbatim: "\(t.points)")
                                    .foregroundColor(Pal.grey)
                            }
                        }
                    }
                    .font(.pixel(7))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Bronz 10, gümüş 25, altın 50, elmas 100 puan. Bir grubu bitirmek 50 puan.")
                }
                ForEach(0..<book.sections.count, id: \.self) { si in
                    let sec = book.sections[si]
                    VStack(spacing: 12) {
                        HStack {
                            Text(verbatim: sec.group.name).foregroundColor(Pal.red)
                            Spacer()
                            Text(verbatim: "\(sec.items.filter { $0.earned != nil }.count)/\(sec.items.count)")
                                .foregroundColor(Pal.grey)
                        }
                        .font(.pixel(8))
                        .padding(.horizontal, 2)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4),
                                  spacing: 16) {
                            ForEach(0..<sec.items.count, id: \.self) { i in
                                badgeCell(sec.items[i])
                            }
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    private func badgeCell(_ b: BadgeStatus) -> some View {
        let on = b.earned != nil
        return Button {
            onBadge(b)
        } label: {
            VStack(spacing: 8) {
                CoinView(glyph: b.shownGlyph, palette: b.palette, on: on, unit: 2)
                Text(verbatim: b.shownName)
                    .font(.pixel(8))
                    .foregroundColor(on ? .white : Color(rgb: 0x5a5a78))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(b.shownName), \(on ? "kazanıldı" : "kilitli")")
    }
}

/// BİTİRDİKLERİM: bitirilen büyük işler
struct DoneScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let items = engine.doneItems
        let today = DayKey.key(Date())
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    BackLink(label: "REKOR", action: onBack)
                    Spacer()
                }
                VStack(spacing: 10) {
                    ShadowText(text: "BİTİRDİKLERİM", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    HStack(spacing: 8) {
                        PixelArt(sprite: .flag, unit: 2, tint: Pal.green)
                        Text(verbatim: "\(items.count) BÜYÜK İŞ")
                            .font(.pixel(8))
                            .foregroundColor(Pal.green)
                    }
                }
                CoursesBox(onDialog: onDialog)
                VStack(spacing: 0) {
                    Text("BİTİRDİĞİM İŞLER")
                        .font(.pixel(8))
                        .foregroundColor(Pal.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                        .padding(.bottom, 2)
                    if items.isEmpty {
                        Text(verbatim: "İLK BÜYÜK İŞİNİ\nAŞAĞIDAN EKLE")
                            .font(.pixel(8))
                            .foregroundColor(Pal.grey)
                            .multilineTextAlignment(.center)
                            .lineSpacing(6)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    ForEach(0..<items.count, id: \.self) { i in
                        let it = items[i]
                        Button {
                            onDialog(.deleteDone(it))
                        } label: {
                            VStack(spacing: 0) {
                                HStack(spacing: 10) {
                                    Text(verbatim: "\(i + 1).")
                                        .foregroundColor(Pal.yellow)
                                        .frame(width: 26, alignment: .leading)
                                    Text(verbatim: it.t)
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(verbatim: DayFormat.short(DayKey.key(ms: it.at), today: today))
                                        .font(.pixel(8))
                                        .foregroundColor(Pal.grey)
                                        .fixedSize()
                                }
                                .font(.pixel(9))
                                .frame(height: 40)
                                Rectangle().fill(Pal.rowLine).frame(height: 2)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(i + 1). \(it.t). Silmek için dokun")
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12))
                Button {
                    onDialog(.addDone)
                } label: {
                    HStack(spacing: 10) {
                        PixelArt(sprite: .plusS, unit: 2, tint: .white)
                        Text("İŞ EKLE")
                            .font(.pixel(9))
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .overlay(Rectangle().strokeBorder(Pal.grey, style: StrokeStyle(lineWidth: 3, dash: [9, 6])))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if !items.isEmpty {
                    Text("SİLMEK İÇİN İŞE DOKUN")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }
}
