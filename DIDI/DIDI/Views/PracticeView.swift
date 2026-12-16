import SwiftUI

struct PracticeCard: Identifiable {
    let word: String
    let sentence: String
    let symbol: String
    var color: Color = .purple
    var motion: CharacterMotion = .idle
    var id: String { word }
}

@MainActor
struct PracticeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var speech = SpeechService()
    @State private var selected = 0
    private let cards: [PracticeCard] = [
        .init(word: "BOOK", sentence: "What is this? It is a book.", symbol: "book.fill"),
        .init(word: "CUP", sentence: "This is a cup.", symbol: "cup.and.saucer.fill"),
        .init(word: "CHAIR", sentence: "This is a chair.", symbol: "chair.fill"),
        .init(word: "TABLE", sentence: "This is a table.", symbol: "table.furniture.fill"),
        .init(word: "TOY", sentence: "This is my toy.", symbol: "teddybear.fill"),
        .init(word: "RED", sentence: "This is red.", symbol: "circle.fill", color: .red),
        .init(word: "BLUE", sentence: "This is blue.", symbol: "circle.fill", color: .blue),
        .init(word: "YELLOW", sentence: "This is yellow.", symbol: "circle.fill", color: .yellow),
        .init(word: "GREEN", sentence: "This is green.", symbol: "circle.fill", color: .green),
        .init(word: "IN", sentence: "The ball is in the box.", symbol: "shippingbox"),
        .init(word: "ON", sentence: "The ball is on the table.", symbol: "table.furniture.fill"),
        .init(word: "UNDER", sentence: "Where is it? It's under the table.", symbol: "table.furniture.fill"),
        .init(word: "BEHIND", sentence: "The ball is behind the box.", symbol: "shippingbox.fill"),
        .init(word: "JUMP", sentence: "Let's jump!", symbol: "figure.jumprope", motion: .jump),
        .init(word: "RUN", sentence: "Let's run!", symbol: "figure.run", motion: .bounce),
        .init(word: "HIDE", sentence: "Let's hide!", symbol: "eye.slash", motion: .hide),
        .init(word: "FIND", sentence: "Can you find a book?", symbol: "magnifyingglass", motion: .surprise)
    ]
    var body: some View {
        HStack(spacing: 30) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))]) {
                    ForEach(cards.indices, id: \.self) { index in
                        Button(cards[index].word) { selected = index; speech.speak(cards[index].sentence) }
                            .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 60)
                            .background(selected == index ? Color.purple.opacity(0.18) : Color.gray.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }.frame(maxWidth: 360)
            VStack(spacing: 26) {
                illustration(cards[selected]).frame(height: 220)
                Text(cards[selected].word).font(.system(size: 48, weight: .black, design: .rounded))
                Text(cards[selected].sentence).font(.title2).multilineTextAlignment(.center)
                Button("다시 듣기") { speech.speak(cards[selected].sentence) }.buttonStyle(.borderedProminent)
                Text("그림 카드로 연습하는 공간이에요. 실제 사물 찾기는 ‘탐험 시작’에서 할 수 있어요.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.frame(maxWidth: .infinity)
        }.padding(30).navigationTitle("영어 놀이터")
            .onDisappear { speech.stop() }
            .onChange(of: scenePhase) { _, phase in if phase != .active { speech.stop() } }
    }
    @ViewBuilder private func illustration(_ card: PracticeCard) -> some View {
        if ["IN", "ON", "UNDER", "BEHIND"].contains(card.word) {
            ZStack {
                if card.word == "BEHIND" { Circle().fill(.orange).frame(width: 65, height: 65).offset(x: 45, y: -45) }
                Image(systemName: card.symbol).font(.system(size: 130)).foregroundStyle(.teal)
                if card.word != "BEHIND" {
                    Circle().fill(.orange).frame(width: 44, height: 44)
                        .offset(y: card.word == "ON" ? -78 : card.word == "UNDER" ? 44 : 0)
                }
            }
        } else if ["JUMP", "RUN", "HIDE", "FIND"].contains(card.word),
                  let character = store.selected, let image = store.image(for: character.id) {
            CharacterSprite(image: image, motion: card.motion).frame(width: 180, height: 180).id(card.word)
        } else {
            Image(systemName: card.symbol).font(.system(size: 130)).foregroundStyle(card.color)
        }
    }
}
