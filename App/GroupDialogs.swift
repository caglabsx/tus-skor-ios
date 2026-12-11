import SwiftUI

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespaces)
    }
}

/// Düzenlenen grup alanı
enum GroupField {
    case groupName, player
}

/// Grup onay pencereleri
enum GroupConfirm {
    case leave(String)
    case delete(String)
    /// grup, üyenin kaydı, oyuncu adı
    case kick(String, String, String)
    /// Kurucu ENGELLE: çıkarır ve davet bağlantısıyla da geri dönemez (grup, üyenin kaydı, oyuncu adı)
    case ban(String, String, String)

    var groupID: String {
        switch self {
        case .leave(let g), .delete(let g):
            return g
        case .kick(let g, _, _), .ban(let g, _, _):
            return g
        }
    }

    var id: String {
        switch self {
        case .leave(let g): return "leave-" + g
        case .delete(let g): return "delete-" + g
        case .kick(let g, let m, _): return "kick-\(g)-\(m)"
        case .ban(let g, let m, _): return "ban-\(g)-\(m)"
        }
    }
}

enum GroupDialogs {
    /// iCloud yoksa iCLOUD GEREKLİ, değilse hata penceresi
    static func errorDialog(_ e: GroupError) -> AppDialog {
        e == .noAccount ? .icloud : .notice(e.title, e.message)
    }
}

/// Piksel yazı alanı: büyük harf, sınırlı uzunluk
struct PixelField: View {
    let label: String
    @Binding var text: String
    let maxLength: Int
    var autofocus: Bool = false
    var onSubmit: () -> Void = {}
    @FocusState var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: label)
                .font(.pixel(8))
                .foregroundColor(Pal.red)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(.pixel(10))
                .foregroundColor(.white)
                .tint(Pal.yellow)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($focused)
                .onSubmit(onSubmit)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color.black)
                .overlay(Rectangle().strokeBorder(focused ? Pal.yellow : Pal.boxLine, lineWidth: 2))
                .accessibilityLabel(label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: text) { _, newValue in
            let clean = PixelField.clean(newValue, max: maxLength)
            if clean != newValue {
                text = clean
            }
        }
        .task { @MainActor in
            if autofocus {
                try? await Task.sleep(nanoseconds: 350_000_000)
                focused = true
            }
        }
    }

    /// Büyük harf (Türkçe), yalnızca harf, rakam ve birkaç işaret
    static func clean(_ value: String, max: Int) -> String {
        let up = value.uppercased(with: Locale(identifier: "tr_TR"))
        let allowed = up.filter { $0.isLetter || $0.isNumber || " .-'!?".contains($0) }
        return String(allowed.prefix(max))
    }
}

/// GRUP KUR
struct GroupCreateDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var name = ""
    @State var player = ""
    @State var busy = false
    @State var rulesOK = GroupRules.accepted
    @State var badName = false

    var body: some View {
        let ready = !name.trimmed.isEmpty && !player.trimmed.isEmpty && !busy
        VStack(spacing: 16) {
            if !rulesOK {
                GroupRulesView(onAccept: {
                    GroupRules.accept()
                    rulesOK = true
                }, onCancel: onClose)
            } else {
                ShadowText(text: "GRUP KUR", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                PixelField(label: "GRUP ADI", text: $name, maxLength: 14, autofocus: true)
                PixelField(label: "OYUNCU ADIN", text: $player, maxLength: 10) {
                    if ready {
                        create()
                    }
                }
                if badName {
                    BadNameText()
                }
                HStack(spacing: 12) {
                    Button("VAZGEÇ", action: onClose)
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                    Button(busy ? "KURULUYOR" : "KUR", action: create)
                        .buttonStyle(PillButtonStyle(kind: .primary))
                        .disabled(!ready)
                }
            }
        }
        .onAppear {
            if player.isEmpty {
                player = engine.groups.last?.player ?? ""
            }
        }
        .onChange(of: name) { _, _ in
            badName = false
        }
        .onChange(of: player) { _, _ in
            badName = false
        }
    }

    private func create() {
        guard !busy else { return }
        guard NameFilter.allows(name) && NameFilter.allows(player) else {
            badName = true
            return
        }
        busy = true
        Task { @MainActor in
            do {
                try await groups.createGroup(name: name.trimmed, player: player.trimmed)
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// Davet bağlantısına dokununca: KATIL
struct GroupJoinDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let key: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var info: GroupSync.InviteInfo? = nil
    @State var player = ""
    @State var busy = false
    @State var rulesOK = GroupRules.accepted
    @State var badName = false

    var body: some View {
        VStack(spacing: 16) {
            if !rulesOK {
                GroupRulesView(onAccept: {
                    GroupRules.accept()
                    rulesOK = true
                }, onCancel: onClose)
            } else if let info = info {
                let ready = !player.trimmed.isEmpty && !busy
                VStack(spacing: 12) {
                    HStack(spacing: 0) {
                        Text(verbatim: info.founder).foregroundColor(Pal.yellow)
                        Text(" SENİ").foregroundColor(Color(rgb: 0xd8d8f0))
                    }
                    .font(.pixel(9))
                    ShadowText(text: info.name, size: 18, color: Pal.yellow, shadow: Pal.red, offset: 3)
                    Text("GRUBUNA ÇAĞIRIYOR")
                        .font(.pixel(9))
                        .foregroundColor(Color(rgb: 0xd8d8f0))
                    Text(verbatim: "\(info.count) OYUNCU")
                        .font(.pixel(8))
                        .foregroundColor(Pal.cyan)
                }
                .accessibilityElement(children: .combine)
                PixelField(label: "OYUNCU ADIN", text: $player, maxLength: 10, autofocus: true) {
                    if ready {
                        join(info)
                    }
                }
                if badName {
                    BadNameText()
                }
                HStack(spacing: 12) {
                    Button("VAZGEÇ", action: onClose)
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                    Button(busy ? "KATILINIYOR" : "KATIL") {
                        join(info)
                    }
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .disabled(!ready)
                }
            } else {
                ShadowText(text: "GRUP DAVETİ", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                Text("YÜKLENİYOR...")
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
            }
        }
        .task { @MainActor in
            if player.isEmpty {
                player = engine.groups.last?.player ?? ""
            }
            do {
                info = try await groups.inviteInfo(key)
            } catch {
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
        .onChange(of: player) { _, _ in
            badName = false
        }
    }

    private func join(_ info: GroupSync.InviteInfo) {
        guard !busy else { return }
        guard NameFilter.allows(player) else {
            badName = true
            return
        }
        busy = true
        Task { @MainActor in
            do {
                try await groups.join(info, player: player.trimmed)
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// iCLOUD GEREKLİ
struct ICloudDialog: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            PixelArt(sprite: .cloud, unit: 4)
                .accessibilityHidden(true)
            ShadowText(text: "iCLOUD GEREKLİ", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            HelpText(text: GroupError.noAccount.message)
            Button("TAMAM", action: onClose)
                .buttonStyle(PillButtonStyle(kind: .primary))
        }
    }
}

/// GRUP ADI ya da OYUNCU ADIN değiştir
struct GroupEditDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let groupID: String
    let field: GroupField
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var text = ""
    @State var busy = false
    @State var badName = false

    var body: some View {
        let isGroup = field == .groupName
        let ready = !text.trimmed.isEmpty && !busy
        VStack(spacing: 16) {
            ShadowText(text: isGroup ? "GRUP ADI" : "OYUNCU ADIN", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
            PixelField(label: isGroup ? "YENİ GRUP ADI" : "YENİ OYUNCU ADIN", text: $text, maxLength: isGroup ? 14 : 10,
                       autofocus: true) {
                if ready {
                    save()
                }
            }
            if badName {
                BadNameText()
            }
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button(busy ? "KAYDEDİLİYOR" : "KAYDET", action: save)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .disabled(!ready)
            }
        }
        .onAppear {
            let m = engine.groups.first { $0.id == groupID }
            if isGroup {
                text = groups.snapshots[groupID]?.name ?? m?.name ?? ""
            } else {
                text = m?.player ?? ""
            }
        }
        .onChange(of: text) { _, _ in
            badName = false
        }
    }

    private func save() {
        guard !busy else { return }
        guard NameFilter.allows(text) else {
            badName = true
            return
        }
        busy = true
        let value = text.trimmed
        Task { @MainActor in
            do {
                if field == .groupName {
                    try await groups.renameGroup(groupID, to: value)
                } else {
                    try await groups.renamePlayer(groupID, to: value)
                }
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}

/// GRUPTAN ÇIKILSIN MI? / GRUP SİLİNSİN Mİ? / ÜYE ÇIKARILSIN MI? / ÜYE ENGELLENSİN Mİ?
struct GroupConfirmDialog: View {
    @EnvironmentObject var groups: GroupSync
    @EnvironmentObject var engine: StopwatchEngine
    let kind: GroupConfirm
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var busy = false

    private var title: String {
        switch kind {
        case .leave: return "GRUPTAN ÇIKILSIN MI?"
        case .delete: return "GRUP SİLİNSİN Mİ?"
        case .kick: return "ÜYE ÇIKARILSIN MI?"
        case .ban: return "ÜYE ENGELLENSİN Mİ?"
        }
    }

    private var warning: String {
        switch kind {
        case .delete: return "TÜM OYUNCULAR GRUPTAN ÇIKAR\nGERİ ALINAMAZ"
        case .ban: return "GRUPTAN ÇIKAR\nDAVET BAĞLANTISIYLA\nGERİ DÖNEMEZ"
        default: return "TEKRAR KATILMAK İÇİN\nDAVET GEREKİR"
        }
    }

    private var button: String {
        switch kind {
        case .leave: return "ÇIK"
        case .delete: return "SİL"
        case .kick: return "ÇIKAR"
        case .ban: return "ENGELLE"
        }
    }

    var body: some View {
        let gid = kind.groupID
        let name = groups.snapshots[gid]?.name ?? engine.groups.first { $0.id == gid }?.name ?? ""
        let count = groups.snapshots[gid]?.members.count ?? 0
        let detail: String
        switch kind {
        case .kick(_, _, let player), .ban(_, _, let player):
            detail = "\(player) · \(name)"
        default:
            detail = count > 0 ? "\(name) · \(count) OYUNCU" : name
        }
        return VStack(spacing: 16) {
            ShadowText(text: title, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(spacing: 10) {
                Text(verbatim: detail)
                    .font(.pixel(8))
                    .foregroundColor(Pal.grey)
                Text(verbatim: warning)
                    .font(.pixel(8))
                    .foregroundColor(Pal.stopLabel)
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
            }
            .accessibilityElement(children: .combine)
            Color.clear.frame(height: 6)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button(busy ? "..." : button, action: run)
                    .buttonStyle(PillButtonStyle(kind: .danger))
                    .disabled(busy)
            }
        }
    }

    private func run() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            do {
                switch kind {
                case .leave(let g):
                    try await groups.leave(g)
                case .delete(let g):
                    try await groups.deleteGroup(g)
                case .kick(let g, let member, _):
                    try await groups.kick(g, memberID: member)
                case .ban(let g, let member, _):
                    try await groups.ban(g, memberID: member)
                }
                onClose()
            } catch {
                busy = false
                onDialog(GroupDialogs.errorDialog(GroupError.from(error)))
            }
        }
    }
}
