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
                    let frames = layout(in: geo.size.insetBy(4))
                    ForEach(Array(state.cells.enumerated()), id: \.offset) { i, cell in
                        if i < frames.count {
                            let f = frames[i]
                            tile(cell, big: isBig(i))
                                .frame(width: f.width, height: f.height)
                                .position(x: f.midX + 4, y: f.midY + 4)
                        }
                    }
                }
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .animation(.spring(duration: 0.35), value: state.cells)
    }

    private func isBig(_ i: Int) -> Bool { state.view == "speaker" && state.cells.count > 1 && i == 0 }

    // MARK: One tile

    @ViewBuilder private func tile(_ cell: Cell, big: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        if let g = cell.game, cell.loaded {
            VStack(spacing: 1) {
                line(g.abbr(.away), g.score(.away), big: big)
                line(g.abbr(.home), g.score(.home), big: big)
                Text(g.status ?? "").font(.system(size: big ? 13 : 11))
                    .foregroundStyle(g.isLive ? Theme.live : Theme.faint).lineLimit(1)
            }
            .minimumScaleFactor(0.6)
            .padding(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.tile, in: shape)
            .overlay(shape.strokeBorder(Theme.accent, lineWidth: cell.audio ? 2 : 0))
            .overlay(alignment: .topTrailing) {
                if cell.audio {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 10)).foregroundStyle(Theme.accent).padding(6)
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
                .background(Theme.tile, in: shape)
                .overlay(shape.strokeBorder(Theme.accent, lineWidth: cell.audio ? 2 : 0))
        }
    }

    private func line(_ abbr: String, _ score: String, big: Bool) -> some View {
        HStack(spacing: 6) {
            Text(abbr).fontWeight(.semibold)
            if !score.isEmpty { Text(score).foregroundStyle(Theme.dim) }
        }
        .font(.system(size: big ? 17 : 13)).monospacedDigit().foregroundStyle(Theme.text).lineLimit(1)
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
