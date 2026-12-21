import ActivityKit
import AppIntents
import SwiftUI
import UIKit
import WidgetKit

// UZAY: kilit ekranı ve Dynamic Island. Gemini'nin metal paneli: yeşil monitörde durum, 7 parçalı süre ve
// sıradaki durağa kalan süre; sağda büyük düğme (çalışırken yeşil duraklat, moladayken turuncu devam).
// Dynamic Island'da gemi (moladayken alevsiz). Resimler: tools/make_uzay_live.py, rakamlar: tools/make_seg_font.py

/// Saat biçimleri her dilde ":" ile ve Latin rakamlarla yazılsın.
private let uzayClockLocale = Locale(identifier: "en_US_POSIX")

/// Kilit ekranındaki UZAY renkleri, yazı tipleri ve panelin ölçüleri
enum UzayLive {
    static let bright = Color(rgb: 0x96ff96)
    static let text = Color(rgb: 0x70e17a)
    static let digit = Color(rgb: 0x8cff8c)
    static let digitPaused = Color(rgb: 0x6ed778)
    static let ghost = Color(rgb: 0x1c4624)
    static let glow = Color(rgb: 0x3cdc5a)
    static let amber = Color(rgb: 0xffce6e)
    static let amberGlow = Color(rgb: 0xffa028)

    /// Panel resminin kaynak boyu (piksel); aşağıdaki yerler bu ölçüde
    static let panelW: CGFloat = 2576
    static let panelH: CGFloat = 1104
    /// Monitördeki yazıların ortası (x) ve satırları (y)
    static let screenX: CGFloat = 830
    static let statusY: CGFloat = 315
    static let clockY: CGFloat = 555
    static let goalY: CGFloat = 800
    /// Düğmenin kutusu (tools/make_uzay_live.py'deki DUGME ile aynı)
    static let button = CGRect(x: 1830, y: 300, width: 490, height: 500)
    /// Dynamic Island açılınca panelin eni (boyu 115 nokta; açılmış hâl en çok 160 nokta)
    static let islandPanelWidth: CGFloat = 268

    static func vt(_ size: CGFloat) -> Font {
        .custom("VT323-Regular", fixedSize: size)
    }

    /// 7 parçalı rakamlar: rakam yazı boyu kadar yüksek; rakam 0,6737, iki nokta 0,2821 yazı boyu geniş
    static func seg(_ size: CGFloat) -> Font {
        .custom("ChronieSeg-Regular", fixedSize: size)
    }

    static func clockWidth(digits: Int, colons: Int, size: CGFloat) -> CGFloat {
        (CGFloat(digits) * 0.6737 + CGFloat(colons) * 0.2821) * size
    }

    /// Moladaki süre: "1:12:40"
    static func hms(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return "\(s / 3600):" + String(format: "%02d:%02d", (s % 3600) / 60, s % 60)
    }

    /// Moladayken kalan süre, sistemin geri sayımıyla aynı biçimde: "18:59:59", bir saatten azsa "59:59"
    static func countdown(_ seconds: Int) -> String {
        let s = max(0, seconds)
        if s >= 3600 {
            return "\(s / 3600):" + String(format: "%02d:%02d", (s % 3600) / 60, s % 60)
        }
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
}

extension View {
    /// Fosfor parıltısı (uygulamadaki uzayGlow)
    func uzayLiveGlow(_ color: Color, radius: CGFloat) -> some View {
        shadow(color: color.opacity(0.85), radius: radius)
            .shadow(color: color.opacity(0.5), radius: radius * 2.2)
    }
}

// MARK: Kilit ekranı

/// Kilit ekranı: panel kartın enini doldurur. Kart panelden genişse (büyük iPhone'lar) monitörle düğme arasındaki
/// metal şerit uzar; eskiden panel ortada kalır, sağında siyah boşluk görünürdü.
struct UzayLockCard: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        Color.clear
            .aspectRatio(UzayLive.panelW / UzayLive.panelH, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: 156)
            .overlay {
                GeometryReader { g in
                    UzayWidePanel(state: state, size: g.size)
                }
            }
    }
}

/// Kartın enine göre uzayan panel
struct UzayWidePanel: View {
    let state: ChronieAttributes.ContentState
    let size: CGSize

    /// Uzayan şerit: monitörün yanındaki dikişle düğmenin çerçevesi arası (resmin eninin oranı)
    static let stripFrom: CGFloat = 0.641
    static let stripTo: CGFloat = 0.668

    var body: some View {
        let aspect = UzayLive.panelW / UzayLive.panelH
        let h = min(size.height, size.width / aspect)
        let natural = h * aspect
        let extra = max(0, size.width - natural)
        ZStack(alignment: .topLeading) {
            if extra < 1 {
                Image("UzayPanel")
                    .resizable()
                    .frame(width: natural, height: h)
            } else {
                HStack(spacing: 0) {
                    part(0, Self.stripFrom, width: natural * Self.stripFrom, height: h)
                    part(Self.stripFrom, Self.stripTo, width: natural * (Self.stripTo - Self.stripFrom) + extra, height: h)
                    part(Self.stripTo, 1, width: natural * (1 - Self.stripTo), height: h)
                }
            }
            UzayPanelFace(state: state, width: natural, extra: extra)
        }
        .frame(width: natural + extra, height: h, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .frame(width: size.width, height: size.height)
    }

    /// Resmin a ile b oranları arasındaki dikey parçası, verilen ene çekilmiş
    @ViewBuilder
    private func part(_ a: CGFloat, _ b: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        if let cg = UIImage(named: "UzayPanel")?.cgImage {
            let w = CGFloat(cg.width)
            let x0 = (a * w).rounded()
            let x1 = (b * w).rounded()
            if let piece = cg.cropping(to: CGRect(x: x0, y: 0, width: max(1, x1 - x0), height: CGFloat(cg.height))) {
                Image(decorative: piece, scale: 1)
                    .resizable()
                    .frame(width: width, height: height)
            }
        }
    }
}

/// Panel: resim ve üstündeki yazılar, düğme
struct UzayPanelView: View {
    let state: ChronieAttributes.ContentState

    var body: some View {
        Image("UzayPanel")
            .resizable()
            .aspectRatio(UzayLive.panelW / UzayLive.panelH, contentMode: .fit)
            .overlay {
                GeometryReader { g in
                    UzayPanelFace(state: state, width: g.size.width)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Monitördeki yazılar ve düğme; `width` panelin eni (nokta), `extra` uzayan şeridin fazlası (düğme sağa kayar)
struct UzayPanelFace: View {
    let state: ChronieAttributes.ContentState
    let width: CGFloat
    var extra: CGFloat = 0

    var body: some View {
        let k = width / UzayLive.panelW
        let cx = UzayLive.screenX * k
        let b = UzayLive.button
        ZStack(alignment: .topLeading) {
            Text(verbatim: state.running ? "MOTOR ÇALIŞIYOR" : "MOLADA")
                .font(.pixel(62 * k))
                .foregroundColor(state.running ? UzayLive.bright : UzayLive.amber)
                .lineLimit(1)
                .fixedSize()
                .uzayLiveGlow(state.running ? UzayLive.glow : UzayLive.amberGlow, radius: 2.2 * k * 6)
                .position(x: cx, y: UzayLive.statusY * k)
            UzaySegClock(state: state, size: 800 * k / 4.6063)
                .position(x: cx, y: UzayLive.clockY * k)
            UzayGoalLine(state: state, size: 76 * k)
                .frame(width: 980 * k)
                .position(x: cx, y: UzayLive.goalY * k)
            // Düz düğme: her zaman gerçek durumu gösterir ve gördüğün komutu gönderir (ARCADE'deki gibi).
            Button(intent: ToggleTimerIntent(value: !state.running)) {
                Image(state.running ? "UzayDugmeCalisiyor" : "UzayDugmeMolada")
                    .resizable()
                    .frame(width: b.width * k, height: b.height * k)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(x: b.midX * k + extra, y: b.midY * k)
            .accessibilityLabel(state.running ? "Duraklat" : "Devam et")
        }
        .frame(width: width + extra, height: UzayLive.panelH * k)
    }
}

/// 7 parçalı süre (00:12:40); arkada sönük 8'ler. Çalışırken sistem saatiyle kendi kendine ilerler.
struct UzaySegClock: View {
    let state: ChronieAttributes.ContentState
    let size: CGFloat

    var body: some View {
        // Yazı tipinin gerçek genişliği hesaptan bir tık fazla; dar kutuda "00:00:…" diye kesiliyordu.
        let w = UzayLive.clockWidth(digits: 6, colons: 2, size: size) * 1.06
        let spoken: String = state.running ? "Çalışılan süre" : "Molada, çalışılan süre " + UzayLive.hms(state.elapsed)
        ZStack(alignment: .trailing) {
            Text(verbatim: "88:88:88")
                .font(UzayLive.seg(size))
                .foregroundColor(UzayLive.ghost)
                .fixedSize()
            LiveClockText(state: state, font: UzayLive.seg(size))
                .foregroundColor(state.running ? UzayLive.digit : UzayLive.digitPaused)
                .multilineTextAlignment(.trailing)
                .minimumScaleFactor(0.8)
                .uzayLiveGlow(UzayLive.glow, radius: size * 0.06)
        }
        .lineLimit(1)
        .frame(width: w, height: size, alignment: .trailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

/// Monitörün alt satırı: sıradaki durağa kalan süre. Çalışırken geri sayar, moladayken durur.
struct UzayGoalLine: View {
    let state: ChronieAttributes.ContentState
    let size: CGFloat

    var body: some View {
        line
            .font(UzayLive.vt(size))
            .foregroundColor(UzayLive.text)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .uzayLiveGlow(UzayLive.glow, radius: size * 0.1)
    }

    private var line: Text {
        guard let target = state.target, let remaining = state.remaining else {
            return Text(verbatim: state.theme == "uzay" ? "ANDROMEDA'DASIN" : "")
        }
        if state.running {
            let arrival = state.timerStart.addingTimeInterval(Double(state.elapsed + remaining))
            return Text(verbatim: target + " ") + Text(timerInterval: state.timerStart...arrival, countsDown: true)
        }
        return Text(verbatim: "\(target) \(UzayLive.countdown(remaining))")
    }
}

// MARK: Dynamic Island

/// Gemi: çalışırken alevli, moladayken alevsiz. `small`: küçük hâl ve en küçük hâl için (36 nokta)
struct UzayShip: View {
    let running: Bool
    var small = false

    var body: some View {
        let name = (small ? "UzayGemiKucuk" : "UzayGemi") + (running ? "" : "Sonuk")
        Image(name)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .accessibilityLabel(running ? "Çalışıyor" : "Molada")
    }
}

/// Dynamic Island'ın sağı: diğer temalardaki gibi yalnızca saat ve dakika, 7 parçalı rakamlarla (0:47).
/// 10 saati geçince "10:12" sığsın diye rakamlar küçülür. iOS 17'de sistemin sayacı saniyeyi de yazar.
struct UzayCompactClock: View {
    let state: ChronieAttributes.ContentState
    /// 10 saat ve üstü (ya da canlı etkinlik o ana vardığı için "eskimiş" sayıldı)
    let small: Bool

    var body: some View {
        let size: CGFloat = small ? 17 : 20
        Group {
            if state.running {
                if #available(iOS 18.0, *) {
                    Text(.durationOffset(to: state.timerStart),
                         format: Duration.TimeFormatStyle(pattern: .hourMinute(padHourToLength: 1, roundSeconds: .down),
                                                          locale: uzayClockLocale))
                        .font(UzayLive.seg(size))
                } else {
                    Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
                        .font(UzayLive.seg(small ? 11.3 : 13))
                }
            } else {
                Text(verbatim: TimeText.hmShort(state.elapsed))
                    .font(UzayLive.seg(size))
            }
        }
        .foregroundColor(state.running ? UzayLive.digit : UzayLive.digitPaused)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(width: 52, alignment: .trailing)
    }
}

extension ChronieLiveActivity {
    /// UZAY: küçükken gemi ve süre; basılı tutunca gemi, REKOR ve kilit ekranındaki panel (düğmesiyle)
    static func uzayIsland(_ context: ActivityViewContext<ChronieAttributes>) -> DynamicIsland {
        let state = context.state
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                UzayShip(running: state.running)
                    .frame(width: 46)
                    .padding(.leading, 6)
            }
            DynamicIslandExpandedRegion(.trailing) {
                Text(verbatim: "REKOR > " + TimeText.hm(state.record ?? 0))
                    .font(UzayLive.vt(15))
                    .foregroundColor(UzayLive.text)
                    .lineLimit(1)
                    .fixedSize()
                    .uzayLiveGlow(UzayLive.glow, radius: 1.5)
                    .padding(.trailing, 6)
            }
            DynamicIslandExpandedRegion(.bottom) {
                // Sabit boy: esnek kalınca üst köşelerdeki gemi ve REKOR yeri kapıp paneli küçültüyordu
                UzayPanelView(state: state)
                    .frame(width: UzayLive.islandPanelWidth,
                           height: UzayLive.islandPanelWidth * UzayLive.panelH / UzayLive.panelW)
            }
        } compactLeading: {
            UzayShip(running: state.running, small: true)
                .frame(width: 36)
        } compactTrailing: {
            UzayCompactClock(state: state, small: context.isStale || state.elapsed >= 36_000)
        } minimal: {
            UzayShip(running: state.running, small: true)
                .frame(width: 26)
        }
        .keylineTint(UzayLive.text)
    }
}
