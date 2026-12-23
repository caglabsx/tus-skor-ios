import SwiftUI

// MARK: Onur Panosu (REKOR)

/// UZAY: Onur Panosu. Üstte yolculuğun yakın kısmı ve HARİTA bağlantısı, toplam skor ve sıradaki durağa kalan;
/// altında en iyi 10 gün, en iyi hafta, Rozetler, Bitirdiklerim ve Uzay Pazarı kapıları.
struct UzayRecordsView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onOpenDay: (String) -> Void
    let onPage: (RekorPage) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 60)) { context in
            let snap = engine.snapshot(at: context.date)
            let journey = UzayJourney.seconds(engine.data, now: context.date.ms)
            ZStack(alignment: .topLeading) {
                UzayTabTitle(text: "ONUR PANOSU")
                UzayScrollArea(top: UzayM.tabTop) {
                    content(RecordsModel(snap), book: BadgeBook(snap), journey: journey, today: snap.today,
                            doneCount: snap.data.done?.count ?? 0, balance: engine.shopBalance(at: context.date))
                }
            }
            .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
        }
    }

    private func content(_ r: RecordsModel, book: BadgeBook, journey: Int, today: String, doneCount: Int,
                         balance: Int) -> some View {
        VStack(spacing: 0) {
            linkHeader
                .padding(.top, 2)
            UzayJourneyStrip(seconds: journey)
                .frame(width: UzayM.w, height: 86)
            journeyBoxes(totalScore: r.totalScore, journey: journey)
            UzaySection(title: "EN İYİ 10 GÜN")
                .padding(.top, 9)
            topTable(r, today: today)
            bestWeek(r)
                .padding(.top, 14.67)
            VStack(spacing: 5.33) {
                UzayDoor(label: "ROZETLER", spoken: "Rozetler, \(book.earnedCount) / \(book.totalCount)",
                         action: { onPage(.badges) },
                         icon: { UzayMedalIcon() },
                         right: {
                             HStack(spacing: 2.67) {
                                 ForEach(0..<book.recent.count, id: \.self) { i in
                                     UzayPatch(glyph: book.recent[i].shownGlyph, on: true, radius: 6)
                                 }
                                 Text(verbatim: "\(book.earnedCount)/\(book.totalCount)")
                                     .font(UzayPal.vt(12.67))
                                     .foregroundColor(UzayPal.bright)
                                     .padding(.leading, 4)
                             }
                         })
                UzayDoor(label: "BİTİRDİKLERİM", spoken: "Bitirdiklerim, \(doneCount)",
                         action: { onPage(.done) },
                         icon: { UzayFlagIcon() },
                         right: {
                             Text(verbatim: "\(doneCount)")
                                 .font(UzayPal.vt(12.67))
                                 .foregroundColor(UzayPal.bright)
                         })
                UzayDoor(label: "UZAY PAZARI", spoken: "Uzay pazarı, \(balance) puan",
                         action: { onPage(.shop) },
                         icon: { UzayPointIcon() },
                         right: {
                             Text(verbatim: "\(balance) P")
                                 .font(UzayPal.vt(12.67))
                                 .foregroundColor(UzayPal.bright)
                         })
            }
            .padding(.top, 12)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    /// "YOLCULUK ──────── HARİTA ▶"
    private var linkHeader: some View {
        HStack(spacing: 4.67) {
            Text("YOLCULUK")
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
            Rectangle()
                .fill(UzayPal.line)
                .frame(height: 0.67)
            Button {
                Feedback.shared.tap()
                onPage(.harita)
            } label: {
                HStack(spacing: 2.67) {
                    Text("HARİTA")
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(UzayPal.text)
                    UzayTriangle()
                        .fill(UzayPal.text)
                        .frame(width: 4, height: 6)
                }
                .padding(.leading, 6)
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Yolculuk haritası")
        }
        .padding(.horizontal, UzayM.text)
        .frame(height: 14)
    }

    private func journeyBoxes(totalScore: Int, journey: Int) -> some View {
        let k = UzayJourney.position(journey).index
        let label: String
        let value: String
        if k < UzayJourney.last, let rem = UzayJourney.remaining(journey) {
            label = "\(UzayJourney.stops[k + 1].dative) KALAN"
            value = UzayJourney.mapDuration(rem, roundUp: true)
        } else {
            label = "YOLCULUK"
            value = "TAMAM"
        }
        return HStack(spacing: 6.67) {
            statBox("TOPLAM SKOR", UzayFmt.dur(totalScore))
            statBox(label, value)
        }
        .padding(.horizontal, UzayM.box)
        .frame(height: 37.33)
    }

    private func statBox(_ label: String, _ value: String) -> some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .strokeBorder(UzayPal.text, lineWidth: 0.67)
            Text(verbatim: label)
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.leading, 6)
                .padding(.trailing, 4)
                .padding(.top, 5)
            Text(verbatim: value)
                .font(UzayPal.vt(16.67))
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(radius: 2)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 15.33)
        }
        .accessibilityElement(children: .combine)
    }

    private func topTable(_ r: RecordsModel, today: String) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .leading) {
                Text("SIRA")
                    .offset(x: UzayM.text)
                Text("SÜRE")
                    .offset(x: 38.67)
                Text("TARİH")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, UzayM.text)
            }
            .font(UzayPal.vt(9.33))
            .foregroundColor(UzayPal.dim)
            .frame(width: UzayM.w, height: 12)
            .padding(.top, 4)
            .accessibilityHidden(true)
            Rectangle()
                .fill(UzayPal.line)
                .frame(height: 0.67)
                .padding(.horizontal, UzayM.box)
                .padding(.top, 2)
            if r.top.isEmpty {
                Text("HENÜZ KAYIT YOK")
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.dim)
                    .frame(height: 26)
            }
            ForEach(0..<r.top.count, id: \.self) { i in
                let e = r.top[i]
                Button {
                    onOpenDay(e.key)
                } label: {
                    topRow(i, key: e.key, total: e.total, best: r.top[0].total, today: today)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(i + 1). \(UzayFmt.dur(e.total)), \(UzayFmt.short(e.key, today: today))")
                if i < r.top.count - 1 {
                    UzayDots(color: UzayPal.line, dot: 1.33, step: 3.33)
                        .padding(.horizontal, UzayM.box)
                }
            }
        }
    }

    private func topRow(_ i: Int, key: String, total: Int, best: Int, today: String) -> some View {
        let barX: CGFloat = 124
        let barW = UzayM.w - 52 - barX
        return ZStack(alignment: .leading) {
            if i == 0 {
                PixelArt(sprite: .uzayCrown, unit: 1.6667)
                    .offset(x: UzayM.text)
            } else {
                Text(verbatim: "\(i + 1).")
                    .font(UzayPal.vt(12))
                    .foregroundColor(i < 3 ? UzayPal.text : UzayPal.dim)
                    .offset(x: UzayM.text)
            }
            Text(verbatim: UzayFmt.dur(total))
                .font(UzayPal.vt(12.67))
                .foregroundColor(i == 0 ? UzayPal.bright : UzayPal.text)
                .offset(x: 38.67)
            UzayLED(fraction: Double(total) / Double(max(best, 1)), color: i == 0 ? UzayPal.amber : UzayPal.fill3,
                    seg: 2, gap: 1)
                .frame(width: barW, height: 4)
                .offset(x: barX)
            Text(verbatim: UzayFmt.short(key, today: today))
                .font(UzayPal.vt(11.33))
                .foregroundColor(UzayPal.dim)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, UzayM.text)
        }
        .frame(width: UzayM.w, height: 16.67)
        .contentShape(Rectangle())
    }

    private func bestWeek(_ r: RecordsModel) -> some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .strokeBorder(UzayPal.text, lineWidth: 0.67)
            Text("EN İYİ HAFTA")
                .font(.pixel(7.33))
                .foregroundColor(UzayPal.dim)
                .padding(.leading, 6)
                .padding(.top, 5)
            HStack(spacing: 4) {
                Text(verbatim: r.bestWeek.map { UzayFmt.dur($0.total) } ?? "-")
                    .font(UzayPal.vt(16.67))
                    .foregroundColor(UzayPal.bright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .uzayGlow(radius: 2)
                Spacer(minLength: 4)
                Text(verbatim: r.bestWeek.map { UzayFmt.weekRange($0.ws) } ?? "HENÜZ YOK")
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 5.33)
            .padding(.top, 16.67)
        }
        .frame(height: 37.33)
        .padding(.horizontal, UzayM.box)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Yolculuk şeridi

/// Onur Panosu'ndaki yolculuk: son varılan durak, sıradakiler ve aradaki gemi (5 durak görünür)
struct UzayJourneyStrip: View {
    let seconds: Int

    var body: some View {
        let pos = UzayJourney.position(seconds)
        let k = pos.index
        let last = UzayJourney.last
        let first = max(0, min(k - 1, last + 1 - 5))
        let w = UzayM.w
        let cw = (w - 9.33) / 5
        let xs: [CGFloat] = (0..<5).map { 4.67 + cw * (CGFloat($0) + 0.5) }
        let yp: CGFloat = 24
        let yr: CGFloat = 53.33
        let nose = shipNose(k: k, first: first, fraction: pos.fraction, xs: xs)
        let tail = nose - 20
        let leftEdge: CGFloat = first > 0 ? 11.33 : xs[0]
        let rightEdge: CGFloat = first + 5 < last + 1 ? w - 11.33 : xs[4]
        let moreLeft = first > 0
        let moreRight = first + 5 < last + 1
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                // geçilen yol düz, kalan yol noktalı
                if tail > leftEdge {
                    ctx.fill(Path(CGRect(x: leftEdge, y: yr - 0.5, width: tail - leftEdge, height: 1)),
                             with: .color(UzayPal.text))
                }
                var x = nose + 3.33
                while x < rightEdge {
                    ctx.fill(Path(CGRect(x: x, y: yr - 0.33, width: 2, height: 1)), with: .color(UzayPal.dim))
                    x += 4
                }
                if moreLeft {
                    var p = Path()
                    p.move(to: CGPoint(x: 4.67, y: yr))
                    p.addLine(to: CGPoint(x: 8.67, y: yr - 3))
                    p.addLine(to: CGPoint(x: 8.67, y: yr + 3))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(UzayPal.text))
                }
                if moreRight {
                    var p = Path()
                    p.move(to: CGPoint(x: w - 4.67, y: yr))
                    p.addLine(to: CGPoint(x: w - 8.67, y: yr - 3))
                    p.addLine(to: CGPoint(x: w - 8.67, y: yr + 3))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(UzayPal.dim))
                }
            }
            .frame(width: w, height: 86)
            ForEach(0..<5, id: \.self) { j in
                let i = first + j
                if i <= last {
                    stop(i, k: k, x: xs[j], yp: yp, yr: yr)
                }
            }
            PixelArt(sprite: .uzayShipRight, unit: 1)
                .frame(width: 20, height: 7)
                .position(x: nose - 10, y: yr)
        }
        .frame(width: w, height: 86, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Yolculuk: " + UzayJourney.readout(seconds).lowercased(with: UzayFmt.tr))
    }

    /// Geminin burnu: son varılan duraktan sıradakine giden yolun oranı kadar ileride
    private func shipNose(k: Int, first: Int, fraction: Double, xs: [CGFloat]) -> CGFloat {
        let a = xs[k - first]
        guard k < UzayJourney.last, k + 1 - first < xs.count else {
            return a - 6
        }
        let b = xs[k + 1 - first]
        let start = a + 4.67 + 21
        return start + CGFloat(fraction) * max(0, b - 5.33 - start)
    }

    @ViewBuilder
    private func stop(_ i: Int, k: Int, x: CGFloat, yp: CGFloat, yr: CGFloat) -> some View {
        let st = UzayJourney.stops[i]
        let seen = i <= k
        let next = i == k + 1
        let size = UzayIcons.route[st.icon] ?? (15, 15)
        Image("UzayRota-\(st.icon)-\(seen ? "a" : "d")")
            .resizable()
            .interpolation(.none)
            .frame(width: CGFloat(size.w) * 5 / 3, height: CGFloat(size.h) * 5 / 3)
            .position(x: x, y: yp)
        ZStack {
            if seen {
                Rectangle().fill(UzayPal.text)
            } else {
                Rectangle().fill(UzayPal.dark)
                Rectangle().strokeBorder(next ? UzayPal.bright : UzayPal.dim, lineWidth: 0.67)
            }
        }
        .frame(width: 4.67, height: 4.67)
        .position(x: x, y: yr)
        Text(verbatim: st.short)
            .font(UzayPal.vt(10.67))
            .foregroundColor(next ? UzayPal.bright : (seen ? UzayPal.text : UzayPal.dim))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: 52)
            .position(x: x, y: yr + 12)
        Text(verbatim: UzayJourney.hoursText(st.hours))
            .font(UzayPal.vt(9.33))
            .foregroundColor(next ? UzayPal.text : (seen ? UzayPal.dim : UzayPal.faint))
            .lineLimit(1)
            .frame(width: 52)
            .position(x: x, y: yr + 22)
    }
}

// MARK: Rozetler

/// UZAY: Rozetler. Kazanılanlar dolu ve parlak yamalar, kazanılmayanlar sönük.
struct UzayBadgesView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onBadge: (BadgeStatus) -> Void

    var body: some View {
        let book = BadgeBook(engine.snapshot(at: Date()))
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayM.subTop) {
                content(book)
            }
            UzayPageHeader(back: "ONUR PANOSU", title: "ROZETLER", onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private func content(_ book: BadgeBook) -> some View {
        let cw = (UzayM.w - UzayM.box * 2) / 4
        return VStack(spacing: 0) {
            (Text(verbatim: "\(book.earnedCount)").foregroundColor(UzayPal.bright)
                + Text(verbatim: " / \(book.totalCount) KAZANILDI").foregroundColor(UzayPal.text))
                .font(UzayPal.vt(15.33))
                .padding(.top, 2.67)
                .accessibilityElement(children: .combine)
            Text(verbatim: "ROZET PUANIN \(engine.badgePoints) · BRONZ 10 · GÜMÜŞ 25 · ALTIN 50 · ELMAS 100")
                .font(UzayPal.vt(11.33))
                .foregroundColor(UzayPal.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 2)
            ForEach(0..<book.sections.count, id: \.self) { si in
                let sec = book.sections[si]
                let got = sec.items.filter { $0.earned != nil }.count
                UzaySection(title: sec.group.name, right: "\(got)/\(sec.items.count)")
                    .padding(.top, 10)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(cw), spacing: 0, alignment: .top), count: 4),
                          spacing: 4) {
                    ForEach(0..<sec.items.count, id: \.self) { i in
                        cell(sec.items[i], width: cw)
                    }
                }
                .padding(.horizontal, UzayM.box)
                .padding(.top, 7.33)
            }
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    private func cell(_ b: BadgeStatus, width: CGFloat) -> some View {
        let on = b.earned != nil
        return Button {
            onBadge(b)
        } label: {
            VStack(spacing: 4) {
                UzayPatch(glyph: b.shownGlyph, on: on, radius: 18.67)
                Text(verbatim: b.shownName)
                    .font(UzayPal.vt(9.33))
                    .foregroundColor(on ? UzayPal.text : UzayPal.dim)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: width - 4)
            }
            .frame(width: width)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(b.shownName), \(on ? "kazanıldı" : "kilitli")")
    }
}

// MARK: Bitirdiklerim

/// UZAY: Bitirdiklerim. Bitirilen büyük işler; dokununca silinir.
struct UzayDoneView: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let items = engine.doneItems
        let today = DayKey.key(Date())
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayM.subTop) {
                content(items, today: today)
            }
            UzayPageHeader(back: "ONUR PANOSU", title: "BİTİRDİKLERİM", onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    private func content(_ items: [DoneItem], today: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                UzayFlagIcon()
                Text(verbatim: items.isEmpty ? "HENÜZ BÜYÜK İŞ YOK" : "\(items.count) BÜYÜK İŞ BİTİRDİN")
                    .font(UzayPal.vt(14.67))
                    .foregroundColor(UzayPal.bright)
                    .uzayGlow(radius: 2)
                Spacer(minLength: 0)
            }
            .padding(.leading, UzayM.text)
            .padding(.top, 6)
            UzayCoursesBlock(onDialog: onDialog)
                .padding(.top, 8)
                .padding(.bottom, 8)
            if !items.isEmpty {
                ZStack(alignment: .leading) {
                    Text("#")
                        .offset(x: UzayM.text)
                    Text("İŞ")
                        .offset(x: 30)
                    Text("TARİH")
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.trailing, UzayM.text)
                }
                .font(UzayPal.vt(9.33))
                .foregroundColor(UzayPal.dim)
                .frame(width: UzayM.w, height: 12)
                .padding(.top, 10)
                .accessibilityHidden(true)
                Rectangle()
                    .fill(UzayPal.line)
                    .frame(height: 0.67)
                    .padding(.horizontal, UzayM.box)
                    .padding(.top, 2)
                ForEach(0..<items.count, id: \.self) { i in
                    let it = items[i]
                    Button {
                        onDialog(.deleteDone(it))
                    } label: {
                        row(i, item: it, last: i == items.count - 1, today: today)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(i + 1). \(it.t). Silmek için dokun")
                    UzayDots(color: UzayPal.line, dot: 1.33, step: 3.33)
                        .padding(.horizontal, UzayM.box)
                }
            }
            Button("+ İŞ EKLE") {
                onDialog(.addDone)
            }
            .buttonStyle(UzayButtonStyle(height: 30))
            .padding(.horizontal, UzayM.box)
            .padding(.top, 13.33)
            if !items.isEmpty {
                Text("SİLMEK İÇİN İŞE DOKUN")
                    .font(UzayPal.vt(10.67))
                    .foregroundColor(UzayPal.dim)
                    .padding(.top, 10)
            }
            UzayHelp(text: "Bitirdiğin büyük işleri buraya ekle: bir dersin tekrarı, bir soru bankası, bir deneme. "
                     + "Her eklediğin iş Büyük İşler rozetlerine sayılır.", color: UzayPal.faint, center: true)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 10)
            Color.clear.frame(height: 12)
        }
        .frame(width: UzayM.w)
    }

    private func row(_ i: Int, item: DoneItem, last: Bool, today: String) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: "\(i + 1).")
                .font(UzayPal.vt(12))
                .foregroundColor(UzayPal.dim)
                .frame(width: 22, alignment: .leading)
            Text(verbatim: item.t)
                .font(UzayPal.vt(12.67))
                .foregroundColor(last ? UzayPal.bright : UzayPal.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 6)
            Text(verbatim: UzayFmt.short(DayKey.key(ms: item.at), today: today))
                .font(UzayPal.vt(11.33))
                .foregroundColor(UzayPal.dim)
                .fixedSize()
        }
        .padding(.horizontal, UzayM.text)
        .frame(height: 22)
        .contentShape(Rectangle())
    }
}
