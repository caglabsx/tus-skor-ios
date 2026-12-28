import SwiftUI

// 1.4 özellikleri: UZAY görünümleri
// (günlük hedef, rakip satırı, ANALİZ kartları, dersler, takım hedefi, kazanılan unvanlar)

/// Monitörün kendi zemini (kaydırırken üstteki sayfanın arkası)
struct UzayMonitorBackdrop: View {
    var body: some View {
        UzayCanvasImage(name: "UzayEkran")
            .offset(x: -UzayLayout.monitor.minX, y: -UzayLayout.monitor.minY)
            .frame(width: UzayLayout.monitor.width, height: UzayLayout.monitor.height, alignment: .topLeading)
            .clipped()
            // clipped() yalnızca çizimi kırpar; dokunma alanı da monitörle sınırlı olsun (yoksa sekmeleri örter)
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }
}

extension NavLayer {
    /// UZAY monitöründe: zemin monitörün görüntüsü. Kaydırma şeridi monitörün solundaki metal çerçevenin
    /// tamamı: ekranın sol kenarından monitörün biraz içine, sekmelerin altından ekranın altına kadar
    /// (o bölgede düğme yok).
    init(uzay open: Bool, swipe: Bool = true, onBack: @escaping () -> Void,
         @ViewBuilder base: () -> Base, @ViewBuilder top: () -> Top) {
        let m = UzayLayout.monitor
        let tabsBottom = (UzayLayout.tabLights.map(\.maxY).max() ?? 0) + 4
        self.init(open: open, swipe: swipe, inset: 0, edgeOut: m.minX,
                  edgeExtend: (top: max(0, m.minY - tabsBottom), bottom: max(0, UzayLayout.canvas.height - m.maxY)),
                  backdrop: AnyView(UzayMonitorBackdrop()), style: .crt, onBack: onBack, base: base, top: top)
    }
}

/// Fosfor ilerleme çubuğu
struct UzayProgressBar: View {
    let fraction: Double
    var color: Color = UzayPal.bright

    var body: some View {
        GeometryReader { g in
            Rectangle()
                .fill(color)
                .frame(width: max(0, (g.size.width - 2.67) * min(1, max(0, fraction))))
                .padding(1.33)
        }
        .frame(height: 7.33)
        .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
        .accessibilityHidden(true)
    }
}

/// UZAY BOSS'u: fosfor yeşili
struct UzayBossArt: View {
    let boss: Boss
    var defeated = false
    var cell: CGFloat = 2.67

    var body: some View {
        BossArt(boss: boss, defeated: defeated, cell: cell)
            .grayscale(1)
            .colorMultiply(defeated ? UzayPal.dim : UzayPal.bright)
            .uzayGlow(radius: defeated ? 0 : 1.5)
    }
}

/// Küçük − / + düğmesi
private struct UzayStep: View {
    let label: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            Text(verbatim: label)
                .font(.pixel(9))
                .foregroundColor(enabled ? UzayPal.bright : UzayPal.faint)
                .frame(width: 24, height: 20)
                .overlay(Rectangle().strokeBorder(enabled ? UzayPal.text : UzayPal.line, lineWidth: 0.67))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: Ayarlar

struct UzayGoalSettings: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(GoalKeys.rival) private var rivalOn = false
    @ObservedObject var reminder = MorningReminder.shared
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let cur = DailyGoal.current(engine.data, today: DayKey.key(Date()))
        VStack(alignment: .leading, spacing: 0) {
            UzaySection(title: "GÜNLÜK HEDEF")
                .padding(.top, 12)
            if let cur {
                stepRow("HAFTA İÇİ", value: cur.wd) { DailyGoal.set(wd: $0, we: cur.we) }
                    .padding(.top, 6)
                stepRow("HAFTA SONU", value: cur.we) { DailyGoal.set(wd: cur.wd, we: $0) }
                    .padding(.top, 4)
                UzayHelp(text: "Değişiklik bugünden itibaren geçerli; geçmiş günler eski hedefe göre kalır. İzin günlerinde hedef yok.")
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 4)
                Button {
                    Feedback.shared.tap()
                    DailyGoal.set(wd: 0, we: 0)
                } label: {
                    Text("HEDEFİ KALDIR")
                        .font(UzayPal.vt(10.67))
                        .foregroundColor(UzayPal.dim)
                        .underline()
                        .frame(height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, UzayM.text)
            } else {
                UzayHelp(text: "Kendine günlük bir çalışma hedefi koy. Monitörde ne kadar kaldığını görürsün; tutturduğun günler seri olur.")
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 6)
                Button("HEDEF KOY") {
                    Feedback.shared.tap()
                    let s = DailyGoal.suggestion(engine.snapshot(at: Date()))
                    DailyGoal.set(wd: s.wd, we: s.we)
                }
                .buttonStyle(UzayButtonStyle(height: 29.33))
                .padding(.horizontal, UzayM.box)
                .padding(.top, 6)
            }
            UzayCheck(label: "RAKİP SATIRI", on: rivalOn) {
                rivalOn.toggle()
                engine.refreshLiveActivity()
            }
            .padding(.top, 8)
            UzayHelp(text: "Monitörün altında sıradaki hedefini gösterir: ortalaman, geçen hafta, günlük hedefin, gruptaki rakibin ve rekorun.")
                .padding(.leading, 26)
                .padding(.trailing, UzayM.text)
                .padding(.top, 1.33)
            UzayCheck(label: "AKŞAM HATIRLATMASI", on: reminder.eveningOn) {
                Task { @MainActor in
                    if await reminder.toggleEvening() {
                        onDialog(.reminderBlocked)
                    }
                }
            }
            .padding(.top, 6)
            UzayHelp(text: "Hedefe ulaşmadıysan akşam 21:00'de kalan süreyi hatırlatır.")
                .padding(.leading, 26)
                .padding(.trailing, UzayM.text)
                .padding(.top, 1.33)
        }
    }

    private func stepRow(_ label: String, value: Int, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: label)
                .font(UzayPal.vt(13.33))
                .foregroundColor(UzayPal.text)
            Spacer()
            UzayStep(label: "-", enabled: value > 0) { set(value - DailyGoal.step) }
                .accessibilityLabel("\(label.lowercased(with: UzayFmt.tr)) hedefini azalt")
            Text(verbatim: value > 0 ? TimeText.hmShort(value) : "YOK")
                .font(UzayPal.vt(15))
                .foregroundColor(value > 0 ? UzayPal.bright : UzayPal.dim)
                .uzayGlow(radius: 1.5)
                .frame(width: 52)
                .accessibilityLabel("\(label.lowercased(with: UzayFmt.tr)) hedefi: \(value > 0 ? TimeText.spoken(value) : "yok")")
            UzayStep(label: "+", enabled: value < DailyGoal.maxSeconds) { set(value + DailyGoal.step) }
                .accessibilityLabel("\(label.lowercased(with: UzayFmt.tr)) hedefini artır")
        }
        .padding(.horizontal, UzayM.text)
    }
}

// MARK: ANALİZ kartları

private func uzayPair(_ a: UzayValueBox, _ b: UzayValueBox) -> some View {
    HStack(spacing: 6.67) {
        a
        b
    }
    .padding(.horizontal, UzayM.box)
    .frame(height: 39.33)
}

private func uzayTriple(_ a: UzayValueBox, _ b: UzayValueBox, _ c: UzayValueBox) -> some View {
    HStack(spacing: 4.67) {
        a
        b
        c
    }
    .padding(.horizontal, UzayM.box)
    .frame(height: 39.33)
}

struct UzayGoalCard: View {
    let snap: StatsSnapshot

    var body: some View {
        VStack(spacing: 0) {
            UzaySection(title: "GÜNLÜK HEDEF")
            if let g = DailyGoal.summary(snap), DailyGoal.current(snap.data, today: snap.today) != nil || g.monthDays > 0 {
                let mine = snap.total(snap.today)
                if let t = g.todayTarget {
                    HStack {
                        Text(verbatim: "BUGÜN \(TimeText.hmShort(mine)) / \(TimeText.hmShort(t))")
                            .foregroundColor(g.todayHit ? UzayPal.bright : UzayPal.text)
                        Spacer()
                        Text(verbatim: g.todayHit ? "TAMAM!" : "%\(Int(Double(mine) / Double(t) * 100))")
                            .foregroundColor(g.todayHit ? UzayPal.bright : UzayPal.amber)
                    }
                    .font(UzayPal.vt(13.33))
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 6)
                    UzayProgressBar(fraction: Double(mine) / Double(t), color: g.todayHit ? UzayPal.bright : UzayPal.amber)
                        .padding(.horizontal, UzayM.box)
                        .padding(.top, 3)
                } else {
                    UzayHelp(text: snap.isIzin(snap.today) ? "BUGÜN İZİN GÜNÜ" : "BUGÜN HEDEF YOK", size: 12)
                        .padding(.horizontal, UzayM.text)
                        .padding(.top, 6)
                }
                uzayTriple(UzayValueBox(label: "BU AY", value: "\(g.monthHit)/\(g.monthDays) GÜN"),
                           UzayValueBox(label: "SERİ", value: "\(g.streak) GÜN", color: UzayPal.amber),
                           UzayValueBox(label: "EN İYİ", value: "\(g.best) GÜN"))
                    .padding(.top, 6.67)
            } else {
                UzayHelp(text: "Ayarlar'dan günlük hedefini koyunca burada ilerlemeni ve hedef serini görürsün.", size: 11)
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 6)
            }
        }
        .frame(width: UzayM.w)
    }
}

struct UzayStreakCard: View {
    let snap: StatsSnapshot

    var body: some View {
        let st = StreakStats(snap)
        VStack(spacing: 0) {
            UzaySection(title: "SERİLER", right: "GÜNDE EN AZ 1 SAAT")
            uzayPair(UzayValueBox(label: "ŞU ANKİ SERİ", value: "\(st.current) GÜN", color: UzayPal.amber),
                     UzayValueBox(label: "EN UZUN SERİ", value: "\(st.best) GÜN"))
                .padding(.top, 6.67)
            UzayHelp(text: "İzin günleri seriyi bozmaz.")
                .padding(.horizontal, UzayM.text)
                .padding(.top, 4)
        }
        .frame(width: UzayM.w)
    }
}

struct UzayBreakCard: View {
    let snap: StatsSnapshot

    var body: some View {
        VStack(spacing: 0) {
            UzaySection(title: "MOLA KARNESİ", right: "SON 4 HAFTA")
            if let b = BreakStats(snap) {
                uzayTriple(UzayValueBox(label: "GÜNDE", value: String(format: "%.1f MOLA", b.perDay)),
                           UzayValueBox(label: "ORT. MOLA", value: UzayFmt.dur(Int(b.average))),
                           UzayValueBox(label: "SAATTE", value: "\(Int(b.perHour.rounded())) DK"))
                    .padding(.top, 6.67)
                UzayHelp(text: "Saatte: her 1 saat çalışmaya düşen mola süresi.")
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 4)
            } else {
                UzayHelp(text: "Kolu indirip verdiğin molalar burada toplanır.", size: 11)
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 6)
            }
        }
        .frame(width: UzayM.w)
    }
}

struct UzayMonthCompareCard: View {
    let snap: StatsSnapshot

    var body: some View {
        let m = MonthCompare(snap)
        VStack(spacing: 0) {
            UzaySection(title: "BU AY · GEÇEN AY", right: "İLK \(m.day) GÜN")
            uzayPair(UzayValueBox(label: "BU AY", value: UzayFmt.dur(m.thisMonth), color: UzayPal.amber),
                     UzayValueBox(label: "GEÇEN AY", value: UzayFmt.dur(m.lastMonth)))
                .padding(.top, 6.67)
            if m.thisMonth > 0 || m.lastMonth > 0 {
                let d = m.thisMonth - m.lastMonth
                UzayTrendRow(text: "GEÇEN AYDAN " + (d >= 0 ? "+" : "-") + UzayFmt.dur(abs(d)),
                             color: d >= 0 ? UzayPal.bright : UzayPal.amber, up: d == 0 ? nil : d > 0)
                    .padding(.top, 4)
            }
        }
        .frame(width: UzayM.w)
    }
}

struct UzayExamCard: View {
    let snap: StatsSnapshot
    @AppStorage(ExamDate.key) private var exam = ""

    var body: some View {
        VStack(spacing: 0) {
            UzaySection(title: "SINAVA KADAR")
            if let days = ExamDate.daysLeft(exam.isEmpty ? nil : exam, now: snap.now) {
                let avg = snap.average((1...28).map { DayKey.add(snap.today, -$0) }) ?? 0
                uzayPair(UzayValueBox(label: "KALAN", value: "\(days) GÜN", color: UzayPal.amber),
                         UzayValueBox(label: "GÜNLÜK ORT.", value: avg > 0 ? UzayFmt.dur(Int(avg)) : "-"))
                    .padding(.top, 6.67)
                if avg >= 60 {
                    UzayHelp(text: "Bu hızla sınava kadar yaklaşık \(Int(avg * Double(days) / 3600)) saat daha çalışırsın.",
                             color: UzayPal.text, size: 11)
                        .padding(.horizontal, UzayM.text)
                        .padding(.top, 4)
                }
            } else {
                UzayHelp(text: "Ayarlar'dan sınav tarihini seçince burada kalan günü ve tahmini toplam süreni görürsün.", size: 11)
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 6)
            }
        }
        .frame(width: UzayM.w)
    }
}

struct UzayNextBadgeCard: View {
    let snap: StatsSnapshot

    var body: some View {
        VStack(spacing: 0) {
            UzaySection(title: "SIRADAKİ NİŞAN")
            if let b = NextBadge.pick(BadgeBook(snap)) {
                HStack(spacing: 8) {
                    UzayPatch(glyph: b.def.glyph, on: true, radius: 13)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: b.def.name)
                            .font(.pixel(8))
                            .foregroundColor(UzayPal.bright)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if let p = b.progress {
                            Text(verbatim: p)
                                .font(UzayPal.vt(11))
                                .foregroundColor(UzayPal.dim)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        UzayProgressBar(fraction: b.fraction ?? 0, color: UzayPal.amber)
                    }
                }
                .padding(.horizontal, UzayM.text)
                .padding(.top, 6)
                .accessibilityElement(children: .combine)
            } else {
                UzayHelp(text: "Şimdilik yakın bir nişan yok. Çalışmaya devam!", size: 11)
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 6)
            }
        }
        .frame(width: UzayM.w)
    }
}

/// KARTLAR: aç-kapa ve sırala
struct UzayAnalysisEditView: View {
    let onBack: () -> Void
    @State var order: [AnalysisCard] = AnalysisLayout.order
    @State var hidden: Set<AnalysisCard> = AnalysisLayout.hidden

    var body: some View {
        ZStack(alignment: .topLeading) {
            UzayScrollArea(top: UzayM.subTop) {
                VStack(alignment: .leading, spacing: 0) {
                    UzayHelp(text: "İşaretli kartlar TELEMETRİ'de bu sırayla görünür.")
                        .padding(.horizontal, UzayM.text)
                        .padding(.top, 4)
                    ForEach(Array(order.enumerated()), id: \.element) { i, card in
                        HStack(spacing: 4) {
                            UzayCheck(label: card.name, on: !hidden.contains(card)) {
                                Feedback.shared.tap()
                                if hidden.contains(card) {
                                    hidden.remove(card)
                                } else {
                                    hidden.insert(card)
                                }
                                save()
                            }
                            arrow(left: true, enabled: i > 0) {
                                order.swapAt(i, i - 1)
                                save()
                            }
                            .accessibilityLabel("\(card.name) yukarı")
                            arrow(left: false, enabled: i < order.count - 1) {
                                order.swapAt(i, i + 1)
                                save()
                            }
                            .accessibilityLabel("\(card.name) aşağı")
                        }
                        .padding(.trailing, UzayM.box)
                        .frame(height: 26)
                    }
                    Button("VARSAYILANA DÖN") {
                        Feedback.shared.tap()
                        order = AnalysisCard.allCases
                        hidden = AnalysisCard.hiddenByDefault
                        save()
                    }
                    .buttonStyle(UzayButtonStyle(kind: .normal, height: 26.67))
                    .padding(.horizontal, UzayM.box)
                    .padding(.top, 8)
                    Color.clear.frame(height: 12)
                }
                .frame(width: UzayM.w, alignment: .leading)
            }
            UzayPageHeader(back: "TELEMETRİ", title: "KARTLAR", onBack: onBack)
        }
        .frame(width: UzayM.w, height: UzayM.h, alignment: .topLeading)
    }

    /// Yukarı / aşağı: üçgen döndürülmüş
    private func arrow(left: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            UzayTriangle(left: true)
                .fill(enabled ? UzayPal.text : UzayPal.line)
                .frame(width: 6, height: 8)
                .rotationEffect(.degrees(left ? 90 : -90))
                .frame(width: 24, height: 22)
                .overlay(Rectangle().strokeBorder(enabled ? UzayPal.dim : UzayPal.line, lineWidth: 0.67))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func save() {
        AnalysisLayout.save(order: order, hidden: hidden)
    }
}

// MARK: Dersler

struct UzayCoursesBlock: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let list = CourseBook.courses(engine.data)
        let full = CourseBook.fullRounds(engine.data)
        VStack(alignment: .leading, spacing: 0) {
            UzaySection(title: "DERSLER",
                        right: list.isEmpty ? nil : "\(full + 1). TUR: \(list.filter { $0.r.count > full }.count)/\(list.count)")
            if list.isEmpty {
                UzayHelp(text: "Derslerini ekle; her birinde kaçıncı turda olduğunu takip et. Hazır listelerden biriyle başla:")
                    .padding(.horizontal, UzayM.text)
                    .padding(.top, 4)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(0..<CourseTemplates.list.count, id: \.self) { i in
                        let t = CourseTemplates.list[i]
                        Button("\(t.name) DERSLERİ") {
                            Feedback.shared.tap()
                            CourseBook.useTemplate(t.courses)
                        }
                        .buttonStyle(UzayButtonStyle(kind: .normal, height: 26.67))
                    }
                }
                .padding(.horizontal, UzayM.box)
                .padding(.top, 6)
            } else {
                VStack(spacing: 4) {
                    ForEach(list) { c in
                        Button {
                            Feedback.shared.tap()
                            onDialog(.course(c.id))
                        } label: {
                            HStack(spacing: 6) {
                                Text(verbatim: c.n)
                                    .font(UzayPal.vt(13.33))
                                    .foregroundColor(UzayPal.text)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                Spacer(minLength: 4)
                                HStack(spacing: 2) {
                                    ForEach(0..<5, id: \.self) { k in
                                        Rectangle()
                                            .fill(k < c.r.count ? UzayPal.bright : Color.clear)
                                            .frame(width: 5.33, height: 5.33)
                                            .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                                    }
                                }
                                .accessibilityHidden(true)
                                Text(verbatim: c.r.isEmpty ? "-" : "\(c.r.count). TUR")
                                    .font(UzayPal.vt(12))
                                    .foregroundColor(c.r.count > full ? UzayPal.amber : UzayPal.dim)
                                    .frame(width: 38, alignment: .trailing)
                            }
                            .padding(.horizontal, 6.67)
                            .frame(height: 24)
                            .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(c.n), \(c.r.count) tur bitti. Açmak için dokun")
                    }
                }
                .padding(.horizontal, UzayM.box)
                .padding(.top, 6)
            }
            Button("+ DERS EKLE") {
                Feedback.shared.tap()
                onDialog(.addCourse)
            }
            .buttonStyle(UzayButtonStyle(kind: .normal, height: 26.67))
            .padding(.horizontal, UzayM.box)
            .padding(.top, 6)
            .disabled(list.count >= CourseBook.maxCourses)
        }
        .frame(width: UzayM.w, alignment: .leading)
    }
}

struct UzayCourseDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let courseID: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var confirmDelete = false

    var body: some View {
        let today = DayKey.key(Date())
        if let c = CourseBook.courses(engine.data).first(where: { $0.id == courseID }) {
            VStack(spacing: 10) {
                UzayDialogTitle(text: c.n)
                VStack(alignment: .leading, spacing: 3) {
                    if c.r.isEmpty {
                        Text("HENÜZ TUR BİTMEDİ")
                            .foregroundColor(UzayPal.dim)
                    }
                    ForEach(Array(c.r.enumerated()), id: \.offset) { i, at in
                        HStack {
                            Text(verbatim: "\(i + 1). TUR")
                                .foregroundColor(UzayPal.bright)
                            Spacer()
                            Text(verbatim: UzayFmt.short(DayKey.key(ms: at), today: today))
                                .foregroundColor(UzayPal.dim)
                        }
                    }
                }
                .font(UzayPal.vt(13.33))
                .frame(maxWidth: .infinity, alignment: .leading)
                if confirmDelete {
                    UzayHelp(text: "Bu ders ve turları silinsin mi?", color: UzayPal.text, size: 12, center: true)
                    UzayDialogButtons(cancel: "VAZGEÇ", confirm: "SİL", danger: true,
                                      onCancel: { confirmDelete = false },
                                      onConfirm: {
                                          CourseBook.remove(c.id)
                                          onClose()
                                      })
                } else {
                    Button("\(c.r.count + 1). TURU BİTİRDİM") {
                        finish(c)
                    }
                    .buttonStyle(UzayButtonStyle(height: 29.33))
                    HStack(spacing: 8) {
                        if !c.r.isEmpty {
                            Button("GERİ AL") {
                                Feedback.shared.tap()
                                CourseBook.change(c.id) { $0.r.removeLast() }
                            }
                            .buttonStyle(UzayButtonStyle(kind: .normal, height: 26.67))
                        }
                        Button("SİL") {
                            confirmDelete = true
                        }
                        .buttonStyle(UzayButtonStyle(kind: .danger, height: 26.67))
                    }
                    Button("KAPAT", action: onClose)
                        .buttonStyle(UzayButtonStyle(kind: .normal, height: 26.67))
                }
            }
        } else {
            Color.clear.frame(height: 1)
                .onAppear(perform: onClose)
        }
    }

    private func finish(_ c: Course) {
        let before = CourseBook.fullRounds(engine.data)
        CourseBook.change(c.id) { $0.r.append(Date().ms) }
        let after = CourseBook.fullRounds(engine.data)
        if after > before, CourseBook.courses(engine.data).count >= 2 {
            Feedback.shared.fire(.badge)
            onDialog(.notice("\(after). TUR TAMAMLANDI!",
                             "Bütün derslerde \(after). turu bitirdin. Bu büyük bir iş; kendini ödüllendir!"))
        } else {
            Feedback.shared.fire(.start)
            onClose()
        }
    }
}

struct UzayAddCourseDialog: View {
    let onClose: () -> Void
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        VStack(spacing: 12) {
            UzayDialogTitle(text: "DERS EKLE")
            VStack(alignment: .leading, spacing: 6) {
                Text("DERSİN ADI")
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
                    .onSubmit {
                        if !empty {
                            save()
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 34)
                    .overlay(Rectangle().strokeBorder(focused ? UzayPal.bright : UzayPal.line, lineWidth: 1))
                    .accessibilityLabel("Dersin adı")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "EKLE", confirmEnabled: !empty, onCancel: onClose,
                              onConfirm: save)
                .padding(.top, 4)
        }
        .onChange(of: text) { _, newValue in
            let up = String(newValue.uppercased(with: UzayFmt.tr).prefix(24))
            if up != newValue {
                text = up
            }
        }
        .task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            focused = true
        }
    }

    private func save() {
        CourseBook.add(text)
        onClose()
    }
}

// MARK: Takım hedefi (filonun ortak görevi)

struct UzayTeamGoalBlock: View {
    @EnvironmentObject var engine: StopwatchEngine
    let snap: GroupSync.Snapshot
    let owner: Bool
    let now: Date
    let onEdit: () -> Void

    var body: some View {
        let ws = DayKey.weekStart(DayKey.key(now))
        let goal = TeamGoal.goal(ws, snap: snap, engine: engine)
        let done = TeamGoal.progress(snap: snap, engine: engine, now: now)
        let won = done >= goal
        let boss = Boss.of(ws)
        VStack(alignment: .leading, spacing: 0) {
            UzaySection(title: boss.big ? "BIG BOSS GÖREVİ" : "FİLO GÖREVİ", right: "\(goal / 3600) SA")
            HStack(spacing: 8) {
                UzayBossArt(boss: boss, defeated: won, cell: boss.big ? 2 : 2.33)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: won ? "\(boss.name) YENİLDİ!" : boss.name)
                        .font(.pixel(7.33))
                        .foregroundColor(won ? UzayPal.bright : UzayPal.amber)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("YAKIT")
                        .font(.pixel(6.67))
                        .foregroundColor(UzayPal.dim)
                    UzayProgressBar(fraction: Double(done) / Double(max(1, goal)), color: won ? UzayPal.bright : UzayPal.amber)
                    Text(verbatim: "\(TimeText.hmShort(done)) / \(goal / 3600) SA")
                        .font(UzayPal.vt(12))
                        .foregroundColor(UzayPal.text)
                }
            }
            .padding(.horizontal, UzayM.text)
            .padding(.top, 6)
            UzayHelp(text: won ? "Filonun bu haftaki görevi tamam. Tebrikler!"
                               : (boss.big ? "Ayın son haftası: BIG BOSS geldi, hedef %50 daha yüksek. " : "")
                                 + "Filonun bu hafta çalıştığı her saat yakıt depoyu doldurur.")
                .padding(.horizontal, UzayM.text)
                .padding(.top, 4)
            if owner {
                Button("HEDEFİ DEĞİŞTİR") {
                    Feedback.shared.tap()
                    onEdit()
                }
                .buttonStyle(UzayButtonStyle(kind: .normal, height: 24))
                .padding(.horizontal, UzayM.box)
                .padding(.top, 5)
            }
        }
        .frame(width: UzayM.w, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct UzayTeamResult: View {
    let week: GroupWeek
    let goal: Int

    var body: some View {
        let all = week.rows.reduce(0) { $0 + $1.s }
        let won = all >= goal
        let boss = Boss.of(week.w)
        HStack(spacing: 8) {
            UzayBossArt(boss: boss, defeated: won, cell: boss.big ? 1.67 : 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: boss.name)
                    .font(.pixel(6.67))
                    .foregroundColor(UzayPal.dim)
                Text(won ? "FİLO GÖREVİ TAMAM!" : "FİLO GÖREVİ KAÇTI")
                    .font(.pixel(8))
                    .foregroundColor(won ? UzayPal.bright : UzayPal.amber)
                Text(verbatim: "\(TimeText.hmShort(all)) / \(goal / 3600) SA")
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.text)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, UzayM.text)
        .accessibilityElement(children: .combine)
    }
}

struct UzayGroupGoalDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let groupID: String
    let onClose: () -> Void
    @State var value: Int? = nil
    @State var saving = false
    @State var error: String? = nil

    var body: some View {
        let ws = DayKey.weekStart(DayKey.key(Date()))
        let snap = groups.snapshots[groupID]
        let current = snap.map { TeamGoal.base(ws, snap: $0, engine: engine) } ?? TeamGoal.minGoal
        let suggested = snap.map { TeamGoal.suggestion(ws, snap: $0, engine: engine) }
        let v = value ?? current
        VStack(spacing: 10) {
            UzayDialogTitle(text: "FİLO GÖREVİ")
            UzayHelp(text: "Bu haftanın hedefi. Değiştirmezsen sonraki haftalar da bu hedefle sürer.", center: true)
            HStack(spacing: 10) {
                UzayStep(label: "-", enabled: v > TeamGoal.minGoal) { value = max(TeamGoal.minGoal, v - TeamGoal.step) }
                    .accessibilityLabel("Azalt")
                Text(verbatim: "\(v / 3600) SA")
                    .font(UzayPal.vt(22))
                    .foregroundColor(UzayPal.bright)
                    .uzayGlow(radius: 2)
                    .frame(minWidth: 70)
                UzayStep(label: "+", enabled: v < TeamGoal.maxGoal) { value = min(TeamGoal.maxGoal, v + TeamGoal.step) }
                    .accessibilityLabel("Artır")
            }
            if let s = suggested {
                UzayHelp(text: "ÖNERİ: \(s / 3600) SA", center: true)
            }
            if Boss.isBig(ws) {
                UzayHelp(text: "BU HAFTA BIG BOSS: HEDEF ×1,5 = \(Int((Double(v) * TeamGoal.bigMultiplier / 3600).rounded(.up))) SA",
                         color: UzayPal.amber, center: true)
            }
            if let n = snap?.members.count, v < n * TeamGoal.perMemberForBadge {
                UzayHelp(text: "Nişan için hedef kişi başı en az 10 saat olmalı (\(n * 10) SA).", color: UzayPal.amber, center: true)
            }
            if let error {
                UzayHelp(text: error, color: UzayPal.amber, center: true)
            }
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: saving ? "..." : "KAYDET", confirmEnabled: !saving,
                              onCancel: onClose, onConfirm: { save(v) })
                .padding(.top, 4)
        }
    }

    private func save(_ v: Int) {
        saving = true
        error = nil
        Task { @MainActor in
            do {
                try await groups.setTeamGoal(groupID, seconds: v)
                onClose()
            } catch {
                self.error = (error as? GroupError)?.message ?? "Kaydedilemedi. Biraz sonra tekrar dene."
                saving = false
            }
        }
    }
}

// MARK: Kazanılan unvanlar

struct UzayEarnedTitles: View {
    let onChange: () -> Void
    @State var earned: Set<String> = EarnedTitles.cached

    var body: some View {
        let selected = ShopChoice.currentKey("unvan")
        VStack(alignment: .leading, spacing: 6.67) {
            UzaySection(title: "KAZANILAN UNVANLAR", right: "SATIN ALINMAZ")
                .padding(.top, 6)
            ForEach(ShopItems.earnedTitles, id: \.key) { t in
                let on = earned.contains(t.key)
                HStack(alignment: .top, spacing: 6.67) {
                    VStack(alignment: .leading, spacing: 3.33) {
                        if on {
                            TitleTag(key: t.key, look: .uzay)
                        } else {
                            Text(verbatim: "🔒 " + t.name)
                                .font(UzayPal.vt(13.33))
                                .foregroundColor(UzayPal.dim)
                        }
                        UzayHelp(text: t.info)
                    }
                    Spacer(minLength: 4)
                    if selected == t.key {
                        Text("SEÇİLİ")
                            .font(.pixel(7))
                            .foregroundColor(UzayPal.bright)
                    } else if on {
                        Button("KULLAN") {
                            UserDefaults.standard.set("unvan." + t.key, forKey: ShopChoice.key("unvan"))
                            Feedback.shared.tap()
                            Task { @MainActor in
                                await GroupSync.shared.pushMine()
                            }
                            onChange()
                        }
                        .buttonStyle(UzayButtonStyle(height: 24))
                        .fixedSize()
                    }
                }
                .padding(.horizontal, UzayM.text)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(t.osName). \(on ? "Kazanıldı" : "Kilitli"). \(t.info)")
            }
        }
        .onAppear {
            earned = EarnedTitles.refresh()
        }
    }
}
