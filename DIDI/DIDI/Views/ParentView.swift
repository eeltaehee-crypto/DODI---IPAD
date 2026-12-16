import SwiftUI
import AVFoundation
import Speech

@MainActor
struct ParentView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var unlocked = false
    @State private var answer = ""
    @State private var left = Int.random(in: 12...29)
    @State private var right = Int.random(in: 11...23)
    @State private var confirmDelete = false
    @State private var cameraStatus = ""
    @State private var microphoneStatus = ""
    var body: some View {
        Group {
            if !unlocked {
                VStack(spacing: 22) {
                    Image(systemName: "lock.shield.fill").font(.system(size: 60)).foregroundStyle(.purple)
                    Text("보호자께서 풀어 주세요").font(.largeTitle.bold())
                    Text("\(left) + \(right) = ?").font(.title)
                    TextField("정답", text: $answer).keyboardType(.numberPad).textFieldStyle(.roundedBorder).frame(width: 200)
                    Button("보호자 설정 열기") { unlocked = true }.buttonStyle(.borderedProminent)
                        .disabled(Int(answer) != left + right)
                    Text("간단한 접근 제한이며 보호자 신원 인증 수단은 아닙니다.").foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Form {
                    Section("카메라·마이크") {
                        Toggle("카메라 사용 동의", isOn: Binding(get: { store.archive.cameraConsent }, set: { save(camera: $0) }))
                        Toggle("온디바이스 음성 입력 동의", isOn: Binding(get: { store.archive.microphoneConsent }, set: { save(microphone: $0) }))
                        Text("시스템 카메라 권한: \(cameraStatus)")
                        Text("시스템 마이크 권한: \(microphoneStatus)")
                        Text("시스템 권한 변경은 iPad 설정 → DIDI에서 할 수 있습니다. 탐험 화면의 ‘모두 끄기’는 카메라와 마이크·음성을 함께 중지합니다.")
                    }
                    Section("학습") {
                        Stepper("현재 LEVEL \(store.archive.level)", value: Binding(get: { store.archive.level }, set: { save(level: $0) }), in: 1...5)
                        Toggle("성공 5회마다 다음 수준으로", isOn: Binding(get: { store.archive.autoLevel }, set: { save(automatic: $0) }))
                        Text("두 번 틀리면 선택지를 줄이고 쉬운 힌트를 제공합니다. 말하기 점수나 감정 평가는 하지 않습니다.")
                        Text("배운 단어 \(store.words.count)개 · 완료한 미션 \(store.archive.records.count)회")
                        NavigationLink("학습 기록 보기") { JournalView() }
                    }
                    Section("개인정보") {
                        Text("그림 원본·PNG·캐릭터 이름·단어별 성공 기록은 앱 전용 저장소에만 저장합니다. 이 저장소는 기기 백업에서 제외합니다. 얼굴과 음성, 인식 문장 원문은 저장하지 않습니다.")
                        Button("학습 기록만 지우기", role: .destructive) { store.clearRecords() }
                        Button("모든 그림과 기록 삭제", role: .destructive) { confirmDelete = true }
                    }
                    Section("현재 기술 범위") {
                        Text("사물 옆 등장 방식의 2D 합성입니다. 물체 뒤의 정교한 가림과 3D 공간 고정은 아직 지원하지 않습니다.")
                        Text("TABLE은 모델의 식탁 클래스, PLANT는 화분 클래스입니다. 밝기·각도·가림에 따라 놓칠 수 있습니다.")
                    }
                }.font(.title3)
            }
        }
        .navigationTitle("보호자 설정").onAppear(perform: refresh)
        .onChange(of: scenePhase) { _, value in if value == .active { refresh() } }
        .confirmationDialog("모든 그림과 기록을 삭제할까요? 복구할 수 없습니다.", isPresented: $confirmDelete) {
            Button("모두 삭제", role: .destructive) { store.deleteAll() }
        }
    }
    private func save(level: Int? = nil, automatic: Bool? = nil, camera: Bool? = nil, microphone: Bool? = nil) {
        store.settings(level: level ?? store.archive.level, automatic: automatic ?? store.archive.autoLevel,
                       camera: camera ?? store.archive.cameraConsent, microphone: microphone ?? store.archive.microphoneConsent)
    }
    private func refresh() {
        cameraStatus = AVCaptureDevice.authorizationStatus(for: .video) == .authorized ? "허용됨" : "허용되지 않음 또는 아직 요청하지 않음"
        microphoneStatus = AVAudioSession.sharedInstance().recordPermission == .granted ? "허용됨" : "허용되지 않음 또는 아직 요청하지 않음"
    }
}
