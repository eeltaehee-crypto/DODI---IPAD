import SwiftUI

@MainActor
struct JournalView: View {
    @EnvironmentObject private var store: AppStore
    var body: some View {
        List {
            Section("우리의 탐험") {
                Text("친구 \(store.archive.characters.count)명 · 성공 \(store.archive.records.count)회 · 단어 \(store.words.count)개")
                if !store.archive.records.isEmpty { Label("첫 탐험 성공!", systemImage: "star.fill").foregroundStyle(.orange) }
                if store.words.count >= 7 { Label("일곱 가지 사물 탐험가", systemImage: "rosette").foregroundStyle(.purple) }
                NavigationLink("캐릭터 도감") { CharacterView() }
            }
            Section("배운 영어") {
                if store.words.isEmpty { Text("친구와 사물을 찾으면 여기에 단어가 모여요.") }
                ForEach(store.words, id: \.self) { word in Text(word.uppercased()).font(.title3.bold()) }
            }
            Section("탐험 기록") {
                ForEach(store.archive.records.reversed()) { record in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(record.word.uppercased()).font(.headline)
                            Text("LEVEL \(record.level) · \(record.input == "speech" ? "말하기" : "터치")").foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(record.date, style: .date)
                        Text(record.date, style: .time)
                    }
                }
            }
        }.navigationTitle("탐험 도감")
    }
}
