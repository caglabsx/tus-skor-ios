import SwiftUI
import UniformTypeIdentifiers

/// CHRONIE OS ana ekranı: CHRONIE.EXE penceresi.
/// Menüler (Dosya, Görünüm, Yardım), büyük süre, Çevrimiçi arkadaşlar, Rekor, düğmeler ve durum çubuğu.
struct OSStopwatchWindow: View {
    @EnvironmentObject var engine: StopwatchEngine
    @EnvironmentObject var groups: GroupSync
    let onOpen: (AppTab) -> Void
    let onDialog: (AppDialog) -> Void

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.arcade.rawValue
    @AppStorage(SettingsKey.sound) private var soundOn = true
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @Environment(\.openURL) private var openURL

    @State private var openMenu: OSMenu?
    @State private var exporting = false
    @State private var importing = false
    @State private var document: BackupDocument?

    init(onOpen: @escaping (AppTab) -> Void, onDialog: @escaping (AppDialog) -> Void) {
        self.onOpen = onOpen
        self.onDialog = onDialog
    }

    var body: some View {
        OSWindow(title: "CHRONIE.EXE") {
            GeometryReader { geo in
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    content(now: context.date, height: geo.size.height)
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
        }
        .overlayPreferenceValue(OSMenuBoundsKey.self) { anchors in
            GeometryReader { proxy in
                if let menu = openMenu, let anchor = anchors[menu] {
                    let r = proxy[anchor]
                    let x = max(4, min(r.minX - 3, proxy.size.width - OSDropdown.width - 6))
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                openMenu = nil
                            }
                            .accessibilityLabel("Menüyü kapat")
                        OSDropdown(items: items(menu)) { item in
                            openMenu = nil
                            item.action()
                        }
                        .offset(x: x, y: r.maxY)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                }
            }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: "Chronie-Yedek-\(DayKey.key(Date()))") { result in
            if case .success = result {
                engine.markBackup()
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .plainText]) { result in
            if case .success(let url) = result {
                do {
                    onDialog(.restore(try Backup.read(url)))
                } catch {
                    onDialog(.notice("YEDEK OKUNAMADI", "Bu dosya bir Chronie yedeği değil ya da bozulmuş."))
                }
            }
        }
        .task { @MainActor in
            // Ana pencere açıkken arkadaşların durumu dakikada bir yenilenir
            // (uygulamaya dönünce zaten yenileniyor; çalışanların süresi arada telefonda sayılır)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                if Task.isCancelled {
                    break
                }
                if !groups.memberships.isEmpty {
                    await groups.refreshAll()
                }
            }
        }
    }

    /// Ekranın boyuna göre süre panelinin yüksekliği ve listede görünen satır sayısı.
    /// Büyük telefonlarda 5 satır ve 172 noktalık panel; küçük ekranlarda ikisi de biraz küçülür.
    private func fit(_ height: CGFloat) -> (panel: CGFloat, rows: Int) {
        let fixed: CGFloat = 36 + 2 + 14 + OSOnlineBox.chrome + 12 + 38 + 12 + 64 + 18 + 32
        let room = height - fixed
        let rows = min(5, max(2, Int((room - 130) / OSOnlineBox.rowHeight)))
        let panel = max(110, min(172, room - CGFloat(rows) * OSOnlineBox.rowHeight))
        return (panel, rows)
    }

    private func content(now: Date, height: CGFloat) -> some View {
        let phase = engine.phase
        let size = fit(height)
        return VStack(spacing: 0) {
            menuBar
            timePanel(engine.activeSeconds(at: now), height: size.panel)
            OSOnlineBox(entries: OSOnline.entries(groups: groups, engine: engine, now: now),
                        hasGroup: !groups.memberships.isEmpty,
                        offline: groups.offline,
                        rows: size.rows) {
                onOpen(.grup)
            }
            .padding(.horizontal, 4)
            .padding(.top, 14)
            infoRow(icon: .osTrophy, title: "Rekor", value: OSDuration.text(engine.hiScore(at: now))) {
                onOpen(.rekor)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            Spacer(minLength: 12)
            controls(phase)
                .padding(.horizontal, 8)
                .padding(.bottom, 18)
            statusBar(phase, now: now)
        }
    }

    // MARK: Menüler

    private var menuBar: some View {
        HStack(spacing: 2) {
            menuTitle(.dosya, "Dosya")
            menuTitle(.gorunum, "Görünüm")
            menuTitle(.yardim, "Yardım")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 2)
    }

    private func menuTitle(_ menu: OSMenu, _ title: String) -> some View {
        let open = openMenu == menu
        return Button {
            openMenu = open ? nil : menu
            Feedback.shared.tap()
        } label: {
            (Text(verbatim: String(title.prefix(1))).underline() + Text(verbatim: String(title.dropFirst())))
                .font(OSPal.text(24))
                .foregroundColor(open ? OSPal.light : OSPal.ink)
                .padding(.horizontal, 8)
                .frame(height: 32)
                .background(open ? OSPal.navy : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .anchorPreference(key: OSMenuBoundsKey.self, value: .bounds) { [menu: $0] }
        .accessibilityLabel(title + " menüsü")
    }

    private var aboutText: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "Sürüm \(v) (\(b)). TUS'a hazırlananlar için çalışma kronometresi. Chronie OS teması deneme aşamasında."
    }

    private func items(_ menu: OSMenu) -> [OSMenuItem] {
        switch menu {
        case .dosya:
            return [
                OSMenuItem(title: "Yedek Al…") {
                    document = BackupDocument(data: engine.data)
                    exporting = true
                },
                OSMenuItem(title: "Yedekten Yükle…") {
                    importing = true
                },
                OSMenuItem(title: "Tüm Kayıtları Sil…", danger: true, separatorBefore: true) {
                    onDialog(.resetAll)
                },
            ]
        case .gorunum:
            return [
                OSMenuItem(title: "Arcade", checked: themeRaw == AppTheme.arcade.rawValue) {
                    themeRaw = AppTheme.arcade.rawValue
                },
                OSMenuItem(title: "Chronie OS", checked: themeRaw == AppTheme.os.rawValue) {
                    themeRaw = AppTheme.os.rawValue
                },
                OSMenuItem(title: "Ses", checked: soundOn, separatorBefore: true) {
                    soundOn.toggle()
                    if soundOn {
                        Feedback.shared.play(.baslat)
                    }
                },
                OSMenuItem(title: "Titreşim", checked: hapticsOn) {
                    hapticsOn.toggle()
                    if hapticsOn {
                        Feedback.shared.tap()
                    }
                },
            ]
        case .yardim:
            return [
                OSMenuItem(title: "Hakkında…") {
                    onDialog(.notice("CHRONIE", aboutText))
                },
                OSMenuItem(title: "Destek Sayfası", separatorBefore: true) {
                    openURL(AppLinks.support)
                },
                OSMenuItem(title: "Gizlilik Politikası") {
                    openURL(AppLinks.privacy)
                },
                OSMenuItem(title: "Bize Yaz") {
                    openURL(AppLinks.mail)
                },
            ]
        }
    }

    // MARK: Süre

    private func timePanel(_ seconds: Int, height: CGFloat) -> some View {
        let text = TimeText.hms(seconds)
        let sprite = OSDigits.sprite(text)
        return GeometryReader { geo in
            let unit = max(3, min(8, floor((geo.size.width - 28) / CGFloat(sprite.w))))
            ZStack(alignment: .topLeading) {
                PixelArt(sprite: sprite, unit: unit)
                    .padding(.top, 10)
                    .frame(width: geo.size.width, height: geo.size.height)
                Text(verbatim: "SÜRE")
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.inkDim)
                    .padding(.leading, 8)
                    .padding(.top, 4)
            }
        }
        .frame(height: height)
        .background(OSPal.paper)
        .osSunken()
        .padding(.horizontal, 4)
        .padding(.top, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Süre \(text)")
    }

    private func infoRow(icon: Sprite, title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                PixelArt(sprite: icon, unit: 2)
                Text(verbatim: title)
                OSDots()
                    .padding(.top, 12)
                Text(verbatim: value)
            }
            .font(OSPal.text(29))
            .foregroundColor(OSPal.ink)
            .frame(height: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) \(value)")
    }

    // MARK: Düğmeler

    private func controls(_ phase: TimerPhase) -> some View {
        HStack(spacing: 12) {
            switch phase {
            case .running:
                osButton(icon: .osPause, title: "Duraklat", isDefault: true) {
                    engine.pause()
                    Feedback.shared.fire(.pause)
                }
            case .paused:
                osButton(icon: .osPlay, title: "Devam", isDefault: true) {
                    engine.start()
                    Feedback.shared.fire(.start)
                }
            case .idle:
                osButton(icon: .osPlay, title: "Başlat", isDefault: true) {
                    engine.start()
                    Feedback.shared.fire(.start)
                }
            }
            osButton(icon: phase == .idle ? .osStopDim : .osStop, title: "Bitir", isDefault: false) {
                engine.stop()
                Feedback.shared.fire(.stop)
            }
            .disabled(phase == .idle)
        }
        .frame(height: 64)
    }

    private func osButton(icon: Sprite, title: String, isDefault: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                PixelArt(sprite: icon, unit: 2)
                Text(verbatim: title)
                    .font(OSPal.text(31))
                    .padding(.horizontal, isDefault ? 4 : 0)
                    .overlay {
                        if isDefault {
                            Rectangle()
                                .stroke(OSPal.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1]))
                        }
                    }
            }
        }
        .buttonStyle(OSButtonStyle(isDefault: isDefault))
        .accessibilityLabel(title)
    }

    // MARK: Durum çubuğu

    private func statusBar(_ phase: TimerPhase, now: Date) -> some View {
        HStack(spacing: 3) {
            HStack(spacing: 8) {
                PixelArt(sprite: statusIcon(phase, now: now), unit: 2)
                Text(verbatim: statusText(phase))
            }
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 32)
            .osSunken()
            Text(verbatim: OSDate.today(now))
                .padding(.horizontal, 9)
                .frame(height: 32)
                .osSunken()
        }
        .font(OSPal.text(23))
        .foregroundColor(OSPal.ink)
        .accessibilityElement(children: .combine)
    }

    private func statusIcon(_ phase: TimerPhase, now: Date) -> Sprite {
        switch phase {
        case .running:
            return Int(now.timeIntervalSince1970) % 2 == 0 ? .osHourA : .osHourB
        case .paused:
            return .osCup
        case .idle:
            return .osClock
        }
    }

    private func statusText(_ phase: TimerPhase) -> String {
        switch phase {
        case .running: return "Çalışıyor…"
        case .paused: return "Molada"
        case .idle: return "Hazır"
        }
    }
}
