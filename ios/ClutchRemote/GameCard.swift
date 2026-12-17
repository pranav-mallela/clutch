import SwiftUI

/// One of tonight's games, like a card in Clutch's scores drawer. Tap to watch it on the Mac.
struct GameCard: View {
    let game: Game
    let hearing: Bool
    let onScreen: Bool
    let busy: Bool
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(spacing: 0) {
                team(.away)
                team(.home)
                HStack {
                    HStack(spacing: 4) {
                        if game.isLive { Circle().fill(Theme.live).frame(width: 6, height: 6) }
                        Text(game.status ?? "").foregroundStyle(game.isLive ? Theme.live : Theme.faint)
                    }
                    Spacer()
                    Text(hearing ? "Listening" : onScreen ? "On screen" : "")
                        .foregroundStyle(hearing ? Theme.accent : Theme.dim)
                }
                .font(.system(size: 13)).padding(.top, 3)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.accent, lineWidth: hearing ? 1.5 : 0))
            .opacity(busy ? 0.6 : 1)
        }
        .buttonStyle(Pressable())
        .padding(.bottom, 8)
        .accessibilityLabel("\(game.name(.away)) at \(game.name(.home)), \(game.status ?? "")")
        .accessibilityHint("Watch it on your Mac with its sound")
    }

    private func team(_ side: Game.Side) -> some View {
        let dim = game.loses(side)
        return HStack(spacing: 10) {
            AsyncImage(url: game.logo(side)) { img in img.resizable().scaledToFit() } placeholder: { Color.clear }
                .frame(width: 24, height: 24)
            Text(game.abbr(side)).font(.system(size: 15, weight: .semibold)).frame(width: 50, alignment: .leading)
                .foregroundStyle(dim ? Theme.faint : Theme.text)
            Text(game.record(side)).font(.system(size: 13)).foregroundStyle(Theme.faint)
            Spacer()
            Text(game.score(side)).font(.system(size: 18, weight: .bold)).monospacedDigit()
                .foregroundStyle(dim ? Theme.faint : Theme.text)
        }
        .frame(height: 28)
    }
}

/// Shrinks a little while pressed, like the cards in Clutch
struct Pressable: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
