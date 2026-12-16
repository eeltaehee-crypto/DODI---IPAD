import SwiftUI

@MainActor
struct CharacterView: View {
    @EnvironmentObject private var store: AppStore
    @State private var motion: CharacterMotion = .idle
    @State private var name = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let selected = store.selected, let image = store.image(for: selected.id) {
                    CharacterSprite(image: image, motion: motion).frame(height: 240)
                        .padding(35).background(.purple.opacity(0.08), in: RoundedRectangle(cornerRadius: 32))
                    HStack {
                        TextField("친구 이름", text: $name).textFieldStyle(.roundedBorder).frame(maxWidth: 300)
                        Button("이름 저장") { store.rename(selected.id, name: name) }.buttonStyle(.borderedProminent)
                    }
                    .onAppear { name = selected.name }
                    .onChange(of: selected.id) { _, _ in name = selected.name }
                    ScrollView(.horizontal) {
                        HStack { ForEach(CharacterMotion.allCases) { item in
                            Button(item.title) { motion = item }.buttonStyle(.bordered)
                        } }
                    }
                    Text("그림 전체의 움직임으로 표현해요. 원본에 눈·입·팔다리를 덧붙이지 않아요.")
                        .foregroundStyle(.secondary)
                } else { ContentUnavailableView("아직 친구가 없어요", systemImage: "pencil.tip", description: Text("그림을 그려 첫 친구를 만들어 주세요.")) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170))]) {
                    ForEach(store.archive.characters) { character in
                        Button { store.select(character.id); name = character.name } label: {
                            VStack {
                                if let image = store.image(for: character.id) { Image(uiImage: image).resizable().scaledToFit().frame(height: 100) }
                                Text(character.name).font(.headline)
                                if character.id == store.archive.selectedID { Text("함께 탐험 중").font(.caption) }
                            }.padding().frame(maxWidth: .infinity)
                                .background(.purple.opacity(0.08), in: RoundedRectangle(cornerRadius: 20))
                        }
                    }
                }
                NavigationLink("새 친구 그리기") { DrawView() }.buttonStyle(.borderedProminent)
            }.padding(30)
        }.navigationTitle("나의 캐릭터")
    }
}
