import SwiftUI

/// A small copy of the Mac's screen: the same layout, scores, and an orange ring on the
/// game you're hearing. Tap a tile to hear it and make it big; press and hold to close it.
struct ScreenPreview: View {
    let state: RemoteState
    let send: (Command) -> Void

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Theme.screen)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.09), lineWidth: 1))
            if state.shown.isEmpty {
                Text("Pick a game below").font(.system(size: 14)).foregroundStyle(Theme.faint)
            } else {
                GeometryReader { geo in
                    let inset: CGFloat = state.floating || single ? 0 : 4
                    let frames = state.floating ? floating(in: geo.size) : layout(in: geo.size.insetBy(inset))
                    ForEach(Array(state.cells.enumerated()), id: \.offset) { i, cell in
                        if i < frames.count {
                            let f = frames[i]
                            tile(cell, big: isBig(i), clear: isBig(i) ? clear(geo.size.width) : EdgeInsets())
                                .frame(width: f.width, height: f.height)
                                .position(x: f.midX + inset, y: f.midY + inset)
                        }
                    }
                }
            }
        }
        .aspectRatio(state.floating ? min(1.9, max(1.2, state.aspect ?? 16 / 9)) : 16 / 9, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .animation(.spring(duration: 0.35), value: state.cells)
    }

    private var single: Bool { state.cells.count == 1 }

    private func isBig(_ i: Int) -> Bool { state.view == "speaker" && state.cells.count > 1 && i == 0 }

    // MARK: One tile

    @ViewBuilder private func tile(_ cell: Cell, big: Bool, clear: EdgeInsets) -> some View {
        let small = state.floating && !big   // floats on the big one
        let shape = RoundedRectangle(cornerRadius: small ? 10 : state.floating || single ? 14 : 10)
        let fill = small ? Theme.floatingTile : Theme.tile
        if let g = cell.game, cell.loaded {
            VStack(spacing: small ? 0 : 1) {
                if single { scoreboard(g) } else {
                    line(g, .away, big: big)
                    line(g, .home, big: big)
                    Text(g.status ?? "").font(.system(size: big ? 13 : small ? 10 : 11))
                        .foregroundStyle(g.isLive ? Theme.live : Theme.faint).lineLimit(1)
                }
            }
            .minimumScaleFactor(0.6)
            .padding(small ? 2 : 4)
            .padding(clear)   // keep its text out from under the small ones
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(small ? 0.16 : 0), lineWidth: 1))
            .overlay(shape.strokeBorder(Theme.accent, lineWidth: cell.audio ? 2 : 0))
            .overlay(alignment: state.floating ? (big ? .topLeading : .bottomTrailing) : .topTrailing) {   // clear of the small games and the scores
                if cell.audio {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: small ? 8 : 10)).foregroundStyle(Theme.accent).padding(small ? 6 : state.floating ? 10 : 6)
                }
            }
            .contentShape(shape)
            .onTapGesture { send(.listen(g.id)) }
            .onLongPressGesture(minimumDuration: 0.5) { Haptics.heavy(); send(.close(g.id)) }
            .contextMenu {
                Button { send(.listen(g.id)) } label: { Label("Listen and make big", systemImage: "speaker.wave.2") }
                Button(role: .destructive) { send(.close(g.id)) } label: { Label("Close", systemImage: "xmark") }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(g.name(.away)) at \(g.name(.home))\(cell.audio ? ", playing sound" : "")")
            .accessibilityHint("Double-tap to hear it and make it big")
        } else {
            Text(cell.loaded ? "Web page" : "Empty").font(.system(size: 12)).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(fill, in: shape)
                .overlay(shape.strokeBorder(Color.white.opacity(small ? 0.16 : 0), lineWidth: 1))
                .overlay(shape.strokeBorder(Theme.accent, lineWidth: cell.audio ? 2 : 0))
        }
    }

    /// One game fills the screen: logos on the sides, score and clock in the middle
    private func scoreboard(_ g: Game) -> some View {
        func team(_ side: Game.Side) -> some View {
            VStack(spacing: 6) {
                AsyncImage(url: g.logo(side)) { $0.resizable().scaledToFit() } placeholder: { Color.clear }
                    .frame(width: 56, height: 56)
                Text(g.abbr(side)).font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.text)
            }
            .frame(width: 88)
        }
        func points(_ side: Game.Side) -> some View {
            Text(g.score(side)).foregroundStyle(g.loses(side) ? Theme.faint : Theme.text)
        }
        return HStack(spacing: 0) {
            team(.away)
            VStack(spacing: 6) {
                if g.hasStarted {
                    HStack(spacing: 10) {
                        points(.away)
                        Capsule().fill(Theme.faint).frame(width: 8, height: 2)
                        points(.home)
                    }
                    .font(.system(size: 32, weight: .bold)).monospacedDigit()
                }
                Text(g.status ?? "").font(.system(size: g.hasStarted ? 14 : 20, weight: g.hasStarted ? .medium : .semibold))
                    .foregroundStyle(g.isLive ? Theme.live : g.hasStarted ? Theme.faint : Theme.text)
            }
            .lineLimit(1).frame(maxWidth: .infinity)
            team(.home)
        }
        .frame(maxWidth: 340)
    }

    private func line(_ g: Game, _ side: Game.Side, big: Bool) -> some View {
        let floats = state.floating, score = g.score(side)
        return HStack(spacing: floats ? 5 : 6) {
            if floats {
                AsyncImage(url: g.logo(side)) { $0.resizable().scaledToFit() } placeholder: { Color.clear }
                    .frame(width: 18, height: 18)
            }
            Text(g.abbr(side)).fontWeight(floats ? .bold : .semibold).frame(minWidth: floats ? 38 : nil, alignment: .leading)
            if !score.isEmpty {
                Text(score).font(.system(size: floats ? (big ? 16 : 13) : big ? 17 : 13)).foregroundStyle(Theme.dim)
                    .frame(minWidth: floats ? 26 : nil, alignment: .trailing)
            }
        }
        .font(.system(size: big ? 17 : floats ? 15 : 13)).monospacedDigit().foregroundStyle(Theme.text).lineLimit(1)
        .frame(height: floats ? (big ? 24 : 20) : nil)
    }

    // MARK: Small games floating on the big one

    private static let smallWidth = 0.35, edge = 0.02

    private func onLeft(_ r: [Double]) -> Bool { r[0] + r[2] / 2 < 0.5 }

    /// Room for the small games beside the big one's text, when they're all on one side
    private func clear(_ width: CGFloat) -> EdgeInsets {
        guard state.floating else { return EdgeInsets() }
        let sides = Set(state.cells.dropFirst().compactMap(\.rect).map(onLeft)), w = Self.smallWidth * width
        return sides.count > 1 ? EdgeInsets() : EdgeInsets(top: 0, leading: sides.contains(true) ? w : 0, bottom: 0, trailing: sides.contains(false) ? w : 0)
    }

    /// In the same corners as on the Mac, but bigger so you can read and tap them.
    /// Two sit top and bottom, three fill the side.
    private func floating(in size: CGSize) -> [CGRect] {
        let rects = state.cells.compactMap(\.rect), n = rects.count - 1
        let w = Self.smallWidth, edge = Self.edge, h = n > 2 ? 0.31 : 0.38
        return rects.enumerated().map { i, r in
            if i == 0 { return CGRect(origin: .zero, size: size) }
            let y = n > 2 ? edge + Double(i - 1) * (h + 0.015) : min(1 - edge - h, max(edge, r[1] + r[3] / 2 - h / 2))
            let x = onLeft(r) ? edge / 2 : 1 - edge / 2 - w
            return CGRect(x: x * size.width, y: y * size.height, width: w * size.width, height: h * size.height)
        }
    }

    // MARK: Layout, from Clutch's CSS grid (or an even grid when there's none)

    private func layout(in size: CGSize) -> [CGRect] {
        let gap: CGFloat = 4
        let n = state.cells.count
        let cols: [Double], rows: [Double]
        var slots: [((Int, Int), (Int, Int))] = []   // ((col, span), (row, span))
        if let g = state.grid {
            cols = g.columnFractions; rows = g.rowFractions
            for s in g.slots where s.count == 2 {
                let c = GridSpec.line(s[0]), r = GridSpec.line(s[1])
                slots.append(((c.start, c.span), (r.start, r.span)))
            }
        } else {
            let c = max(1, Int(Double(n).squareRoot().rounded(.up)))
            let r = max(1, Int((Double(n) / Double(c)).rounded(.up)))
            cols = Array(repeating: 1, count: c); rows = Array(repeating: 1, count: r)
            for i in 0..<n { slots.append(((i % c, 1), (i / c, 1))) }
        }
        let xs = edges(cols, length: size.width, gap: gap)
        let ys = edges(rows, length: size.height, gap: gap)
        return slots.prefix(n).map { col, row in
            let c0 = min(col.0, xs.count - 1), c1 = min(col.0 + col.1 - 1, xs.count - 1)
            let r0 = min(row.0, ys.count - 1), r1 = min(row.0 + row.1 - 1, ys.count - 1)
            return CGRect(x: xs[c0].0, y: ys[r0].0, width: xs[c1].1 - xs[c0].0, height: ys[r1].1 - ys[r0].0)
        }
    }

    /// Start and end of each track, splitting the length by fractions with gaps between
    private func edges(_ fr: [Double], length: CGFloat, gap: CGFloat) -> [(CGFloat, CGFloat)] {
        let total = fr.reduce(0, +), free = length - gap * CGFloat(max(0, fr.count - 1))
        var x: CGFloat = 0, out: [(CGFloat, CGFloat)] = []
        for f in fr {
            let w = free * CGFloat(f / max(total, 0.0001))
            out.append((x, x + w)); x += w + gap
        }
        return out
    }
}

private extension CGSize {
    func insetBy(_ d: CGFloat) -> CGSize { CGSize(width: max(0, width - 2 * d), height: max(0, height - 2 * d)) }
}
