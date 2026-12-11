import SwiftUI

// GRUP güvenliği (App Store kuralı 1.2): kurallar onayı, uygunsuz ad süzgeci, BİLDİR ve ENGELLE.

/// Bu telefonda tutulan GRUP güvenliği ayarlarının UserDefaults adları
enum GroupSafetyKey {
    /// GRUP KURALLARI kabul edildi mi
    static let rules = "grup.kurallar"
    /// ENGELLE ile gizlenen kişiler
    static let blocked = "grup.engelli"
}

/// İlk kez grup kurarken ya da gruba katılırken kabul edilen kurallar
enum GroupRules {
    static var accepted: Bool {
        UserDefaults.standard.bool(forKey: GroupSafetyKey.rules)
    }

    static func accept() {
        UserDefaults.standard.set(true, forKey: GroupSafetyKey.rules)
    }

    static let rules = "Grup ve oyuncu adlarında küfür, hakaret, nefret söylemi ya da cinsel içerik olamaz. Kimseyi rahatsız etme. Bu kurallarda hiç tolerans yok."

    static let enforcement = "Kuralı çiğneyeni kurucu gruptan çıkarır ya da engeller. Sen de grup ayarlarında bir üyeye dokunup BİLDİR ya da ENGELLE diyebilirsin. Bildirilen içeriği 24 saat içinde inceler, gerekirse kaldırıp kişiyi gruptan çıkarırız."
}

/// Grup ve oyuncu adlarında küfür, hakaret ve nefret sözlerini yakalar.
/// Kısa kökler yalnızca kelimenin tamamıyla eşleşir; böylece IŞIK, SIKI, KAYARAK gibi adlar takılmaz.
enum NameFilter {
    /// Yalnızca kelimenin tamamıyla eşleşen kısa kökler
    private static let words: Set<String> = [
        "amk", "amq", "aq", "sik", "sikis", "got", "oc", "pic", "pust", "fag", "fck", "fuk", "ass",
        "sex", "seks", "rape", "nazi", "kkk",
    ]

    /// Kelimenin başında aranan kökler
    private static let prefixes: [String] = [
        "siktir", "siktig", "siker", "sikey", "sikik", "sikim", "orosp", "pezeven", "yarrak", "yarrag", "yarak",
        "yarag", "dalyarak", "amcik", "aminak", "gotver", "gotlek", "kahpe", "ibne", "gavat", "fahise", "kaltak",
        "surtuk", "yavsak", "kerhane", "fuck", "shit", "bitch", "cunt", "whore", "slut", "nigg", "fagg", "pussy",
        "porn", "rapist", "hitler", "asshole",
    ]

    /// Boşluklar ve işaretler atılınca her yerde aranan uzun kökler (O.R.O.S.P.U gibi yazımlar için)
    private static let anywhere: [String] = [
        "orospu", "siktir", "pezevenk", "yarrak", "aminakoy", "aminako", "ananisik", "fuck", "bitch",
    ]

    /// Ad, grup ya da oyuncu adı olarak kullanılabilir mi
    static func allows(_ text: String) -> Bool {
        let raw = tokens(text)
        let collapsed = raw.map(collapse)
        for t in raw + collapsed where words.contains(t) || prefixes.contains(where: { t.hasPrefix($0) }) {
            return false
        }
        let joined = [raw.joined(), collapsed.joined()]
        return !joined.contains { j in anywhere.contains { j.contains($0) } }
    }

    /// Başkasından gelen ad süzgeçten geçmezse yıldızla gösterilir.
    static func shown(_ text: String) -> String {
        allows(text) ? text : "***"
    }

    /// Küçük harf, Türkçe harfler ve rakamla yazılan harfler sadeleşir; harf dışındaki her şey ayırır.
    private static func tokens(_ text: String) -> [String] {
        var out = ""
        for ch in text.lowercased(with: Locale(identifier: "tr_TR")) {
            switch ch {
            case "ı", "î", "ì", "í", "1", "!":
                out.append("i")
            case "ğ":
                out.append("g")
            case "ü", "û", "ù", "ú":
                out.append("u")
            case "ş", "5":
                out.append("s")
            case "ö", "ò", "ó", "0":
                out.append("o")
            case "ç":
                out.append("c")
            case "â", "à", "á", "4":
                out.append("a")
            case "3":
                out.append("e")
            case "7":
                out.append("t")
            default:
                out.append(ch.isLetter ? ch : " ")
            }
        }
        return out.split(separator: " ").map(String.init)
    }

    /// Art arda tekrarlanan harfleri teke indirir: "siiik" -> "sik"
    private static func collapse(_ s: String) -> String {
        var out = ""
        for ch in s where ch != out.last {
            out.append(ch)
        }
        return out
    }
}

/// BİLDİR: bize gidecek e-posta (grup ve üye kimliğiyle; adlar şifreli olduğu için kimlik gerekir)
enum GroupReport {
    static let address = "chronielabs@gmail.com"

    static func mailURL(groupID: String, groupName: String, member: GroupSync.Member) -> URL? {
        let body = """
        Neyi bildiriyorsun? (ör. uygunsuz oyuncu adı, uygunsuz grup adı, rahatsız edici davranış)



        ---
        Grup: \(groupName) (\(groupID))
        Oyuncu: \(member.payload.n) (\(member.id))
        """
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = address
        c.queryItems = [
            URLQueryItem(name: "subject", value: "Chronie bildirim"),
            URLQueryItem(name: "body", value: body),
        ]
        return c.url
    }
}

/// GRUP KURALLARI: ilk kez grup kurarken ya da gruba katılırken
struct GroupRulesView: View {
    let onAccept: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ShadowText(text: "GRUP KURALLARI", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            HelpText(text: GroupRules.rules)
            HelpText(text: GroupRules.enforcement)
            VStack(spacing: 12) {
                Button("KABUL EDİYORUM", action: onAccept)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                Button("VAZGEÇ", action: onCancel)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
            }
        }
    }
}

/// Uygunsuz ad uyarısı (GRUP KUR, KATIL, ad değiştirme pencerelerinde)
struct BadNameText: View {
    var body: some View {
        Text("BU AD KULLANILAMAZ")
            .font(.pixel(8))
            .foregroundColor(Pal.red)
            .accessibilityLabel("Bu ad kullanılamaz, başka bir ad yaz")
    }
}

/// ÜYELER listesinde birine dokununca: BİLDİR, ENGELLE; kurucuysan ÇIKAR
struct GroupMemberDialog: View {
    @EnvironmentObject var groups: GroupSync
    @Environment(\.openURL) var openURL
    let groupID: String
    let memberID: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let snap = groups.snapshots[groupID]
        let owner = groups.memberships.first { $0.id == groupID }?.owner ?? false
        VStack(spacing: 16) {
            if let mem = snap?.members.first(where: { $0.id == memberID && !$0.me }) {
                let blocked = groups.blocked.contains(mem.blockKey)
                VStack(spacing: 10) {
                    ShadowText(text: mem.payload.n, size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    Text(verbatim: snap?.name ?? "")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
                .accessibilityElement(children: .combine)
                HelpText(text: help(owner: owner, blocked: blocked))
                VStack(spacing: 12) {
                    Button("BİLDİR") {
                        report(mem, groupName: snap?.name ?? "")
                    }
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                    if owner {
                        Button("ÇIKAR") {
                            onDialog(.groupConfirm(.kick(groupID, mem.id, mem.payload.n)))
                        }
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                        Button("ENGELLE") {
                            onDialog(.groupConfirm(.ban(groupID, mem.id, mem.payload.n)))
                        }
                        .buttonStyle(PillButtonStyle(kind: .danger))
                    } else if !blocked {
                        Button("ENGELLE") {
                            groups.setBlocked(mem, true)
                            onClose()
                        }
                        .buttonStyle(PillButtonStyle(kind: .danger))
                    }
                    if blocked {
                        Button("ENGELİ KALDIR") {
                            groups.setBlocked(mem, false)
                            onClose()
                        }
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                    }
                    Button("VAZGEÇ", action: onClose)
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                }
            } else {
                ShadowText(text: "ÜYE", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
                HelpText(text: "Bu oyuncu artık grupta değil.")
                Button("TAMAM", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .primary))
            }
        }
    }

    private func help(owner: Bool, blocked: Bool) -> String {
        let report = "BİLDİR: uygunsuz bir adı ya da davranışı bize bildirir."
        if owner {
            return "ÇIKAR: davet bağlantısıyla geri dönebilir. ENGELLE: bir daha katılamaz. " + report
        }
        if blocked {
            return "Bu oyuncuyu engelledin, sıralamada görmüyorsun. " + report
        }
        return "ENGELLE: bu oyuncuyu artık sıralamada görmezsin. " + report
    }

    private func report(_ mem: GroupSync.Member, groupName: String) {
        guard let url = GroupReport.mailURL(groupID: groupID, groupName: groupName, member: mem) else { return }
        openURL(url) { accepted in
            if accepted {
                onClose()
            } else {
                onDialog(.notice("E-POSTA AÇILAMADI",
                                 "Bildirimini \(GroupReport.address) adresine gönder. Grubun ve oyuncunun adını yazman yeterli."))
            }
        }
    }
}
