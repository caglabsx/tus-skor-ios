import SwiftUI

// MARK: Kokpit (ana ekran)

/// UZAY ana ekranı: kol başlatır ve duraklatır; kapak yalnızca moladayken açıktır, BİTİR o zaman basılır.
/// Pencerede yolculuğun son durağı görünür. Sol gösterge sıradaki durağa kalan süreyi gösterir (dokununca harita).
struct UzayMainScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onTab: (AppTab) -> Void
    let onSettings: () -> Void
    let onMap: () -> Void
    @AppStorage(UzayKeys.introDone) private var introDone = false
    @AppStorage(UzayKeys.hintDone) private var hintDone = false
    @AppStorage(UzayKeys.announced) private var announced = 0
    @State private var introStart: Date? = nil
    @State private var arrival: Int? = nil
    @State private var coverWarning: Date? = nil
    /// RAKİP SATIRI kutlaması: monitörün başlığında birkaç saniye
    @State private var rivalBanner: (text: String, until: Date)? = nil

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let phase = engine.phase
            let journey = UzayJourney.seconds(engine.data, now: now.ms)
            let index = UzayJourney.position(journey).index
            UzayStage {
                ZStack(alignment: .topLeading) {
                    UzayCanvasImage(name: baseImage(phase))
                    UzayWindowView(index: index)
                    UzayTabLight(index: 0)
                    readouts(journey: journey, now: now)
                    crt(phase: phase, now: now)
                    controls
                    UzayTabButtons(selected: .saat, onSelect: onTab)
                    if !hintDone && phase == .idle && introStart == nil {
                        UzayHint(index: index)
                    }
                    if let a = arrival {
                        UzayArrivalView(index: a) {
                            arrival = nil
                        }
                    }
                    if let start = introStart {
                        UzayIntroView(start: start, index: index) {
                            finishIntro()
                        }
                    }
                }
            }
        }
        .task { @MainActor in
            if !introDone && introStart == nil {
                startIntro()
            }
            while !Task.isCancelled {
                checkArrival()
                checkRival()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func baseImage(_ phase: TimerPhase) -> String {
        switch phase {
        case .running: return "UzayKokpitCalisiyor"
        case .paused: return "UzayKokpitMolada"
        case .idle: return "UzayKokpitHazir"
        }
    }

    // MARK: Göstergeler

    private func readouts(journey: Int, now: Date) -> some View {
        ZStack(alignment: .topLeading) {
            UzayReadout(text: UzayJourney.readout(journey), box: UzayLayout.readLeft)
            UzayReadout(text: "REKOR > " + TimeText.hm(engine.hiScore(at: now)), box: UzayLayout.readRight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sıradaki durağa \(UzayJourney.readout(journey).lowercased(with: Locale(identifier: "tr_TR"))). Rekor \(TimeText.hm(engine.hiScore(at: now)))")
    }

    private func crt(phase: TimerPhase, now: Date) -> some View {
        let warn = coverWarning.map { now.timeIntervalSince($0) < 2.2 } ?? false
        let look = crtTitle(phase: phase, warn: warn)
        let seconds = phase == .idle ? 0 : engine.activeSeconds(at: now)
        let exam = ExamDate.line(ExamDate.current, now: now)
        // RAKİP SATIRI: sınav satırıyla dörder saniye sırayla
        var sub = exam
        if GoalKeys.rivalOn {
            let s = engine.snapshot(at: now)
            let mine = s.total(s.today)
            if let r = Ladder.next(Ladder.rungs(s, now: now), mine: mine) {
                let rival = "SIRADAKİ: \(r.name) \(Ladder.left(r.target - mine))"
                sub = exam == nil || Int(now.timeIntervalSinceReferenceDate) / 4 % 2 == 0 ? rival : exam
            }
        }
        return UzayCRT(title: look.title, color: look.color, glow: look.glow, time: TimeText.hms(seconds),
                       digit: digitColor(phase), sub: sub)
    }

    /// Yeni geçilen basamak varsa monitörün başlığında kutla
    private func checkRival() {
        let now = Date()
        let s = engine.snapshot(at: now)
        let mine = s.total(s.today)
        guard let r = Ladder.celebrate(rungs: Ladder.rungs(s, now: now), mine: mine, day: s.today,
                                       rivalOn: GoalKeys.rivalOn) else { return }
        rivalBanner = (Ladder.passed(r), now.addingTimeInterval(r.kind == .goal ? 6 : 4))
    }

    /// Monitörün başlığı: motor durumu (moladayken sarı); kapak kapalıyken BİTİR'e basılınca ÖNCE MOLA VER
    private func crtTitle(phase: TimerPhase, warn: Bool) -> (title: String, color: Color, glow: Color) {
        if warn {
            return ("ÖNCE MOLA VER", UzayPal.amber, UzayPal.amberGlow)
        }
        if let b = rivalBanner, Date() < b.until {
            return (b.text, UzayPal.amber, UzayPal.amberGlow)
        }
        switch phase {
        case .running:
            return ("MOTOR ÇALIŞIYOR", UzayPal.bright, UzayPal.glow)
        case .paused:
            let rest = engine.breakSeconds(at: Date()).map { " " + TimeText.ms($0) } ?? ""
            return ("MOLADA" + rest, Color(rgb: 0xffce6e), UzayPal.amberGlow)
        case .idle:
            if !hintDone {
                return ("YÖRÜNGEDESİN", UzayPal.bright, UzayPal.glow)
            }
            return ("MOTOR KAPALI", Color(rgb: 0x78cd82), Color(rgb: 0x32aa46))
        }
    }

    private func digitColor(_ phase: TimerPhase) -> Color {
        switch phase {
        case .running: return Color(rgb: 0x8cff8c)
        case .paused: return Color(rgb: 0x6ed778)
        case .idle: return Color(rgb: 0x5fbe69)
        }
    }

    // MARK: Düğmeler

    private var controls: some View {
        ZStack(alignment: .topLeading) {
            hotspot(UzayLayout.lever, spoken: leverSpoken, action: toggle)
            hotspot(UzayLayout.leverPlate, spoken: leverSpoken, action: toggle)
                .accessibilityHidden(true)
            hotspot(UzayLayout.endButton, spoken: "Bitir", action: end)
            hotspot(UzayLayout.endPlate, spoken: "Bitir", action: end)
                .accessibilityHidden(true)
            hotspot(UzayLayout.astronaut.insetBy(dx: -6, dy: -2), spoken: "Ayarlar", action: onSettings)
            hotspot(UzayLayout.readLeft.insetBy(dx: 0, dy: -12), spoken: "Yolculuk haritası", action: onMap)
            if BuildKind.isTestFlight {
                // TestFlight: monitöre uzun basınca ilk açılış gösterisi ve kol ipucu yeniden görünür
                Color.clear
                    .contentShape(Rectangle())
                    .uzayPlace(UzayLayout.crt)
                    .onLongPressGesture(minimumDuration: 1.2) {
                        hintDone = false
                        startIntro()
                    }
                    .accessibilityHidden(true)
            }
        }
    }

    private var leverSpoken: String {
        switch engine.phase {
        case .running: return "Duraklat"
        case .paused: return "Devam"
        case .idle: return "Başlat"
        }
    }

    private func hotspot(_ r: CGRect, spoken: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .uzayPlace(r)
        .accessibilityLabel(spoken)
    }

    /// Kol: başlat, duraklat, devam
    private func toggle() {
        switch engine.phase {
        case .running:
            engine.pause()
            Feedback.shared.fire(.pause)
        case .paused:
            engine.start()
            Feedback.shared.play(.devam)
            Feedback.shared.tap()
        case .idle:
            engine.start()
            Feedback.shared.fire(.start)
        }
        hintDone = true
    }

    /// BİTİR: kapak yalnızca moladayken açık
    private func end() {
        switch engine.phase {
        case .paused:
            engine.stop()
            Feedback.shared.fire(.stop)
        case .running:
            coverWarning = Date()
            Feedback.shared.notify(.warning)
        case .idle:
            break
        }
    }

    // MARK: İlk açılış ve varış

    private func startIntro() {
        introStart = Date()
        Feedback.shared.playFile("uzay_acilis")
    }

    private func finishIntro() {
        guard introStart != nil else { return }
        introStart = nil
        introDone = true
        announced = UzayJourney.position(UzayJourney.seconds(engine.data, now: Date().ms)).index
    }

    private func checkArrival() {
        guard introStart == nil, arrival == nil, introDone else { return }
        let index = UzayJourney.position(UzayJourney.seconds(engine.data, now: Date().ms)).index
        if index > announced {
            announced = index
            arrival = index
            Feedback.shared.fire(.badge)
        } else if index < announced {
            announced = index
        }
    }
}

/// Üst göstergelerden birinin yazısı (sığmazsa küçülür)
struct UzayReadout: View {
    let text: String
    let box: CGRect

    var body: some View {
        Text(verbatim: text)
            .font(UzayPal.vt(14.7))
            .foregroundColor(UzayPal.bright)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .uzayGlow(radius: 2)
            .frame(width: box.width - 12, height: box.height, alignment: .leading)
            .position(x: box.midX, y: box.midY + 0.3)
    }
}

/// Ortadaki monitör: başlık ve 7 parçalı süre
struct UzayCRT: View {
    let title: String
    let color: Color
    let glow: Color
    let time: String
    let digit: Color
    /// Altta küçük satır: "SINAVA 87 GÜN" (sınav tarihi seçiliyse)
    var sub: String? = nil

    var body: some View {
        let r = UzayLayout.crt
        ZStack(alignment: .topLeading) {
            Text(verbatim: title)
                .font(.pixel(12))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .uzayGlow(glow, radius: 3)
                .frame(width: r.width * 0.84)
                .position(x: r.midX, y: r.minY + r.height * 0.24)
            UzaySegmentTime(text: time, color: digit)
                .frame(width: r.width * 0.84, height: 34)
                .position(x: r.midX, y: r.minY + r.height * 0.61)
            if let sub {
                Text(verbatim: sub)
                    .font(UzayPal.vt(13.33))
                    .foregroundColor(UzayPal.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .uzayGlow(radius: 2)
                    .frame(width: r.width * 0.84)
                    .position(x: r.midX, y: r.minY + r.height * 0.88)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(time)" + (sub.map { ", " + $0 } ?? ""))
    }
}

// MARK: İpucu

/// İlk açılıştan sonra, kol ilk kez itilene kadar: sıradaki durak ve "BAŞLAMAK İÇİN KOLU İT"
struct UzayHint: View {
    let index: Int
    @State private var shown = false

    var body: some View {
        let panel = CGRect(x: 36.67, y: 500, width: 319.67, height: 60)
        let line = index == 0 ? "İLK DURAK: " + UzayJourney.stops[1].name
            : (index < UzayJourney.last ? "SIRADAKİ DURAK: " + UzayJourney.stops[index + 1].name : "YOLCULUK TAMAM")
        ZStack(alignment: .topLeading) {
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let a = 0.55 + 0.45 * sin(2 * Double.pi * 1.6 * t)
                let p = UzayLayout.leverPlate
                ZStack {
                    ForEach(0..<3, id: \.self) { k in
                        RoundedRectangle(cornerRadius: 8.67 + CGFloat(k) * 4)
                            .stroke(UzayPal.amber.opacity(a * [1, 0.59, 0.27][k]), lineWidth: 1.67)
                            .frame(width: p.width + 12 + CGFloat(k) * 8, height: p.height + 12 + CGFloat(k) * 8)
                    }
                }
                .position(x: p.midX, y: p.midY)
            }
            ZStack {
                Rectangle().fill(UzayPal.dark.opacity(0.92))
                Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1)
                Text(verbatim: line)
                    .font(UzayPal.vt(13.33))
                    .foregroundColor(UzayPal.bright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .uzayGlow(radius: 2)
                    .padding(.horizontal, 8)
                    .position(x: panel.width / 2, y: 18.67)
                Text("BAŞLAMAK İÇİN KOLU İT")
                    .font(.pixel(10))
                    .foregroundColor(UzayPal.amber)
                    .uzayGlow(UzayPal.amberGlow, radius: 2)
                    .position(x: panel.width / 2, y: 39.33)
            }
            .uzayPlace(panel)
            Path { p in
                p.move(to: CGPoint(x: 156.67, y: 560))
                p.addLine(to: CGPoint(x: 170, y: 560))
                p.addLine(to: CGPoint(x: 163.33, y: 575.33))
                p.closeSubpath()
            }
            .fill(UzayPal.bright)
        }
        .allowsHitTesting(false)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.3)) {
                shown = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(line). Başlamak için kolu it.")
    }
}

// MARK: Yeni durak kutlaması

struct UzayArrivalView: View {
    let index: Int
    let onClose: () -> Void

    var body: some View {
        let stop = UzayJourney.stops[index]
        let next: String
        if index < UzayJourney.last {
            let n = UzayJourney.stops[index + 1]
            next = "\(n.short) · \(n.hours - stop.hours) SA"
        } else {
            next = "YOLCULUK TAMAM"
        }
        let hours = UzayJourney.hoursText(stop.hours).replacingOccurrences(of: " SA", with: "")
        return ZStack(alignment: .top) {
            // arka plan kararır; yalnızca pencere (yeni manzara) aydınlık kalır
            Color.black.opacity(0.66)
                .mask {
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                        Image("UzayCamMaske")
                            .resizable()
                            .uzayPlace(UzayLayout.glass)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                Text("YENİ DURAK")
                    .font(.pixel(9.33))
                    .foregroundColor(UzayPal.dim)
                    .frame(height: 10)
                    .padding(.top, 19.67)
                Text(verbatim: stop.dative + " VARDIN!")
                    .font(.pixel(16.67))
                    .foregroundColor(UzayPal.bright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .uzayGlow(radius: 3)
                    .overlay {
                        GeometryReader { g in
                            let h = g.size.height / 2
                            UzaySparkle(size: 4, color: UzayPal.amber).position(x: -16.67, y: h - 10)
                            UzaySparkle(size: 2.33, color: UzayPal.bright).position(x: -8.67, y: h + 7.33)
                            UzaySparkle(size: 3, color: UzayPal.bright).position(x: g.size.width + 15.33, y: h - 8)
                            UzaySparkle(size: 4, color: UzayPal.amber).position(x: g.size.width + 10, y: h + 8.67)
                        }
                    }
                    .frame(maxWidth: 270)
                    .frame(height: 18)
                    .padding(.top, 14)
                Text(verbatim: "\(hours) SAATLİK ÇALIŞMAYLA BURADASIN")
                    .font(UzayPal.vt(13.33))
                    .foregroundColor(UzayPal.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(height: 14)
                    .padding(.top, 8)
                Text(verbatim: stop.info.uppercased(with: Locale(identifier: "tr_TR")))
                    .font(UzayPal.vt(12))
                    .foregroundColor(UzayPal.text)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 23.33)
                    .padding(.top, 9)
                Rectangle()
                    .fill(UzayPal.line)
                    .frame(height: 0.67)
                    .padding(.horizontal, 20)
                    .padding(.top, 17)
                row("SIRADAKİ DURAK", next)
                    .padding(.top, 9.67)
                row("VARILAN DURAK", "\(index) / \(UzayJourney.last)")
                    .padding(.top, 4)
                Button(action: onClose) {
                    Text("DEVAM")
                        .font(.pixel(11.33))
                        .foregroundColor(UzayPal.bright)
                        .uzayGlow(radius: 2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 33.33)
                        .overlay(Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1.33))
                        .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67).padding(2.67))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
                .padding(.top, 16.33)
                .padding(.bottom, 25.33)
            }
            .frame(width: 329)
            .background(UzayPal.dark.opacity(0.93))
            .overlay(UzayScanlines().allowsHitTesting(false))
            .overlay(Rectangle().strokeBorder(UzayPal.bright, lineWidth: 1.33))
            .overlay(Rectangle().strokeBorder(UzayPal.line, lineWidth: 0.67).padding(3.33))
            .padding(.top, 443.33)
        }
        .frame(width: UzayLayout.canvas.width, height: UzayLayout.canvas.height)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func row(_ a: String, _ b: String) -> some View {
        HStack {
            Text(verbatim: a)
                .foregroundColor(UzayPal.dim)
            Spacer(minLength: 8)
            Text(verbatim: b)
                .foregroundColor(UzayPal.bright)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .font(UzayPal.vt(12.67))
        .frame(height: 14)
        .padding(.horizontal, 23.33)
        .accessibilityElement(children: .combine)
    }
}

/// Küçük artı biçimli parıltı
struct UzaySparkle: View {
    let size: CGFloat
    let color: Color

    var body: some View {
        ZStack {
            Rectangle().fill(color).frame(width: size * 2, height: 1)
            Rectangle().fill(color).frame(width: 1, height: size * 2)
        }
        .frame(width: size * 2, height: size * 2)
        .accessibilityHidden(true)
    }
}

// MARK: İlk açılış gösterisi

/// Tema alınıp ilk kez açılınca (yaklaşık 4 saniye): sistemler açılır, sekmeler yanar, kalkış, yörünge.
/// Dokununca geçilir. Sonunda ana ekran "YÖRÜNGEDESİN" ve kol ipucuyla kalır.
struct UzayIntroView: View {
    let start: Date
    let index: Int
    let onDone: () -> Void

    private static let boot = ["CHRONIE UZAY", "SİSTEMLER AÇILIYOR…", "YAKIT ....... TAMAM", "NAVİGASYON .. TAMAM"]
    private static let bootAt: [(Double, Double)] = [(0.15, 0.30), (0.33, 0.50), (0.52, 0.66), (0.68, 0.82)]
    private static let route = ["ROTA:", "DÜNYA > ANDROMEDA", "29 DURAK", "2190 SAAT"]
    private static let routeAt: [(Double, Double)] = [(1.00, 1.12), (1.14, 1.34), (1.36, 1.48), (1.50, 1.62)]
    /// Kalkışta pencereden geçen ışık çizgileri (her açılışta aynı)
    private static let streaks: [UzayStreak] = UzayStreak.make()

    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            scene(t)
                .opacity(t < 3.0 ? 1 : max(0, 1 - Self.ease((t - 3.0) / 0.3)))
        }
        .frame(width: UzayLayout.canvas.width, height: UzayLayout.canvas.height)
        .contentShape(Rectangle())
        .onTapGesture {
            Feedback.shared.stopAll()
            onDone()
        }
        .task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_400_000_000)
            guard !Task.isCancelled else { return }
            onDone()
        }
        .accessibilityElement()
        .accessibilityLabel("Kalkış gösterisi. Geçmek için dokun.")
        .accessibilityAddTraits(.isButton)
    }

    private static func ease(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }

    @ViewBuilder
    private func scene(_ t: Double) -> some View {
        let launch = t >= 1.8
        let tau = t - 1.8
        // 0-0,9 karanlık; 0,9-1,2 aydınlanır
        let bright: Double = t < 0.9 ? 0.2 : 0.2 + 0.8 * Self.ease((t - 0.9) / 0.3)
        let amp: Double = launch ? 5.33 * Self.ease(tau / 0.08) * exp(-tau * 1.6) + 0.67 : 0
        let dx = CGFloat(amp * sin(2 * Double.pi * 23 * t))
        let dy = CGFloat(amp * cos(2 * Double.pi * 17 * t))
        ZStack(alignment: .topLeading) {
            UzayCanvasImage(name: launch ? "UzayKokpitCalisiyor" : "UzayKokpitHazir")
            UzayWindowView(index: index)
            ForEach(0..<5, id: \.self) { k in
                if launch || t >= 1.0 + 0.14 * Double(k) {
                    UzayTabLight(index: k)
                }
            }
            if launch {
                windowFX(tau)
            } else {
                Color.black.opacity(1 - bright)
            }
            if t < 0.28 {
                crtOn(t / 0.28)
            }
            readouts(t)
            monitor(t)
        }
        .offset(x: dx, y: dy)
    }

    /// Monitör açılırken ortadan büyüyen yeşil ışık
    private func crtOn(_ k: Double) -> some View {
        let r = UzayLayout.crt
        let h: CGFloat = 2 + r.height * CGFloat(0.92 * k * k)
        let alpha: Double = 0.75 * pow(1 - k, 1.5) + 0.08
        return Rectangle()
            .fill(Color(rgb: 0xaaffaa))
            .opacity(alpha)
            .frame(width: r.width - 20, height: h)
            .position(x: r.midX, y: r.midY)
    }

    @ViewBuilder
    private func readouts(_ t: Double) -> some View {
        if t >= 1.8 {
            UzayReadout(text: "İTİŞ %100", box: UzayLayout.readLeft)
            UzayReadout(text: "KALKIŞ", box: UzayLayout.readRight)
        } else if t >= 1.05 {
            UzayReadout(text: "ROTA ÇİZİLİYOR…", box: UzayLayout.readLeft)
                .opacity(Self.ease((t - 1.05) / 0.1))
        }
    }

    @ViewBuilder
    private func monitor(_ t: Double) -> some View {
        let r = UzayLayout.crt
        if t >= 1.8 {
            Text("KALKIŞ!")
                .font(.pixel(21.33))
                .foregroundColor(UzayPal.bright)
                .uzayGlow(radius: 4.5)
                .opacity(Int((t - 1.8) * 6) % 4 != 3 ? 1 : 0.55)
                .position(x: r.midX, y: r.midY - 2.67)
        } else {
            let flick: Double = 0.88 + 0.12 * sin(t * 70)
            let bootFade: Double = t < 0.9 ? 1 : 1 - Self.ease((t - 0.9) / 0.1)
            ForEach(0..<4, id: \.self) { k in
                if t >= Self.bootAt[k].0 && bootFade > 0 {
                    line(Self.boot[k], k: k, bright: k == 0,
                         reveal: (t - Self.bootAt[k].0) / (Self.bootAt[k].1 - Self.bootAt[k].0))
                        .opacity(bootFade * flick)
                }
                if t >= Self.routeAt[k].0 {
                    line(Self.route[k], k: k, bright: k == 1,
                         reveal: (t - Self.routeAt[k].0) / (Self.routeAt[k].1 - Self.routeAt[k].0))
                }
            }
        }
    }

    /// Monitörde soldan sağa yazılan bir satır
    private func line(_ s: String, k: Int, bright: Bool, reveal: Double) -> some View {
        let r = UzayLayout.crt
        let w = r.width * 0.84
        return Text(verbatim: s)
            .font(UzayPal.vt(11.33))
            .foregroundColor(bright ? UzayPal.bright : UzayPal.text)
            .lineLimit(1)
            .uzayGlow(radius: 2)
            .fixedSize()
            .mask(alignment: .leading) {
                GeometryReader { g in
                    Rectangle().frame(width: g.size.width * CGFloat(min(1, max(0, reveal))))
                }
            }
            .frame(width: w, alignment: .leading)
            .position(x: r.minX + r.width * 0.09 + w / 2, y: r.minY + r.height * CGFloat(0.2 + 0.17 * Double(k)))
    }

    /// Kalkış: pencerede ışık çizgileri ve parlama
    private func windowFX(_ tau: Double) -> some View {
        let g = UzayLayout.glass
        let gain: Double = Self.ease(tau / 0.15) * (1 - Self.ease((tau - 0.8) / 0.4))
        let pulse: Double = 0.75 * exp(-pow((tau - 0.35) / 0.22, 2))
        let glare: Double = 0.42 * Self.ease(tau / 0.2) * (1 - Self.ease((tau - 0.6) / 0.6))
        let flash: Double = min(0.92, pulse + glare + 0.12)
        let streaks = Self.streaks
        let cx: Double = 196.67 - Double(g.minX)
        let cy: Double = 336.67 - Double(g.minY)
        return ZStack {
            Canvas { ctx, _ in
                guard gain > 0 else { return }
                ctx.blendMode = .plusLighter
                let color = Color(red: 0.92, green: 0.96, blue: 1)
                for s in streaks {
                    let r: Double = s.r0 + s.speed * tau
                    let ca: Double = cos(s.angle)
                    let sa: Double = sin(s.angle) * 0.55
                    var p = Path()
                    p.move(to: CGPoint(x: cx + ca * r, y: cy + sa * r))
                    p.addLine(to: CGPoint(x: cx + ca * (r + s.length), y: cy + sa * (r + s.length)))
                    ctx.stroke(p, with: .color(color.opacity(s.alpha * gain)), lineWidth: CGFloat(s.width))
                }
            }
            Color(red: 0.92, green: 0.96, blue: 1).opacity(flash)
        }
        .frame(width: g.width, height: g.height)
        .mask {
            Image("UzayCamMaske").resizable()
        }
        .uzayPlace(g)
        .allowsHitTesting(false)
    }
}

/// Kalkışta pencereden geçen ışık çizgisi (noktalar, saniye)
struct UzayStreak {
    let angle: Double
    let r0: Double
    let speed: Double
    let length: Double
    let width: Double
    let alpha: Double

    static func make() -> [UzayStreak] {
        var seed: UInt64 = 9
        func rnd() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 11) / Double(UInt64(1) << 53)
        }
        let widths: [Double] = [0.67, 1, 1, 1.33, 1.67]
        var out: [UzayStreak] = []
        for _ in 0..<260 {
            let angle = rnd() * 2 * Double.pi
            let r0 = 6.67 + rnd() * 73.3
            let speed = 167 + rnd() * 333
            let length = 40 + rnd() * 100
            let width = widths[min(4, Int(rnd() * 5))]
            let alpha = 0.5 + rnd() * 0.5
            out.append(UzayStreak(angle: angle, r0: r0, speed: speed, length: length, width: width, alpha: alpha))
        }
        return out
    }
}
