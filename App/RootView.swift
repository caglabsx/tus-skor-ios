import SwiftUI
import UIKit

enum AppTab: Int, CaseIterable, Identifiable {
    case saat, takvim, grup, analiz, rekor

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .saat: return "SAAT"
        case .takvim: return "TAKVİM"
        case .grup: return "GRUP"
        case .analiz: return "ANALİZ"
        case .rekor: return "REKOR"
        }
    }

    var icon: Sprite {
        switch self {
        case .saat: return .icClock
        case .takvim: return .icCal
        case .grup: return .icGrup
        case .analiz: return .icBars
        case .rekor: return .icTrophy
        }
    }
}

struct RootView: View {
    @State private var tab: AppTab = .saat
    @State private var month = MonthRef.of(DayKey.key(Date()))
    @State private var day: DayRoute?
    @State private var dialog: DayDialog?
    @State private var editingNote = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if tab == .saat {
                StarField()
            }
            VStack(spacing: 18) {
                screen
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if !editingNote {
                    // Not yazarken klavyenin üstünde durmasın
                    NavBar(tab: tab, onSelect: selectTab)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            if let current = dialog {
                DialogLayer(onClose: closeDialog) {
                    dialogView(current)
                }
                .id(current.id)
            }
            ScanLines()
                .fill(Color.white.opacity(0.035))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch tab {
        case .saat:
            StopwatchScreen(onOpen: openShortcut)
        case .takvim:
            if let route = day {
                DayScreen(route: route, editingNote: $editingNote, onBack: closeDay, onDialog: showDialog)
                    .id(route.key)
            } else {
                CalendarScreen(month: $month) { key in
                    day = DayRoute(key: key, from: .takvim)
                }
            }
        default:
            ComingSoonScreen(tab: tab)
        }
    }

    @ViewBuilder
    private func dialogView(_ d: DayDialog) -> some View {
        switch d {
        case .edit(let s):
            DurationDialog(mode: .edit(s), onClose: closeDialog)
        case .add(let key):
            DurationDialog(mode: .add(key), onClose: closeDialog)
        case .delete(let s):
            DeleteDialog(session: s, onClose: closeDialog)
        }
    }

    /// Alttaki sekme düğmeleri
    private func selectTab(_ item: AppTab) {
        hideKeyboard()
        dialog = nil
        day = nil
        if item == .takvim {
            month = MonthRef.of(DayKey.key(Date()))
        }
        tab = item
    }

    /// Kronometre ekranındaki kısayollar: BUGÜN bugünün sayfasını açar.
    private func openShortcut(_ target: AppTab) {
        if target == .takvim {
            let today = DayKey.key(Date())
            month = MonthRef.of(today)
            day = DayRoute(key: today, from: .saat)
        }
        tab = target
    }

    private func closeDay() {
        hideKeyboard()
        guard let route = day else { return }
        day = nil
        if route.from == .saat {
            tab = .saat
        } else {
            month = MonthRef.of(route.key)
        }
    }

    private func showDialog(_ d: DayDialog) {
        hideKeyboard()
        dialog = d
    }

    private func closeDialog() {
        dialog = nil
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

struct NavBar: View {
    let tab: AppTab
    let onSelect: (AppTab) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Pal.red)
                .frame(height: 3)
            HStack(spacing: 4) {
                ForEach(AppTab.allCases) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        VStack(spacing: 9) {
                            PixelArt(sprite: item.icon, unit: 3, tint: item == tab ? Pal.yellow : Pal.grey)
                            Text(item.label)
                                .font(.pixel(8))
                                .foregroundColor(item == tab ? Pal.yellow : Pal.grey)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.label)
                    .accessibilityAddTraits(item == tab ? AccessibilityTraits.isSelected : [])
                }
            }
            .padding(.top, 12)
        }
    }
}

/// Henüz yapılmamış sekmeler için geçici ekran.
struct ComingSoonScreen: View {
    let tab: AppTab

    var body: some View {
        VStack(spacing: 20) {
            ShadowText(text: tab.label, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            Text("YAKINDA")
                .font(.pixel(10))
                .foregroundColor(Pal.grey)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Yazının arkasında sert piksel gölge (web sürümündeki text-shadow).
struct ShadowText: View {
    let text: String
    let size: CGFloat
    let color: Color
    let shadow: Color
    let offset: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(text).font(.pixel(size)).foregroundColor(shadow).offset(x: offset, y: offset)
            Text(text).font(.pixel(size)).foregroundColor(color)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// Kronometre ekranındaki yıldızlar (tasarımdaki 393x852 ekrana göre konumlar).
struct StarField: View {
    private static let stars: [(CGFloat, CGFloat, CGFloat, UInt32)] = [
        (28, 118, 3, 0xffffff), (96, 176, 2, 0x8c8ca8), (346, 140, 3, 0xffd400), (300, 236, 2, 0xffffff),
        (46, 300, 2, 0x23d5ff), (352, 446, 3, 0xffffff), (24, 452, 2, 0x8c8ca8), (332, 508, 2, 0xff3b3b),
        (74, 548, 3, 0xffffff), (262, 560, 2, 0x8c8ca8), (200, 128, 2, 0xffffff), (160, 500, 2, 0x23d5ff),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<Self.stars.count, id: \.self) { i in
                let s = Self.stars[i]
                Rectangle()
                    .fill(Color(rgb: s.3))
                    .frame(width: s.2, height: s.2)
                    .position(x: s.0 / 393 * geo.size.width + s.2 / 2,
                              y: s.1 / 852 * geo.size.height + s.2 / 2)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
