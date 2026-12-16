import SwiftUI

enum CharacterMotion: String, CaseIterable, Identifiable {
    case idle, bounce, wave, jump, happy, surprise, talk, hide, popup
    var id: String { rawValue }
    var title: String {
        switch self {
        case .idle: return "숨 쉬기"
        case .bounce: return "통통"
        case .wave: return "인사"
        case .jump: return "점프"
        case .happy: return "기쁨"
        case .surprise: return "깜짝"
        case .talk: return "말하기"
        case .hide: return "숨기"
        case .popup: return "등장"
        }
    }
}

struct CharacterSprite: View {
    let image: UIImage
    var motion: CharacterMotion = .idle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = max(0, context.date.timeIntervalSince(began))
            let wave = sin(t * 6)
            let hop = abs(sin(t * 4))
            Image(uiImage: image).resizable().scaledToFit()
                .scaleEffect(scale(t: t, wave: wave))
                .rotationEffect(.degrees(reduceMotion ? 0 : rotation(wave)))
                .offset(y: reduceMotion ? 0 : offset(t: t, hop: hop))
                .opacity(motion == .hide ? max(0, 1 - t * 3) : motion == .popup ? min(1, t * 4) : 1)
        }
        .onChange(of: motion) { _, _ in began = Date() }
        .accessibilityLabel("내가 그린 캐릭터: \(motion.title)")
    }
    private func scale(t: Double, wave: Double) -> CGFloat {
        if reduceMotion { return 1 }
        switch motion {
        case .idle: return 1 + sin(t * 2) * 0.025
        case .talk: return 1 + abs(wave) * 0.07
        case .surprise: return 1 + max(0, 1 - t) * 0.25
        case .popup: return min(1, t * 3)
        case .happy: return 1 + abs(wave) * 0.08
        default: return 1
        }
    }
    private func rotation(_ wave: Double) -> Double {
        switch motion { case .wave: return wave * 14; case .happy: return wave * 7; default: return 0 }
    }
    private func offset(t: Double, hop: Double) -> CGFloat {
        switch motion {
        case .bounce: return -hop * 16
        case .jump: return -hop * 48
        case .happy: return -hop * 22
        case .popup: return max(0, 1 - t * 3) * 60
        case .hide: return min(1, t * 3) * 40
        default: return 0
        }
    }
}
