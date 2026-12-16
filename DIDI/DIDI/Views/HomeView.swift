import SwiftUI

@MainActor
struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showConsent = false
    @State private var showExplore = false
    @State private var startAfterConsent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    HStack {
                        Text("DIDI").font(.system(size: 44, weight: .black, design: .rounded)).foregroundStyle(.purple)
                        Spacer()
                        NavigationLink { ParentView() } label: { Label("보호자", systemImage: "lock.shield") }
                    }
                    HStack(spacing: 40) {
                        VStack(alignment: .leading, spacing: 20) {
                            Text("내가 그린 친구와\n세상을 탐험해요!").font(.system(size: 42, weight: .bold, design: .rounded))
                            Text("그리고, 찾고, 영어로 말해요.").font(.title2).foregroundStyle(.secondary)
                            Button { showConsent = true } label: {
                                Label("탐험 시작", systemImage: "sparkles").font(.title2.bold()).padding(14)
                            }.buttonStyle(.borderedProminent).tint(.purple).disabled(store.selected == nil)
                            if store.selected == nil { Text("먼저 그림을 그려 친구를 만들어 주세요.").font(.headline) }
                        }
                        Spacer()
                        if let selected = store.selected, let image = store.image(for: selected.id) {
                            VStack {
                                CharacterSprite(image: image).frame(width: 260, height: 230)
                                Text(selected.name).font(.title2.bold())
                            }
                        } else {
                            Image(systemName: "pencil.and.scribble").font(.system(size: 110)).foregroundStyle(.purple.opacity(0.6))
                                .frame(width: 260, height: 230)
                        }
                    }.padding(30).background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 32))
                    HStack(spacing: 16) {
                        NavigationLink { DrawView() } label: { tile("그림 그리기", icon: "paintbrush.pointed.fill", color: .pink) }
                        NavigationLink { CharacterView() } label: { tile("나의 캐릭터", icon: "star.fill", color: .orange) }
                        NavigationLink { JournalView() } label: { tile("탐험 도감", icon: "book.closed.fill", color: .teal) }
                        NavigationLink { PracticeView() } label: { tile("영어 놀이터", icon: "text.bubble.fill", color: .blue) }
                    }
                    Text("LEVEL \(store.archive.level) · 배운 단어 \(store.words.count)개 · 탐험 성공 \(store.archive.records.count)회")
                        .font(.headline).foregroundStyle(.secondary)
                }.padding(30)
            }
            .background(Color(red: 1, green: 0.97, blue: 0.89))
            .navigationTitle("DIDI").navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showConsent, onDismiss: {
            if startAfterConsent { startAfterConsent = false; showExplore = true }
        }) { ExplorationConsentView { startAfterConsent = true; showConsent = false } }
        .fullScreenCover(isPresented: $showExplore) { ExploreView().environmentObject(store).storeErrors(store) }
        .storeErrors(store)
    }
    private func tile(_ text: String, icon: String, color: Color) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.largeTitle)
            Text(text).font(.title3.bold())
        }.foregroundStyle(color).frame(maxWidth: .infinity).padding(.vertical, 28)
            .background(.white, in: RoundedRectangle(cornerRadius: 24))
    }
}

@MainActor
private struct ExplorationConsentView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var camera = false
    @State private var microphone = false
    let proceed: () -> Void
    var body: some View {
        NavigationStack {
            Form {
                Section("보호자와 함께 확인해 주세요") {
                    Text("주변 사물과 아이의 모습을 iPad에서 실시간으로 표시합니다. 영상·얼굴·음성은 저장하거나 외부 서버로 전송하지 않습니다.")
                    Text("그림·캐릭터·배운 단어만 이 iPad에 저장합니다. 보호자 화면에서 삭제할 수 있습니다.")
                    Toggle("이번 탐험의 카메라 사용에 동의합니다", isOn: $camera)
                    Toggle("기기 내 영어 음성 인식에도 동의합니다 (선택)", isOn: $microphone)
                    Text("음성 인식이 지원되지 않거나 동의하지 않아도 터치로 학습할 수 있어요.")
                }
                Button("동의하고 탐험 시작") {
                    store.settings(level: store.archive.level, automatic: store.archive.autoLevel, camera: camera, microphone: microphone)
                    if store.archive.cameraConsent { proceed() }
                }.disabled(!camera)
            }.font(.title3).navigationTitle("카메라·마이크 동의")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } } }
        }
    }
}

@MainActor
extension View {
    func storeErrors(_ store: AppStore) -> some View {
        alert("저장소 안내", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("확인") { store.error = nil }
        } message: { Text(store.error ?? "") }
    }
}
