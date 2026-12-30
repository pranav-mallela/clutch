import SwiftUI

/// The remote: what's on your Mac, the view and sound controls, and tonight's games
struct RemoteView: View {
    @EnvironmentObject var client: ClutchClient
    @State private var toast: String?
    @State private var busy: Set<String> = []
    @State private var confirmUnpair = false
    @State private var showMac = false
    @State private var away = false        // can't reach Clutch for a few seconds

    private var state: RemoteState { client.state }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                if away {
                    awayFromMac
                } else if client.hasState && state.macClosed {
                    closedOnMac
                } else {
                    SectionTitle(text: "On your Mac")
                    ScreenPreview(state: state) { cmd in run(cmd) }
                    controls.padding(.top, 10)
                    if let volume = state.volume {
                        VolumeRow(volume: volume) { v in
                            if let err = await client.send(.volume(v)) { show(err) }
                        }
                        .padding(.top, 6).padding(.bottom, -4)
                    }
                    if !state.shown.isEmpty {
                        Text(state.view == "speaker" && state.layout != "1"
                             ? "Tap a game to hear it and make it big. Press and hold to close it."
                             : "Tap a game to hear it. Press and hold to close it.")
                            .font(.system(size: 12)).foregroundStyle(Theme.faint)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 8)
                    }
                    games
                }
                Button("Unpair this iPhone") { confirmUnpair = true }
                    .font(.system(size: 13)).foregroundStyle(Theme.faint).padding(.top, 28).padding(.bottom, 20)
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .onChange(of: client.connected) { _, on in watchConnection(on) }
        .onAppear { watchConnection(client.connected) }
        .overlay(alignment: .bottom) { toastView }
        .sheet(isPresented: $showMac) {
            MacSheet(name: macLabel, state: state, connected: client.connected) { open in
                showMac = false
                run(.window(open))
            }
            .presentationDetents([.height(236)])   // swipe down to dismiss
            .presentationCornerRadius(30)
            .presentationBackground(.ultraThinMaterial)
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
        .confirmationDialog("Unpair this iPhone?", isPresented: $confirmUnpair, titleVisibility: .visible) {
            Button("Unpair", role: .destructive) { client.unpair() }
        } message: {
            Text("You'll need a new code from Clutch to pair again.")
        }
    }

    // MARK: Can't reach the Mac

    // Clutch quit, the Mac is asleep, or the phone left the Wi-Fi: say so, with nothing to
    // tap (Open on Mac can't work). Waits a few seconds so brief reconnects don't flash it.
    private var awayFromMac: some View {
        VStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 48, weight: .light)).foregroundStyle(Theme.faint)
                .padding(.bottom, 6)
            Text("Can\u{2019}t reach Clutch on your Mac").font(.system(size: 20, weight: .semibold))
                .multilineTextAlignment(.center)
            Text("Make sure Clutch is running and your iPhone is on the same Wi-Fi. The remote reconnects by itself.")
                .font(.system(size: 14)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
                .frame(maxWidth: 300)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 56).padding(.bottom, 30)
    }

    private func watchConnection(_ on: Bool) {
        if on { away = false; return }
        Task {
            try? await Task.sleep(for: .seconds(4))
            if !client.connected { away = true }
        }
    }

    // MARK: Closed on the Mac

    private var closedOnMac: some View {
        VStack(spacing: 8) {
            Image(systemName: "display").font(.system(size: 52, weight: .light)).foregroundStyle(Theme.faint)
                .padding(.bottom, 6)
            Text("Clutch is closed on your Mac").font(.system(size: 20, weight: .semibold))
            Text("It's still running in the background. Open its window to pick games from here.")
                .font(.system(size: 14)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
                .frame(maxWidth: 300)
            Button { run(.window(true)) } label: {
                Text("Open on Mac").font(.system(size: 17, weight: .semibold)).foregroundStyle(.black)
                    .frame(maxWidth: 320).frame(height: 50)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 13))
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 56).padding(.bottom, 30)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            Text("Clutch").font(.system(size: 34, weight: .bold)).tracking(-0.3)
            Spacer()
            // The Mac's name: tap for the Mac sheet (close or open Clutch's window)
            Button { showMac = true } label: {
                HStack(spacing: 7) {
                    Circle().fill(client.connected ? Theme.ok : Theme.faint).frame(width: 8, height: 8)
                    Text(client.connected ? macLabel : "Reconnecting…")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.dim)
                }
                .padding(.leading, 12).padding(.trailing, 10).frame(height: 32)
                .background(showMac ? Color.white.opacity(0.18) : Theme.card, in: Capsule())
            }
            .disabled(!client.hasState)
            .accessibilityLabel("\(macLabel): Clutch's window")
        }
        .padding(.top, 6).padding(.horizontal, 2)
    }
    private func shortName(_ n: String) -> String { n.replacingOccurrences(of: "Clutch on ", with: "") }
    private var macLabel: String { state.mac ?? client.macName.map(shortName) ?? "Mac" }

    // MARK: Controls

    private var controls: some View {
        let any = !state.shown.isEmpty
        let single = state.layout == "1"
        let multi = single || (state.shown.count > 1 && state.view != nil)
        return HStack(spacing: 8) {
            HStack(spacing: 0) {
                segment(.one, label: "One game", on: single, enabled: any) { run(.layout("1")) }
                segment(.spot, label: "One big window, the rest small", on: !single && state.view == "speaker",
                        enabled: multi) { run(single ? .layout("2s") : .view("speaker")) }
                segment(.equal, label: "Equal tiles", on: !single && state.view == "gallery",
                        enabled: multi) { run(single ? .layout("2g") : .view("gallery")) }
            }
            .padding(2)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 10))

            // Mute silences everything; Unmute has Clutch bring back the game you heard last
            let latest = state.shown.first?.game?.espnId
            Button { run(state.listening ? .muteAll : .unmute) } label: {
                // Clutch's sound icons: what you hear now; tap to switch
                let unmute = !state.listening && latest != nil
                SoundIcon(muted: unmute)
                    .stroke(Theme.text, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                    .frame(width: 24, height: 24)
                    .padding(.horizontal, 16).frame(height: 38)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 10))
            }
            .accessibilityLabel(!state.listening && latest != nil ? "Unmute" : "Mute")
            .disabled(!state.listening && latest == nil)
            .opacity(!state.listening && latest == nil ? 0.4 : 1)
        }
    }

    private func segment(_ icon: ViewIcon.Kind, label: String, on: Bool, enabled: Bool,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ViewIcon(kind: icon)
                .stroke(on ? .white : Color(white: 0.82),
                        style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                .frame(width: 24, height: 24)
                .frame(maxWidth: .infinity).frame(height: 34)
                .background(on ? Color.white.opacity(0.22) : .clear, in: RoundedRectangle(cornerRadius: 8))
        }
        .disabled(!enabled).opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Games

    @ViewBuilder private var games: some View {
        if !client.hasState {
            ProgressView().tint(Theme.faint).padding(.top, 40)
        } else if state.games.isEmpty {
            Text("No games tonight").foregroundStyle(Theme.faint).padding(.top, 40)
        } else {
            let onScreen = Set(state.cells.compactMap { $0.game?.espnId })
            let hearing = Set(state.cells.filter(\.audio).compactMap { $0.game?.espnId })
            ForEach([("in", "Live"), ("pre", "Later"), ("post", "Final")], id: \.0) { st, title in
                let list = state.games.filter { $0.state == st }
                if !list.isEmpty {
                    SectionTitle(text: "\(title) · \(list.count)")
                    ForEach(list) { g in
                        GameCard(game: g, hearing: hearing.contains(g.id), onScreen: onScreen.contains(g.id),
                                 busy: busy.contains(g.id)) {
                            busy.insert(g.id)
                            run(.open(g.id)) { busy.remove(g.id) }
                        }
                    }
                }
            }
        }
    }

    // MARK: Sending

    private func run(_ cmd: Command, done: (() -> Void)? = nil) {
        Haptics.tap()
        Task {
            if let err = await client.send(cmd) { show(err) }
            try? await Task.sleep(for: .milliseconds(350))
            done?()
        }
    }

    private func show(_ text: String) {
        withAnimation { toast = text }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { if toast == text { toast = nil } }
        }
    }

    @ViewBuilder private var toastView: some View {
        if let toast {
            Text(toast).font(.system(size: 14)).padding(.horizontal, 16).padding(.vertical, 9)
                .background(Color(white: 0.17).opacity(0.95), in: Capsule())
                .padding(.bottom, 24).transition(.opacity)
        }
    }
}

/// Volume of the game you're hearing: a slider, and buttons for small steps. It's yours while
/// you move it (and a moment after); otherwise it follows the Mac.
struct VolumeRow: View {
    let volume: Int
    let send: (Int) async -> Void
    @State private var value = 0.0
    @State private var touched = Date.distantPast
    @State private var sending = false
    @State private var grab: CGFloat?      // where on the ball your finger is

    private static let hold = 1.0
    private var mine: Bool { Date().timeIntervalSince(touched) < Self.hold }

    var body: some View {
        HStack(spacing: 0) {
            step("minus", "Volume down", -10)
            line
            step("plus", "Volume up", 10)
        }
        .frame(height: 48)
        .onAppear { value = Double(volume) }
        .onChange(of: volume) { _, v in if !mine { value = Double(v) } }
        .task(id: touched) {   // once you let go, show what the Mac has
            guard mine else { return }
            try? await Task.sleep(for: .seconds(Self.hold + 0.05))
            if !Task.isCancelled { value = Double(volume) }
        }
    }

    /// A thin line with a basketball for a knob (the system's is much thicker). Drag anywhere on it
    private var line: some View {
        let knob: CGFloat = 34
        return GeometryReader { geo in
            let room = max(1, geo.size.width - knob), x = room * value / 100
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18)).frame(height: 3)
                Capsule().fill(Theme.accent).frame(width: x + knob / 2, height: 3)
                Basketball().frame(width: knob, height: knob)
                    .background(Circle().fill(.black).padding(-2))   // a gap between the ball and the line
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in   // near the ball it moves with your finger; further away it comes to you
                    let start = g.startLocation.x - knob / 2
                    if grab == nil { grab = abs(start - x) <= 30 ? start - x : 0 }
                    set((g.location.x - knob / 2 - (grab ?? 0)) / room * 100)
                }
                .onEnded { _ in grab = nil })
        }
        .accessibilityElement()
        .accessibilityLabel("Volume").accessibilityValue("\(Int(value)) percent")
        .accessibilityAdjustableAction { set(value + ($0 == .increment ? 10 : -10)) }
    }

    private func step(_ icon: String, _ label: String, _ by: Double) -> some View {
        Button { Haptics.tap(); set(value + by) } label: {
            Image(systemName: icon).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.dim)
                .frame(width: 40, height: 48).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private func set(_ v: Double) {
        value = min(100, max(0, v.rounded()))
        touched = Date()
        guard !sending else { return }   // one update on its way at a time, then the latest
        sending = true
        Task {
            var sent: Double
            repeat { sent = value; await send(Int(sent)) } while value != sent && mine
            sending = false
        }
    }
}

/// The volume slider's knob
struct Basketball: View {
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width, size.height) / 40
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            ctx.fill(Path(ellipseIn: CGRect(x: k, y: k, width: 38 * k, height: 38 * k)), with: .color(Color(red: 0.961, green: 0.541, blue: 0.173)))
            var seams = Path(ellipseIn: CGRect(x: 1.2 * k, y: 1.2 * k, width: 37.6 * k, height: 37.6 * k))
            seams.move(to: p(20, 1)); seams.addLine(to: p(20, 39))
            seams.move(to: p(1, 20)); seams.addLine(to: p(39, 20))
            seams.move(to: p(7, 6.5)); seams.addCurve(to: p(7, 33.5), control1: p(15, 14.5), control2: p(15, 25.5))
            seams.move(to: p(33, 6.5)); seams.addCurve(to: p(33, 33.5), control1: p(25, 14.5), control2: p(25, 25.5))
            ctx.stroke(seams, with: .color(Color(red: 0.161, green: 0.078, blue: 0.031)), lineWidth: 2.4 * k)
        }
    }
}

/// Clutch's view icons (ICON.one / spot / equal in index.html), drawn on the same 24 × 24 grid
struct ViewIcon: Shape {
    enum Kind { case one, spot, equal }
    let kind: Kind

    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * k, y: r.minY + y * k) }
        var path = Path(roundedRect: CGRect(origin: p(3, 5), size: CGSize(width: 18 * k, height: 14 * k)),
                        cornerRadius: 2 * k)
        func line(_ a: CGPoint, _ b: CGPoint) { path.move(to: a); path.addLine(to: b) }
        switch kind {
        case .one: break
        case .spot:
            for y in [7.5, 13] {
                path.addRoundedRect(in: CGRect(origin: p(13.5, y), size: CGSize(width: 5 * k, height: 3.5 * k)),
                                    cornerSize: CGSize(width: k, height: k))
            }
        case .equal: line(p(12, 5), p(12, 19)); line(p(3, 12), p(21, 12))
        }
        return path
    }
}

/// Clutch's sound icons (ICON.sound / muted in index.html), on the same 24 × 24 grid
struct SoundIcon: Shape {
    let muted: Bool

    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * k, y: r.minY + y * k) }
        var path = Path()
        path.addLines([p(11, 5), p(6, 9), p(3, 9), p(3, 15), p(6, 15), p(11, 19)])
        path.closeSubpath()
        if muted {
            path.move(to: p(16, 9.5)); path.addLine(to: p(21, 14.5))
            path.move(to: p(21, 9.5)); path.addLine(to: p(16, 14.5))
        } else {
            // The two sound waves: arcs through (15.5, 8.5)-(15.5, 15.5), r 5, and (18.5, 5.5)-(18.5, 18.5), r 9
            for (x, half, radius) in [(15.5, 3.5, 5.0), (18.5, 6.5, 9.0)] as [(CGFloat, CGFloat, CGFloat)] {
                let cx = x - (radius * radius - half * half).squareRoot()
                let a = asin(half / radius)
                path.move(to: p(x, 12 - half))   // start a new stroke, so no line joins it to the speaker
                path.addArc(center: p(cx, 12), radius: radius * k, startAngle: .radians(-Double(a)),
                            endAngle: .radians(Double(a)), clockwise: false)
            }
        }
        return path
    }
}

/// Option A: the Mac sheet. Shows the Mac and what Clutch is doing, and closes Clutch's
/// window (or opens it again when it's closed). The sheet is the confirmation.
struct MacSheet: View {
    let name: String
    let state: RemoteState
    let connected: Bool
    let setOpen: (Bool) -> Void

    private var closed: Bool { state.macClosed }
    private var status: String {
        if !connected { return "Not connected" }
        if closed { return "Clutch\u{2019}s window is closed" }
        let n = state.shown.count
        return n == 0 ? "Clutch open" : "Clutch open \u{00B7} \(n) game\(n == 1 ? "" : "s") on screen"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "display").font(.system(size: 22, weight: .light)).foregroundStyle(Theme.text)
                    .frame(width: 46, height: 46)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    HStack(spacing: 6) {
                        Circle().fill(closed || !connected ? Theme.faint : Theme.ok).frame(width: 7, height: 7)
                        Text(status).font(.system(size: 13)).foregroundStyle(Theme.dim)
                    }
                }
                Spacer()
            }
            if connected {
                Button { setOpen(closed) } label: {
                    HStack(spacing: 8) {
                        if !closed { Image(systemName: "power").font(.system(size: 16, weight: .semibold)) }
                        Text(closed ? "Open on Mac" : "Close Clutch on Mac").font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(closed ? Color.black : Color(red: 1, green: 0.412, blue: 0.38))
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .background(closed ? Theme.accent : Color(red: 1, green: 0.271, blue: 0.227).opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 14))
                }
                .padding(.top, 20)
                .disabled(!connected)
                Text(closed ? "Clutch is still running in the background." : "The games stop. You can open it again from here.")
                    .font(.system(size: 12)).foregroundStyle(Theme.faint).padding(.top, 8)
            } else {
                Text("The remote reconnects by itself while Clutch is running on your Mac.")
                    .font(.system(size: 12)).foregroundStyle(Theme.faint).multilineTextAlignment(.center)
                    .padding(.top, 20)
            }
        }
        .padding(.horizontal, 18).padding(.top, 26)
    }
}
