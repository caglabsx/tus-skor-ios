import SwiftUI

// İLK AÇILIŞ TANITIMI (1.3): uygulamayı yeni indirene bir kez, ARCADE görünümünde 4 sayfa. GEÇ ile atlanır.

@MainActor
enum Onboarding {
    private static let key = "tanitim.goruldu"

    /// Uygulama açılırken: kaydı olan (güncelleyen) kullanıcıya gösterilmez
    static func prepare(engine: StopwatchEngine) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: key) else { return }
        let d = engine.data
        if !d.sessions.isEmpty || d.run != nil || !(d.groups ?? []).isEmpty {
            defaults.set(true, forKey: key)
        }
    }

    static var pending: Bool {
        !UserDefaults.standard.bool(forKey: key)
    }

    static func done() {
        UserDefaults.standard.set(true, forKey: key)
    }

    struct Page {
        let sprite: Sprite
        let title: String
        let text: String
    }

    static let pages: [Page] = [
        Page(sprite: .icClock, title: "KRONOMETRE",
             text: "START'a bas, çalış. Mola verince süre durur, mola sayacı işler. STOP ile günü kaydedersin. "
                + "Kronometre kilit ekranında da görünür."),
        Page(sprite: .icCal, title: "TAKVİM VE ROZETLER",
             text: "Her günün rengi ne kadar çalıştığını gösterir. Notlar yazabilir, izin günü işaretleyebilirsin. "
                + "Çalıştıkça bronzdan elmasa rozetler kazanırsın."),
        Page(sprite: .icTrophy, title: "PUAN VE DÜKKAN",
             text: "Çalıştıkça puan kazanırsın; günde ne kadar çok çalışırsan saat başı o kadar çok puan. "
                + "Puanlarla REKOR sekmesindeki dükkândan yeni temalar ve profil eşyaları alırsın."),
        Page(sprite: .icGrup, title: "GRUPLAR",
             text: "Arkadaşlarınla grup kur, gün gün ve hafta hafta yarışın. Her pazartesi geçen haftanın sonuçları "
                + "gelir. Sınav tarihini Ayarlar'dan seçmeyi unutma!"),
    ]
}

struct OnboardingView: View {
    let onDone: () -> Void
    @State var page = 0

    var body: some View {
        let p = Onboarding.pages[page]
        let last = page == Onboarding.pages.count - 1
        ZStack {
            Color.black.ignoresSafeArea()
            StarField()
            VStack(spacing: 22) {
                HStack {
                    Spacer()
                    Button("GEÇ") {
                        Onboarding.done()
                        onDone()
                    }
                    .font(.pixel(9))
                    .foregroundColor(Pal.grey)
                    .frame(height: 44)
                    .padding(.horizontal, 8)
                    .accessibilityLabel("Tanıtımı geç")
                }
                Spacer(minLength: 0)
                ShadowText(text: "CHRONIE", size: 22, color: Pal.yellow, shadow: Pal.red, offset: 3)
                PixelArt(sprite: p.sprite, unit: 10, tint: Pal.cyan)
                    .frame(height: 110)
                    .accessibilityHidden(true)
                ShadowText(text: p.title, size: 13, color: .white, shadow: Pal.red, offset: 2)
                Text(verbatim: p.text)
                    .font(.custom("VT323-Regular", fixedSize: 24))
                    .foregroundColor(Color(rgb: 0xd0d0e8))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
                HStack(spacing: 10) {
                    ForEach(0..<Onboarding.pages.count, id: \.self) { i in
                        Rectangle()
                            .fill(i == page ? Pal.yellow : Pal.boxLine)
                            .frame(width: 10, height: 10)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Sayfa \(page + 1) / \(Onboarding.pages.count)")
                Spacer(minLength: 0)
                Button(last ? "BAŞLA" : "İLERİ") {
                    Feedback.shared.tap()
                    if last {
                        Onboarding.done()
                        onDone()
                    } else {
                        withAnimation(.easeOut(duration: 0.15)) {
                            page += 1
                        }
                    }
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .padding(.bottom, 16)
            }
            .padding(.horizontal, 20)
        }
        .preferredColorScheme(.dark)
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width < -40, page < Onboarding.pages.count - 1 {
                page += 1
            } else if v.translation.width > 40, page > 0 {
                page -= 1
            }
        })
    }
}
