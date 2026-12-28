import SwiftUI

// 1.4 özellikleri: CHRONIE OS görünümleri
// (günlük hedef, rakip satırı, ANALİZ kartları, dersler, takım hedefi, kazanılan unvanlar)

/// Lacivert dolgulu ilerleme çubuğu
struct OSBar: View {
    let fraction: Double
    var color: Color = OSPal.navy

    var body: some View {
        GeometryReader { g in
            Rectangle()
                .fill(color)
                .frame(width: max(0, (g.size.width - 4) * min(1, max(0, fraction))))
                .padding(2)
        }
        .frame(height: 16)
        .osField()
        .accessibilityHidden(true)
    }
}

// MARK: Rakip satırı

/// Ana penceredeki "Sıradaki" satırı (Rekor ve Sınava satırlarının altında)
struct OSRivalRow: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(GoalKeys.rival) private var rivalOn = false
    let now: Date
    @State private var banner: (text: String, until: Date)? = nil

    /// Satır görünecek mi (pencerenin yerleşimi için)
    @MainActor
    static func visible(at now: Date) -> Bool {
        GoalKeys.rivalOn && !Ladder.rungs(StopwatchEngine.shared.snapshot(at: now), now: now).isEmpty
    }

    var body: some View {
        let s = engine.snapshot(at: now)
        let mine = s.total(s.today)
        let rungs = Ladder.rungs(s, now: now)
        Group {
            if let b = banner, now < b.until {
                HStack(spacing: 10) {
                    PixelArt(sprite: .osFlag, unit: 2)
                    Text(verbatim: b.text)
                        .foregroundColor(Int(now.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? OSPal.green : OSPal.navy)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            } else if rivalOn, let r = Ladder.next(rungs, mine: mine) {
                HStack(spacing: 10) {
                    PixelArt(sprite: .osFlag, unit: 2)
                    Text(verbatim: "Sıradaki: \(r.title)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    OSDots()
                        .padding(.top, 12)
                    Text(verbatim: Ladder.left(r.target - mine))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Ladder.spoken(r, mine: mine))
            } else if rivalOn, !rungs.isEmpty {
                HStack(spacing: 10) {
                    PixelArt(sprite: .osFlag, unit: 2)
                    Text(mine > 0 ? "Bugün hepsini geçtin!" : "Sıradaki hedef yok")
                        .foregroundColor(OSPal.green)
                    Spacer(minLength: 0)
                }
            }
        }
        .font(OSPal.text(29))
        .foregroundColor(OSPal.ink)
        .frame(height: 38)
        .onChange(of: mine / 30) { _, _ in
            check(rungs: rungs, mine: mine, day: s.today)
        }
        .onAppear {
            check(rungs: rungs, mine: mine, day: s.today)
        }
    }

    private func check(rungs: [Rung], mine: Int, day: String) {
        guard let r = Ladder.celebrate(rungs: rungs, mine: mine, day: day, rivalOn: rivalOn) else { return }
        banner = (Ladder.passedOS(r), Date().addingTimeInterval(r.kind == .goal ? 6 : 4))
    }
}

// MARK: Ayarlar

struct OSGoalSettingsBox: View {
    @EnvironmentObject var engine: StopwatchEngine
    @AppStorage(GoalKeys.rival) private var rivalOn = false
    @ObservedObject var reminder = MorningReminder.shared
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let cur = DailyGoal.current(engine.data, today: DayKey.key(Date()))
        OSGroupBox(title: "Günlük hedef") {
            VStack(alignment: .leading, spacing: 8) {
                if let cur {
                    stepRow("Hafta içi", value: cur.wd) { DailyGoal.set(wd: $0, we: cur.we) }
                    stepRow("Hafta sonu", value: cur.we) { DailyGoal.set(wd: cur.wd, we: $0) }
                    OSHelpText(text: "Değişiklik bugünden itibaren geçerli; geçmiş günler eski hedefe göre kalır. İzin günlerinde hedef yok.")
                    Button {
                        DailyGoal.set(wd: 0, we: 0)
                    } label: {
                        Text("Hedefi kaldır")
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.navy)
                            .underline()
                            .frame(height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    OSHelpText(text: "Kendine günlük bir çalışma hedefi koy. Ana pencerede ne kadar kaldığını görürsün; tutturduğun günler seri olur.")
                    Button {
                        let s = DailyGoal.suggestion(engine.snapshot(at: Date()))
                        DailyGoal.set(wd: s.wd, we: s.we)
                    } label: {
                        Text("Hedef koy")
                            .font(OSPal.text(24))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OSButtonStyle(isDefault: true))
                    .frame(height: 40)
                }
                OSCheckbox(label: "Rakip satırı", on: rivalOn) {
                    rivalOn.toggle()
                    engine.refreshLiveActivity()
                }
                OSHelpText(text: "Ana pencerede sıradaki hedefini gösterir: ortalaman, geçen hafta, günlük hedefin, gruptaki rakibin ve rekorun.")
                OSCheckbox(label: "Akşam hatırlatması", on: reminder.eveningOn) {
                    Task { @MainActor in
                        if await reminder.toggleEvening() {
                            onDialog(.reminderBlocked)
                        }
                    }
                }
                OSHelpText(text: "Hedefe ulaşmadıysan akşam 21:00'de kalan süreyi hatırlatır.")
            }
        }
    }

    private func stepRow(_ label: String, value: Int, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: label)
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
            Spacer()
            stepButton(.osDown, enabled: value > 0) { set(value - DailyGoal.step) }
                .accessibilityLabel("\(label) hedefini azalt")
            Text(verbatim: value > 0 ? OSDuration.text(value) : "yok")
                .font(OSPal.text(24))
                .foregroundColor(OSPal.ink)
                .frame(width: 80)
                .padding(.vertical, 2)
                .osField()
                .accessibilityLabel("\(label) hedefi: \(value > 0 ? OSDuration.spoken(value) : "yok")")
            stepButton(.osUp, enabled: value < DailyGoal.maxSeconds) { set(value + DailyGoal.step) }
                .accessibilityLabel("\(label) hedefini artır")
        }
    }

    private func stepButton(_ icon: Sprite, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            PixelArt(sprite: icon, unit: 2)
                .opacity(enabled ? 1 : 0.35)
                .frame(width: 36)
        }
        .buttonStyle(OSButtonStyle())
        .frame(width: 40, height: 32)
        .disabled(!enabled)
    }
}

// MARK: ANALİZ kartları

private struct OSStat: View {
    let label: String
    let value: String
    var color: Color = OSPal.ink

    var body: some View {
        OSGroupBox(title: label) {
            Text(verbatim: value)
                .font(OSPal.text(26))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}

struct OSGoalCard: View {
    let snap: StatsSnapshot

    var body: some View {
        OSGroupBox(title: "Günlük hedef") {
            VStack(alignment: .leading, spacing: 8) {
                if let g = DailyGoal.summary(snap), DailyGoal.current(snap.data, today: snap.today) != nil || g.monthDays > 0 {
                    let mine = snap.total(snap.today)
                    if let t = g.todayTarget {
                        HStack {
                            Text(verbatim: "Bugün \(OSDuration.text(mine)) / \(OSDuration.text(t))")
                            Spacer()
                            Text(verbatim: g.todayHit ? "Tamam!" : "%\(Int(Double(mine) / Double(t) * 100))")
                                .foregroundColor(g.todayHit ? OSPal.green : OSPal.navy)
                        }
                        .font(OSPal.text(22))
                        .foregroundColor(OSPal.ink)
                        OSBar(fraction: Double(mine) / Double(t), color: g.todayHit ? OSPal.green : OSPal.navy)
                    } else {
                        Text(snap.isIzin(snap.today) ? "Bugün izin günü" : "Bugün hedef yok")
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.label)
                    }
                    HStack(spacing: 8) {
                        OSStat(label: "Bu ay", value: "\(g.monthHit)/\(g.monthDays) gün")
                        OSStat(label: "Seri", value: "\(g.streak) gün", color: OSPal.navy)
                        OSStat(label: "En iyi", value: "\(g.best) gün")
                    }
                } else {
                    OSHelpText(text: "Ayarlar'dan günlük hedefini koyunca burada ilerlemeni ve hedef serini görürsün.")
                }
            }
        }
    }
}

struct OSStreakCard: View {
    let snap: StatsSnapshot

    var body: some View {
        let st = StreakStats(snap)
        OSGroupBox(title: "Seriler · her gün en az 1 saat") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    OSStat(label: "Şu anki seri", value: "\(st.current) gün", color: OSPal.navy)
                    OSStat(label: "En uzun seri", value: "\(st.best) gün")
                }
                OSHelpText(text: "İzin günleri seriyi bozmaz.")
            }
        }
    }
}

struct OSBreakCard: View {
    let snap: StatsSnapshot

    var body: some View {
        OSGroupBox(title: "Mola karnesi · son 4 hafta") {
            if let b = BreakStats(snap) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        OSStat(label: "Günde", value: String(format: "%.1f mola", b.perDay))
                        OSStat(label: "Ort. mola", value: OSDuration.text(Int(b.average)))
                        OSStat(label: "Saatte", value: "\(Int(b.perHour.rounded())) dk")
                    }
                    OSHelpText(text: "Saatte: her 1 saat çalışmaya düşen mola süresi.")
                }
            } else {
                OSHelpText(text: "Kronometrede Mola'ya bastığın molalar burada toplanır.")
            }
        }
    }
}

struct OSMonthCompareCard: View {
    let snap: StatsSnapshot

    var body: some View {
        let m = MonthCompare(snap)
        OSGroupBox(title: "Bu ay · geçen ay · ilk \(m.day) gün") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    OSStat(label: "Bu ay", value: OSDuration.text(m.thisMonth), color: OSPal.navy)
                    OSStat(label: "Geçen ay", value: OSDuration.text(m.lastMonth))
                }
                if m.thisMonth > 0 || m.lastMonth > 0 {
                    let d = m.thisMonth - m.lastMonth
                    HStack(spacing: 6) {
                        PixelArt(sprite: d >= 0 ? .osTrendUp : .osTrendDown, unit: 2)
                        Text(verbatim: "Geçen aydan \(d >= 0 ? "+" : "-")\(OSDuration.text(abs(d)))")
                            .font(OSPal.text(22))
                            .foregroundColor(d >= 0 ? OSPal.green : OSPal.red)
                    }
                }
            }
        }
    }
}

struct OSExamCard: View {
    let snap: StatsSnapshot
    @AppStorage(ExamDate.key) private var exam = ""

    var body: some View {
        OSGroupBox(title: "Sınava kadar") {
            if let days = ExamDate.daysLeft(exam.isEmpty ? nil : exam, now: snap.now) {
                let avg = snap.average((1...28).map { DayKey.add(snap.today, -$0) }) ?? 0
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        OSStat(label: "Kalan", value: "\(days) gün", color: OSPal.red)
                        OSStat(label: "Günlük ort.", value: avg > 0 ? OSDuration.text(Int(avg)) : "-")
                    }
                    if avg >= 60 {
                        OSHelpText(text: "Bu hızla sınava kadar yaklaşık \(Int(avg * Double(days) / 3600)) saat daha çalışırsın.",
                                   color: OSPal.navy)
                    }
                }
            } else {
                OSHelpText(text: "Ayarlar'dan sınav tarihini seçince burada kalan günü ve tahmini toplam süreni görürsün.")
            }
        }
    }
}

struct OSNextBadgeCard: View {
    let snap: StatsSnapshot

    var body: some View {
        OSGroupBox(title: "Sıradaki rozet") {
            if let b = NextBadge.pick(BadgeBook(snap)) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        OSCoinView(glyph: b.def.glyph, palette: b.palette, unit: 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: OSFmt.sentence(b.def.name))
                                .font(OSPal.text(24))
                                .foregroundColor(OSPal.ink)
                            if let p = b.progress {
                                Text(verbatim: OSFmt.sentence(p))
                                    .font(OSPal.text(20))
                                    .foregroundColor(OSPal.label)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                            OSBar(fraction: b.fraction ?? 0)
                        }
                    }
                    OSHelpText(text: b.def.info)
                }
                .accessibilityElement(children: .combine)
            } else {
                OSHelpText(text: "Şimdilik yakın bir rozet yok. Çalışmaya devam!")
            }
        }
    }
}

/// Kartları düzenle (pencerenin içinde)
struct OSAnalysisEditView: View {
    let onBack: () -> Void
    @State var order: [AnalysisCard] = AnalysisLayout.order
    @State var hidden: Set<AnalysisCard> = AnalysisLayout.hidden

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Button(action: onBack) {
                    HStack(spacing: 6) {
                        PixelArt(sprite: .osPlayL, unit: 2)
                        Text("Analiz")
                            .font(OSPal.text(24))
                            .foregroundColor(OSPal.ink)
                    }
                    .frame(height: 36)
                    .padding(.horizontal, 10)
                }
                .buttonStyle(OSButtonStyle())
                .padding(.top, 8)
                OSHelpText(text: "İşaretli kartlar Analiz penceresinde bu sırayla görünür.")
                VStack(spacing: 0) {
                    ForEach(Array(order.enumerated()), id: \.element) { i, card in
                        HStack(spacing: 6) {
                            OSCheckbox(label: OSFmt.sentence(card.name), on: !hidden.contains(card)) {
                                if hidden.contains(card) {
                                    hidden.remove(card)
                                } else {
                                    hidden.insert(card)
                                }
                                save()
                            }
                            Spacer(minLength: 0)
                            arrow(.osUp, enabled: i > 0) {
                                order.swapAt(i, i - 1)
                                save()
                            }
                            .accessibilityLabel("\(card.name) yukarı")
                            arrow(.osDown, enabled: i < order.count - 1) {
                                order.swapAt(i, i + 1)
                                save()
                            }
                            .accessibilityLabel("\(card.name) aşağı")
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 44)
                        if i < order.count - 1 {
                            Rectangle().fill(OSPal.rowLine).frame(height: 1)
                        }
                    }
                }
                .osField()
                Button {
                    order = AnalysisCard.allCases
                    hidden = AnalysisCard.hiddenByDefault
                    save()
                } label: {
                    Text("Varsayılana dön")
                        .font(OSPal.text(24))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(OSButtonStyle())
                .frame(height: 40)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func arrow(_ icon: Sprite, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            PixelArt(sprite: icon, unit: 2)
                .opacity(enabled ? 1 : 0.35)
                .frame(width: 34)
        }
        .buttonStyle(OSButtonStyle())
        .frame(width: 38, height: 32)
        .disabled(!enabled)
    }

    private func save() {
        AnalysisLayout.save(order: order, hidden: hidden)
    }
}

// MARK: Dersler

struct OSCoursesBox: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let list = CourseBook.courses(engine.data)
        let full = CourseBook.fullRounds(engine.data)
        OSGroupBox(title: list.isEmpty ? "Dersler" : "Dersler · \(full + 1). tur: \(list.filter { $0.r.count > full }.count)/\(list.count)") {
            VStack(alignment: .leading, spacing: 8) {
                if list.isEmpty {
                    OSHelpText(text: "Derslerini ekle; her birinde kaçıncı turda olduğunu takip et. Hazır listelerden biriyle başlayabilirsin:")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(0..<CourseTemplates.list.count, id: \.self) { i in
                            let t = CourseTemplates.list[i]
                            Button {
                                CourseBook.useTemplate(t.courses)
                            } label: {
                                Text(verbatim: "\(t.name) dersleri")
                                    .font(OSPal.text(22))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(OSButtonStyle())
                            .frame(height: 38)
                        }
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, c in
                            Button {
                                onDialog(.course(c.id))
                            } label: {
                                HStack(spacing: 8) {
                                    Text(verbatim: OSFmt.sentence(c.n))
                                        .foregroundColor(OSPal.ink)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                    Spacer(minLength: 4)
                                    HStack(spacing: 3) {
                                        ForEach(0..<5, id: \.self) { k in
                                            Rectangle()
                                                .fill(k < c.r.count ? OSPal.navy : OSPal.paper)
                                                .frame(width: 9, height: 9)
                                                .overlay(Rectangle().strokeBorder(OSPal.darkIn, lineWidth: 1))
                                        }
                                    }
                                    .accessibilityHidden(true)
                                    Text(verbatim: c.r.isEmpty ? "-" : "\(c.r.count). tur")
                                        .foregroundColor(c.r.count > full ? OSPal.navy : OSPal.label)
                                        .frame(width: 58, alignment: .trailing)
                                }
                                .font(OSPal.text(22))
                                .padding(.horizontal, 8)
                                .frame(height: 38)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(c.n), \(c.r.count) tur bitti. Açmak için dokun")
                            if i < list.count - 1 {
                                Rectangle().fill(OSPal.rowLine).frame(height: 1)
                            }
                        }
                    }
                    .osField()
                }
                Button {
                    onDialog(.addCourse)
                } label: {
                    HStack(spacing: 6) {
                        PixelArt(sprite: .osPlus, unit: 2)
                        Text("Ders ekle…")
                            .font(OSPal.text(22))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(OSButtonStyle())
                .frame(height: 38)
                .disabled(list.count >= CourseBook.maxCourses)
            }
        }
    }
}

struct OSCourseDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let courseID: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var confirmDelete = false

    var body: some View {
        let today = DayKey.key(Date())
        if let c = CourseBook.courses(engine.data).first(where: { $0.id == courseID }) {
            OSDialogWindow(title: c.n, icon: .osTrophy, onClose: onClose) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        if c.r.isEmpty {
                            Text("Henüz tur bitmedi.")
                                .foregroundColor(OSPal.label)
                        }
                        ForEach(Array(c.r.enumerated()), id: \.offset) { i, at in
                            HStack {
                                Text(verbatim: "\(i + 1). tur")
                                    .foregroundColor(OSPal.ink)
                                Spacer()
                                Text(verbatim: OSFmt.short(DayKey.key(ms: at), today: today))
                                    .foregroundColor(OSPal.label)
                            }
                        }
                    }
                    .font(OSPal.text(22))
                    .padding(8)
                    .osField()
                    if confirmDelete {
                        Text("Bu ders ve turları silinsin mi?")
                            .font(OSPal.text(22))
                            .foregroundColor(OSPal.ink)
                        OSDialogButtons(items: [
                            .init(title: "Vazgeç", action: { confirmDelete = false }),
                            .init(title: "Sil", isDefault: true, danger: true, action: {
                                CourseBook.remove(c.id)
                                onClose()
                            }),
                        ])
                    } else {
                        Button {
                            finish(c)
                        } label: {
                            Text(verbatim: "\(c.r.count + 1). turu bitirdim")
                                .font(OSPal.text(24))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(OSButtonStyle(isDefault: true))
                        .frame(height: 42)
                        OSDialogButtons(items: buttons(c))
                    }
                }
            }
        } else {
            Color.clear.frame(height: 1)
                .onAppear(perform: onClose)
        }
    }

    private func buttons(_ c: Course) -> [OSDialogButtons.Item] {
        var list: [OSDialogButtons.Item] = []
        if !c.r.isEmpty {
            list.append(OSDialogButtons.Item(title: "Geri al", action: { CourseBook.change(c.id) { $0.r.removeLast() } }))
        }
        list.append(OSDialogButtons.Item(title: "Sil", danger: true, action: { confirmDelete = true }))
        list.append(OSDialogButtons.Item(title: "Kapat", action: onClose))
        return list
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

struct OSAddCourseDialog: View {
    let onClose: () -> Void
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        OSDialogWindow(title: "DERS EKLE", icon: .osTrophy, onClose: onClose) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Dersin adı:")
                    .font(OSPal.text(22))
                    .foregroundColor(OSPal.ink)
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(OSPal.text(26))
                    .foregroundColor(OSPal.ink)
                    .tint(OSPal.ink)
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
                    .frame(height: 36)
                    .osField()
                    .accessibilityLabel("Dersin adı")
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: "Ekle", isDefault: true, disabled: empty, action: save),
                ])
            }
        }
        .onChange(of: text) { _, newValue in
            let up = String(newValue.uppercased(with: OSFmt.tr).prefix(24))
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

// MARK: Takım hedefi

struct OSTeamGoalBox: View {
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
        OSGroupBox(title: (boss.big ? "BIG BOSS · " : "") + "Takım hedefi · \(goal / 3600) saat") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    BossArt(boss: boss, defeated: won, cell: boss.big ? 3 : 3.5)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: OSFmt.cap(boss.name) + (won ? " yenildi!" : ""))
                            .font(OSPal.text(24))
                            .foregroundColor(won ? OSPal.green : OSPal.red)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: "Kopyalanıyor… %\(min(100, Int(Double(done) / Double(max(1, goal)) * 100)))")
                            .font(OSPal.text(20))
                            .foregroundColor(OSPal.label)
                        OSBar(fraction: Double(done) / Double(max(1, goal)), color: won ? OSPal.green : OSPal.navy)
                        Text(verbatim: "\(OSDuration.text(done)) / \(goal / 3600) sa")
                            .font(OSPal.text(20))
                            .foregroundColor(OSPal.ink)
                    }
                }
                OSHelpText(text: won ? "Bu haftanın takım hedefi tamam. Tebrikler takım!"
                                     : (boss.big ? "Ayın son haftası: BIG BOSS geldi, hedef %50 daha yüksek. " : "")
                                       + "Grubun bu hafta çalıştığı her saat hedefe eklenir.")
                if owner {
                    Button(action: onEdit) {
                        Text("Hedefi değiştir…")
                            .font(OSPal.text(22))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OSButtonStyle())
                    .frame(height: 36)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct OSTeamResult: View {
    let week: GroupWeek
    let goal: Int

    var body: some View {
        let all = week.rows.reduce(0) { $0 + $1.s }
        let won = all >= goal
        let boss = Boss.of(week.w)
        OSGroupBox(title: "Takım hedefi") {
            HStack(spacing: 12) {
                BossArt(boss: boss, defeated: won, cell: boss.big ? 2.5 : 3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: OSFmt.cap(boss.name))
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.label)
                    Text(won ? "Takım hedefi tamam!" : "Takım hedefi kaçtı")
                        .font(OSPal.text(24))
                        .foregroundColor(won ? OSPal.green : OSPal.red)
                    Text(verbatim: "\(OSDuration.text(all)) / \(goal / 3600) sa")
                        .font(OSPal.text(20))
                        .foregroundColor(OSPal.ink)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct OSGroupGoalDialog: View {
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
        OSDialogWindow(title: "TAKIM HEDEFİ", icon: .osGrup, onClose: onClose) {
            VStack(alignment: .leading, spacing: 10) {
                OSHelpText(text: "Bu haftanın hedefi. Değiştirmezsen sonraki haftalar da bu hedefle sürer.")
                HStack(spacing: 10) {
                    Spacer()
                    step(.osDown, enabled: v > TeamGoal.minGoal) { value = max(TeamGoal.minGoal, v - TeamGoal.step) }
                        .accessibilityLabel("Azalt")
                    Text(verbatim: "\(v / 3600) saat")
                        .font(OSPal.text(30))
                        .foregroundColor(OSPal.ink)
                        .frame(minWidth: 110)
                        .padding(.vertical, 2)
                        .osField()
                    step(.osUp, enabled: v < TeamGoal.maxGoal) { value = min(TeamGoal.maxGoal, v + TeamGoal.step) }
                        .accessibilityLabel("Artır")
                    Spacer()
                }
                if let s = suggested {
                    OSHelpText(text: "Öneri: \(s / 3600) saat")
                }
                if Boss.isBig(ws) {
                    OSHelpText(text: "Bu hafta BIG BOSS: hedef ×1,5 = \(Int((Double(v) * TeamGoal.bigMultiplier / 3600).rounded(.up))) saat",
                               color: OSPal.navy)
                }
                if let n = snap?.members.count, v < n * TeamGoal.perMemberForBadge {
                    OSHelpText(text: "Rozet için hedef kişi başı en az 10 saat olmalı (\(n * 10) saat).", color: OSPal.red)
                }
                if let error {
                    OSHelpText(text: error, color: OSPal.red)
                }
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: saving ? "…" : "Kaydet", isDefault: true, disabled: saving, action: { save(v) }),
                ])
            }
        }
    }

    private func step(_ icon: Sprite, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.shared.tap()
            action()
        } label: {
            PixelArt(sprite: icon, unit: 2)
                .opacity(enabled ? 1 : 0.35)
                .frame(width: 40)
        }
        .buttonStyle(OSButtonStyle())
        .frame(width: 44, height: 36)
        .disabled(!enabled)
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

struct OSEarnedTitlesBox: View {
    let onChange: () -> Void
    @State var earned: Set<String> = EarnedTitles.cached

    var body: some View {
        let selected = ShopChoice.currentKey("unvan")
        OSGroupBox(title: "Kazanılan unvanlar · satın alınmaz") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(ShopItems.earnedTitles, id: \.key) { t in
                    let on = earned.contains(t.key)
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            if on {
                                TitleTag(key: t.key, look: .os)
                            } else {
                                HStack(spacing: 6) {
                                    PixelArt(sprite: .shopIcon("lock", os: true), unit: 1.5)
                                    Text(verbatim: t.osName)
                                        .font(OSPal.text(22))
                                        .foregroundColor(OSPal.label)
                                }
                            }
                            OSHelpText(text: t.info)
                        }
                        Spacer(minLength: 4)
                        if selected == t.key {
                            PixelArt(sprite: .osCheck, unit: 2)
                                .accessibilityLabel("Seçili")
                        } else if on {
                            Button {
                                UserDefaults.standard.set("unvan." + t.key, forKey: ShopChoice.key("unvan"))
                                Feedback.shared.tap()
                                Task { @MainActor in
                                    await GroupSync.shared.pushMine()
                                }
                                onChange()
                            } label: {
                                Text("Kullan")
                                    .font(OSPal.text(22))
                                    .padding(.horizontal, 10)
                            }
                            .buttonStyle(OSButtonStyle(isDefault: true))
                            .frame(height: 34)
                            .fixedSize()
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(t.osName). \(on ? "Kazanıldı" : "Kilitli"). \(t.info)")
                }
            }
        }
        .onAppear {
            earned = EarnedTitles.refresh()
        }
    }
}
