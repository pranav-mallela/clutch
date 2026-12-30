import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Clutch's colours on the Mac (index.html :root), so the remote looks the same
enum Theme {
    static let accent = Color(red: 1.0, green: 0.498, blue: 0.118)   // #ff7f1e: the game you're hearing
    static let text = Color(red: 0.961, green: 0.961, blue: 0.969)   // #f5f5f7
    static let dim = Color(red: 0.682, green: 0.682, blue: 0.698)    // #aeaeb2
    static let faint = Color(red: 0.557, green: 0.557, blue: 0.576)  // #8e8e93
    static let live = Color(red: 1.0, green: 0.42, blue: 0.42)       // #ff6b6b
    static let card = Color.white.opacity(0.07)
    static let tile = Color(red: 0.11, green: 0.11, blue: 0.118)     // #1c1c1e
    static let floatingTile = Color(red: 0.173, green: 0.173, blue: 0.18)   // #2c2c2e: a small game on the big one
    static let screen = Color(red: 0.047, green: 0.047, blue: 0.051) // #0c0c0d
    static let ok = Color(red: 0.188, green: 0.82, blue: 0.345)      // #30d158
}

enum Haptics {
    static func tap() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
    static func heavy() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }
}

/// Section heading, like "Live · 2"
struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.dim)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4).padding(.top, 20).padding(.bottom, 8)
    }
}
