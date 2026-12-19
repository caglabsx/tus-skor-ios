import SwiftUI

// SABAH HATIRLATMASI pencereleri: bir kez sorulan izin penceresi ve iPhone'da bildirimler kapalıysa
// iPhone Ayarları'na götüren pencere (ARCADE, CHRONIE OS ve UZAY).

enum ReminderText {
    static let ask = "Bir gün her zamankinin yarısından az çalışırsan ertesi sabah 09:00'da hatırlatayım mı?"
    static let later = "Sonra Ayarlar'dan değiştirebilirsin."
    static let blocked = "Chronie'nin bildirimleri iPhone ayarlarında kapalı. "
        + "Açmak için: Ayarlar > Chronie > Bildirimler > Bildirimlere İzin Ver."
    /// TestFlight denemesinden sonraki pencere
    static let testSent = "5 saniye içinde örnek bir hatırlatma gelecek. Telefonu kilitlersen kilit ekranında da görürsün."

    /// EVET: pencere kapanır, iPhone'un kendi izin sorusu çıkar
    @MainActor
    static func accept() {
        Task { @MainActor in
            await MorningReminder.shared.requestPermission()
        }
    }
}

// MARK: ARCADE

struct ReminderAskDialog: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: "SABAH HATIRLATMASI", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            HelpText(text: ReminderText.ask + "\n\n" + ReminderText.later)
            HStack(spacing: 12) {
                Button("HAYIR") {
                    MorningReminder.shared.decline()
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("EVET") {
                    onClose()
                    ReminderText.accept()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}

struct ReminderBlockedDialog: View {
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: "BİLDİRİMLER KAPALI", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            HelpText(text: ReminderText.blocked)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("AYARLARI AÇ") {
                    if let url = MorningReminder.settingsURL {
                        openURL(url)
                    }
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }
}

// MARK: CHRONIE OS

struct OSReminderAskDialog: View {
    let onClose: () -> Void

    var body: some View {
        OSDialogWindow(title: "SABAH HATIRLATMASI") {
            VStack(alignment: .leading, spacing: 12) {
                OSDialogMessage(icon: .osQuestion, lines: [(ReminderText.ask, OSPal.ink), (ReminderText.later, OSPal.label)])
                OSDialogButtons(items: [
                    .init(title: "Hayır", action: {
                        MorningReminder.shared.decline()
                        onClose()
                    }),
                    .init(title: "Evet", isDefault: true, action: {
                        onClose()
                        ReminderText.accept()
                    }),
                ])
            }
        }
    }
}

struct OSReminderBlockedDialog: View {
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        OSDialogWindow(title: "BİLDİRİMLER KAPALI", onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                OSDialogMessage(icon: .osWarn, lines: [(ReminderText.blocked, OSPal.ink)])
                OSDialogButtons(items: [
                    .init(title: "Vazgeç", action: onClose),
                    .init(title: "Ayarları aç", isDefault: true, action: {
                        if let url = MorningReminder.settingsURL {
                            openURL(url)
                        }
                        onClose()
                    }),
                ])
            }
        }
    }
}

// MARK: UZAY

struct UzayReminderAskDialog: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            UzayDialogTitle(text: "SABAH HATIRLATMASI")
            UzayHelp(text: ReminderText.ask, color: UzayPal.text, size: 12, center: true)
            UzayHelp(text: ReminderText.later, size: 10.67, center: true)
            UzayDialogButtons(cancel: "HAYIR", confirm: "EVET", onCancel: {
                MorningReminder.shared.decline()
                onClose()
            }, onConfirm: {
                onClose()
                ReminderText.accept()
            })
            .padding(.top, 4)
        }
    }
}

struct UzayReminderBlockedDialog: View {
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 12) {
            UzayDialogTitle(text: "BİLDİRİMLER KAPALI")
            UzayHelp(text: ReminderText.blocked, color: UzayPal.text, size: 12, center: true)
            UzayDialogButtons(cancel: "VAZGEÇ", confirm: "AYARLARI AÇ", onCancel: onClose, onConfirm: {
                if let url = MorningReminder.settingsURL {
                    openURL(url)
                }
                onClose()
            })
            .padding(.top, 4)
        }
    }
}
