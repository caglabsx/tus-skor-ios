import SwiftUI

// MARK: Mola oyunu

/// CHRONIE OS'a özel mayın bulmaca: yalnızca moladayken görünür.
/// Oyun uygulama açık kaldıkça kaldığı yerde bekler; her yeni oyunun seviyesi rastgeledir.
@MainActor
final class MolaGame: ObservableObject {
    static let shared = MolaGame()

    static let cols = 12
    static let rows = 6

    enum Level: CaseIterable {
        case kolay, normal, zor

        var title: String {
            switch self {
            case .kolay: return "Kolay"
            case .normal: return "Normal"
            case .zor: return "Zor"
            }
        }

        var mines: Int {
            switch self {
            case .kolay: return 8
            case .normal: return 11
            case .zor: return 15
            }
        }
    }

    enum State {
        case ready, playing, won, lost
    }

    @Published private(set) var level: Level = .normal
    @Published private(set) var state: State = .ready
    @Published private(set) var mines: Set<Int> = []
    @Published private(set) var open: Set<Int> = []
    @Published private(set) var flags: Set<Int> = []

    private init() {
        newGame()
    }

    var isOver: Bool {
        state == .won || state == .lost
    }

    var minesLeft: Int {
        level.mines - flags.count
    }

    func newGame() {
        level = Level.allCases.randomElement() ?? .normal
        state = .ready
        mines = []
        open = []
        flags = []
    }

    func neighbors(_ i: Int) -> [Int] {
        let r = i / Self.cols
        let c = i % Self.cols
        var out: [Int] = []
        for dr in -1...1 {
            for dc in -1...1 where dr != 0 || dc != 0 {
                let rr = r + dr
                let cc = c + dc
                if rr >= 0 && rr < Self.rows && cc >= 0 && cc < Self.cols {
                    out.append(rr * Self.cols + cc)
                }
            }
        }
        return out
    }

    /// Karenin etrafındaki mayın sayısı
    func count(_ i: Int) -> Int {
        neighbors(i).filter { mines.contains($0) }.count
    }

    /// Dokunma: kapalı kareyi açar. Açık bir sayıya dokununca, etrafındaki bayraklar tamamsa kalan kareleri açar.
    func tap(_ i: Int) {
        guard !isOver, !flags.contains(i) else { return }
        if state == .ready {
            placeMines(avoiding: i)
            state = .playing
        }
        if open.contains(i) {
            let around = neighbors(i)
            let n = count(i)
            guard n > 0, around.filter({ flags.contains($0) }).count == n else { return }
            for j in around where !flags.contains(j) && !open.contains(j) {
                reveal(j)
                if state == .lost {
                    return
                }
            }
        } else {
            reveal(i)
        }
        if state == .playing && open.count == Self.cols * Self.rows - mines.count {
            state = .won
            flags = mines
        }
    }

    /// Basılı tutma: bayrak koyar ya da kaldırır. Bir şey değiştiyse true döner.
    @discardableResult
    func toggleFlag(_ i: Int) -> Bool {
        guard !isOver, !open.contains(i) else { return false }
        if flags.contains(i) {
            flags.remove(i)
        } else {
            flags.insert(i)
        }
        return true
    }

    private func reveal(_ i: Int) {
        if mines.contains(i) {
            open.insert(i)
            state = .lost
            return
        }
        var opened = open
        var stack = [i]
        while let j = stack.popLast() {
            if opened.contains(j) || flags.contains(j) {
                continue
            }
            opened.insert(j)
            if count(j) == 0 {
                stack.append(contentsOf: neighbors(j).filter { !opened.contains($0) && !mines.contains($0) })
            }
        }
        open = opened
    }

    /// Mayınlar ilk dokunuştan sonra dizilir: dokunulan kare ve çevresi hep boş kalır.
    private func placeMines(avoiding i: Int) {
        let safe = Set(neighbors(i) + [i])
        let candidates = (0..<(Self.cols * Self.rows)).filter { !safe.contains($0) }
        mines = Set(candidates.shuffled().prefix(level.mines))
    }
}

/// Ana penceredeki "Mola oyunu (Zor)" kutusu: başlık, kalan mayın, Yeni düğmesi ve tahta.
struct OSMolaBox: View {
    @ObservedObject var game: MolaGame
    /// Bir karenin kenarı (nokta)
    let cell: CGFloat

    /// Tahta dışındaki yükseklik: üst boşluk, başlık satırı, tahta çerçevesi ve alttaki en az boşluk
    static let chrome: CGFloat = 12 + 24 + 2 + 12 + 12

    private var status: String {
        switch game.state {
        case .won: return "Kazandın!"
        case .lost: return "Bum!"
        case .ready, .playing: return "\(game.minesLeft) mayın"
        }
    }

    private var statusColor: Color {
        switch game.state {
        case .won: return OSPal.navy
        case .lost: return OSPal.red
        case .ready, .playing: return OSPal.label
        }
    }

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                PixelArt(sprite: .osMine, unit: 1)
                Text(verbatim: "Mola oyunu (\(game.level.title))")
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(verbatim: status)
                    .font(OSPal.text(20))
                    .foregroundColor(statusColor)
                    .lineLimit(1)
                Button {
                    game.newGame()
                    Feedback.shared.tap()
                } label: {
                    Text(verbatim: "Yeni")
                        .font(OSPal.text(20))
                }
                .buttonStyle(OSButtonStyle())
                .frame(width: 54, height: 24)
                .accessibilityLabel("Yeni oyun")
            }
            .padding(.horizontal, 2)
            .frame(height: 24)
            board
                .padding(6)
                .frame(maxWidth: .infinity)
                .background(OSPal.face)
                .osSunken()
        }
        .onAppear {
            // Biten oyun bir sonraki molada yenisiyle değişir
            if game.isOver {
                game.newGame()
            }
        }
    }

    private var board: some View {
        VStack(spacing: 0) {
            ForEach(0..<MolaGame.rows, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<MolaGame.cols, id: \.self) { c in
                        square(r * MolaGame.cols + c)
                    }
                }
            }
        }
    }

    private func square(_ i: Int) -> some View {
        let opened = game.open.contains(i)
        let mine = game.mines.contains(i)
        let flagged = game.flags.contains(i)
        let showMine = mine && game.state == .lost && !flagged
        let n = game.count(i)
        return ZStack {
            if opened || showMine {
                Rectangle()
                    .fill(opened && mine ? OSPal.red : OSPal.paper)
                VStack(spacing: 0) {
                    Rectangle().fill(OSPal.face).frame(height: 1)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 0) {
                    Rectangle().fill(OSPal.face).frame(width: 1)
                    Spacer(minLength: 0)
                }
                if mine {
                    PixelArt(sprite: .osMine, unit: 1)
                } else if n > 0 {
                    Text(verbatim: "\(n)")
                        .font(OSPal.text((cell * 0.9).rounded()))
                        .foregroundColor(Self.numberColor(n))
                }
            } else {
                OSPal.face
                OSBevelEdges(sunken: false)
                if flagged {
                    PixelArt(sprite: .osFlag, unit: 2)
                }
            }
        }
        .frame(width: cell, height: cell)
        .contentShape(Rectangle())
        .onTapGesture {
            game.tap(i)
        }
        .onLongPressGesture(minimumDuration: 0.35) {
            if game.toggleFlag(i) {
                Feedback.shared.tap()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(i, opened: opened, mine: mine, flagged: flagged, count: n))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Bayrak") {
            _ = game.toggleFlag(i)
        }
    }

    private func spoken(_ i: Int, opened: Bool, mine: Bool, flagged: Bool, count n: Int) -> String {
        let place = "\(i / MolaGame.cols + 1). satır \(i % MolaGame.cols + 1). sütun"
        if flagged {
            return place + ", bayrak"
        }
        if opened {
            if mine {
                return place + ", mayın"
            }
            return n > 0 ? place + ", \(n)" : place + ", boş"
        }
        return place + ", kapalı"
    }

    static func numberColor(_ n: Int) -> Color {
        switch n {
        case 1: return OSPal.navy
        case 2: return Color(rgb: 0x2e7d3a)
        case 3: return OSPal.red
        case 4: return Color(rgb: 0x5b3e8c)
        case 5: return Color(rgb: 0x7a4a1e)
        case 6: return Color(rgb: 0x1e6e6e)
        default: return OSPal.ink
        }
    }
}
