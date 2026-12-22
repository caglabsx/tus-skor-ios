import SwiftUI

// KAZANILAN UNVANLAR (1.4): REKORTMEN, 1000 SAAT KULÜBÜ, HEDEF MAKİNESİ, TAKIM KAPTANI, TUR USTASI, ELMAS.
// Kazanılanlar telefonda bir listede tutulur (seçim kontrolü her yerden okunabilsin diye) ve uygulama açılınca,
// unvan sayfası açılınca ve gruplara yazmadan önce yeniden hesaplanır.

enum EarnedTitles {
    private static let cacheKey = "unvan.kazanilan"

    static func isEarnedKey(_ key: String?) -> Bool {
        key?.hasPrefix("k-") ?? false
    }

    /// Son hesaplanan kazanılmış unvanlar
    static var cached: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: cacheKey) ?? [])
    }

    /// Koşulları yeniden hesaplar ve saklar
    @MainActor
    @discardableResult
    static func refresh() -> Set<String> {
        let engine = StopwatchEngine.shared
        let s = engine.snapshot(at: Date())
        var got = Set<String>()
        if (s.totals.values.max() ?? 0) >= 10 * 3600 {
            got.insert("k-rekortmen")
        }
        if s.totals.values.reduce(0, +) >= 1000 * 3600 {
            got.insert("k-bin-saat")
        }
        if DailyGoal.summary(s)?.badgeHitDays[30] != nil {
            got.insert("k-hedef-makinesi")
        }
        if TeamGoal.achievedWeeks(s.data).count >= 5 {
            got.insert("k-takim-kaptani")
        }
        if CourseBook.courses(s.data).count >= 2 && CourseBook.fullRounds(s.data) >= 1 {
            got.insert("k-tur-ustasi")
        }
        let book = BadgeBook(s)
        if book.sections.flatMap({ $0.items }).contains(where: { $0.earned != nil && $0.def.tier == .elmas }) {
            got.insert("k-elmas")
        }
        UserDefaults.standard.set(Array(got).sorted(), forKey: cacheKey)
        return got
    }
}

/// ARCADE: dükkândaki UNVANLAR sayfasının altında KAZANILAN UNVANLAR
struct EarnedTitlesBox: View {
    let onChange: () -> Void
    @State var earned: Set<String> = EarnedTitles.cached

    var body: some View {
        let selected = ShopChoice.currentKey("unvan")
        VStack(spacing: 10) {
            VStack(spacing: 6) {
                ShadowText(text: "KAZANILAN UNVANLAR", size: 12, color: Pal.yellow, shadow: Pal.red, offset: 2)
                Text("SATIN ALINMAZ · BAŞARIYLA AÇILIR")
                    .font(.pixel(7))
                    .foregroundColor(Pal.cyan)
            }
            .padding(.top, 10)
            ForEach(ShopItems.earnedTitles, id: \.key) { t in
                let on = earned.contains(t.key)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        if on {
                            TitleTag(key: t.key)
                        } else {
                            HStack(spacing: 6) {
                                PixelArt(sprite: Sprite.shopArcade["lock"] ?? .chevron, unit: 1, tint: Pal.grey)
                                Text(verbatim: t.name)
                                    .font(.pixel(8))
                                    .foregroundColor(Pal.grey)
                            }
                        }
                        Text(verbatim: t.info)
                            .font(.custom("VT323-Regular", fixedSize: 19))
                            .foregroundColor(Color(rgb: 0xb8b8d0))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if selected == t.key {
                        Text("SEÇİLİ")
                            .font(.pixel(8))
                            .foregroundColor(Pal.green)
                    } else if on {
                        Button("KULLAN") {
                            UserDefaults.standard.set("unvan." + t.key, forKey: ShopChoice.key("unvan"))
                            Feedback.shared.tap()
                            Task { @MainActor in
                                await GroupSync.shared.pushMine()
                            }
                            onChange()
                        }
                        .buttonStyle(PillButtonStyle(kind: .primary))
                        .fixedSize()
                    }
                }
                .frame(maxWidth: .infinity)
                .pixelBox(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10),
                          line: selected == t.key ? Pal.yellow : Pal.boxLine)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(t.osName). \(on ? "Kazanıldı" : "Kilitli"). \(t.info)")
            }
        }
        .onAppear {
            earned = EarnedTitles.refresh()
        }
    }
}
