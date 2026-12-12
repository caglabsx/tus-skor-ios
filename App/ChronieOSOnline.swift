import SwiftUI

// MARK: Süre yazısı

/// Toplam süreler saniyesiz yazılır ki kronometreyle karışmasın: "1 sa 24 dk", "35 dk"
enum OSDuration {
    static func text(_ seconds: Int) -> String {
        let minutes = max(0, seconds) / 60
        let hours = minutes / 60
        if hours > 0 {
            return "\(hours) sa " + String(format: "%02d", minutes % 60) + " dk"
        }
        return "\(minutes) dk"
    }

    /// Sesli okuma için: "1 saat 24 dakika"
    static func spoken(_ seconds: Int) -> String {
        let minutes = max(0, seconds) / 60
        let hours = minutes / 60
        if hours > 0 {
            return minutes % 60 > 0 ? "\(hours) saat \(minutes % 60) dakika" : "\(hours) saat"
        }
        return "\(minutes) dakika"
    }
}

// MARK: Çevrimiçi arkadaşlar

/// Çevrimiçi listesindeki bir satır
struct OSOnlineEntry: Identifiable {
    let id: String
    let name: String
    let live: Bool
    let seconds: Int
    let me: Bool
}

enum OSOnline {
    /// Bütün gruplardaki arkadaşlar (her kişi bir kez, engellenenler hariç) ve sen.
    /// Bugün en çok çalışan en üstte.
    @MainActor
    static func entries(groups: GroupSync, engine: StopwatchEngine, now: Date) -> [OSOnlineEntry] {
        let today = DayKey.key(now)
        let dayStart = DayKey.nextDayStartMs(DayKey.add(today, -1))
        var best: [String: (entry: OSOnlineEntry, written: Double)] = [:]
        for m in groups.memberships {
            for member in groups.snapshots[m.id]?.members ?? [] {
                if member.me || groups.blocked.contains(member.blockKey) {
                    continue
                }
                if let old = best[member.blockKey], old.written >= member.payload.t {
                    continue
                }
                let start = member.liveStart(at: now)
                var seconds = member.payload.d[today] ?? 0
                if let s = start {
                    seconds += max(0, Int((now.ms - max(s, dayStart)) / 1000))
                }
                let entry = OSOnlineEntry(id: member.blockKey, name: member.payload.n, live: start != nil,
                                          seconds: seconds, me: false)
                best[member.blockKey] = (entry, member.payload.t)
            }
        }
        var list = best.values.map { $0.entry }
        list.append(OSOnlineEntry(id: "__sen__", name: "Sen", live: engine.phase == .running,
                                  seconds: engine.todayTotal(at: now), me: true))
        return list.sorted {
            if $0.seconds != $1.seconds { return $0.seconds > $1.seconds }
            if $0.me != $1.me { return $0.me }
            if $0.live != $1.live { return $0.live }
            return $0.name.localizedCompare($1.name) == .orderedAscending
        }
    }
}

/// Ana penceredeki "Çevrimiçi" kutusu: başlık, sütun başlıkları ve sabit boyda, kaydırılabilen liste.
/// Yeşil ışık şu an çalışanı, gri ışık çalışmayanı gösterir; senin satırın lacivert.
struct OSOnlineBox: View {
    let entries: [OSOnlineEntry]
    let hasGroup: Bool
    let offline: Bool
    /// Listede aynı anda görünen satır sayısı (fazlası kaydırılır)
    let rows: Int
    let onOpen: () -> Void

    static let rowHeight: CGFloat = 30
    /// Satırlar dışındaki yükseklik: başlık, aralık, çerçeve ve sütun başlıkları
    static let chrome: CGFloat = 24 + 2 + 2 + 24 + 2

    private var status: String {
        guard hasGroup else { return "" }
        if offline {
            return "Bağlantı yok"
        }
        let n = entries.filter { $0.live && !$0.me }.count
        return n > 0 ? "\(n) arkadaşın çalışıyor" : "Şu an çalışan yok"
    }

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                PixelArt(sprite: .osGrup, unit: 1)
                Text(verbatim: "Çevrimiçi")
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
                Spacer(minLength: 4)
                Text(verbatim: status)
                    .font(OSPal.text(20))
                    .foregroundColor(OSPal.label)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
            .frame(height: 24)
            .accessibilityElement(children: .combine)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    headerCell("Arkadaşlar", alignment: .leading)
                    headerCell("Bugün", alignment: .trailing)
                        .frame(width: 110)
                }
                .frame(height: 24)
                .accessibilityHidden(true)
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(entries) { entry in
                            row(entry)
                        }
                        if !hasGroup {
                            Button(action: onOpen) {
                                Text(verbatim: "Grup kurup arkadaşlarını davet etmek için dokun.")
                                    .font(OSPal.text(20))
                                    .foregroundColor(OSPal.inkDim)
                                    .multilineTextAlignment(.leading)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicatorsFlash(onAppear: true)
                .frame(height: CGFloat(rows) * Self.rowHeight)
            }
            .padding(2)
            .background(OSPal.paper)
            .osSunken()
        }
    }

    private func headerCell(_ title: String, alignment: Alignment) -> some View {
        Text(verbatim: title)
            .font(OSPal.text(20))
            .foregroundColor(OSPal.ink)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .background(OSPal.face)
            .osRaised()
    }

    private func row(_ e: OSOnlineEntry) -> some View {
        let ink = e.me ? OSPal.light : OSPal.ink
        let state = e.live ? "şu an çalışıyor" : "şu an çalışmıyor"
        return Button(action: onOpen) {
            HStack(spacing: 8) {
                PixelArt(sprite: e.live ? .osLedOn : .osLedOff, unit: 2)
                Text(verbatim: e.name)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(verbatim: OSDuration.text(e.seconds))
                    .fixedSize()
            }
            .font(OSPal.text(24))
            .foregroundColor(ink)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(height: Self.rowHeight)
            .background(e.me ? OSPal.navy : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(e.name), \(state), bugün \(OSDuration.spoken(e.seconds))")
    }
}
