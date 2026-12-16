import SwiftUI

@MainActor
struct ExploreView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var camera = CameraModel()
    @StateObject private var speech = SpeechService()
    @StateObject private var lesson = LessonEngine()
    @State private var showDiagnostics = false
    @State private var showParent = false
    @State private var active = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                CameraPreview(layer: camera.mode == .front ? camera.engine.frontLayer : camera.engine.rearLayer,
                              orientationChanged: camera.engine.setOrientation).id(camera.mode)
                if camera.running && camera.mode != .front {
                    objectOverlay(size: geometry.size)
                }
                if !camera.running {
                    Color(red: 0.12, green: 0.13, blue: 0.22)
                    VStack(spacing: 14) {
                        Image(systemName: "camera.fill").font(.system(size: 48))
                        Text(camera.message).font(.title3).multilineTextAlignment(.center).frame(maxWidth: 600)
                        if camera.busy { ProgressView().tint(.white) }
                    }.foregroundStyle(.white).offset(y: -60)
                }
                VStack {
                    HStack(alignment: .top) {
                        Button { stopAll(); dismiss() } label: { Label("홈", systemImage: "house.fill") }
                            .buttonStyle(.borderedProminent).tint(.purple)
                        Button("모두 끄기", role: .destructive, action: stopAll).buttonStyle(.borderedProminent).tint(.red)
                        Button { stopAll(); showParent = true } label: { Label("보호자", systemImage: "lock.shield") }
                            .buttonStyle(.borderedProminent).tint(.gray)
                        Spacer()
                        if camera.mode == .dual {
                            ZStack(alignment: .bottomLeading) {
                                CameraPreview(layer: camera.engine.frontLayer, orientationChanged: camera.engine.setOrientation)
                                if !camera.running { Color.black }
                                Text(camera.running ? "나의 모습" : "카메라 꺼짐").padding(8).background(.black.opacity(0.6))
                            }.frame(width: 200, height: 112)
                                .clipShape(RoundedRectangle(cornerRadius: 20))
                                .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white, lineWidth: 3))
                        }
                    }
                    Spacer()
                    dialoguePanel
                }.padding(18).foregroundStyle(.white)
            }.clipped()
        }
        .ignoresSafeArea()
        .task { startAll() }
        .onDisappear(perform: stopAll)
        .onChange(of: scenePhase) { _, phase in
            // System permission dialogs briefly make the scene inactive; only background stops the session.
            if phase == .background { stopAll() }
        }
        .onChange(of: camera.running) { _, running in
            if !running { speech.stop(); lesson.stop() }
        }
        .onChange(of: camera.busy) { _, busy in
            if !busy && !camera.running { active = false; speech.stop(); lesson.stop() }
        }
        .onChange(of: camera.detected) { _, object in
            if active && camera.running { lesson.observe(object) }
        }
        .onChange(of: store.archive.cameraConsent) { _, allowed in if !allowed { stopAll() } }
        .onChange(of: store.archive.microphoneConsent) { _, allowed in if !allowed { speech.stop() } }
        .sheet(isPresented: $showParent) {
            NavigationStack { ParentView().toolbar { ToolbarItem(placement: .confirmationAction) { Button("닫기") { showParent = false } } } }
        }
    }

    @ViewBuilder
    private func objectOverlay(size: CGSize) -> some View {
        if let object = camera.detected, object.word == lesson.word {
            let rect = DetectionGeometry.screenRect(object.box, image: object.imageSize, view: size)
            RoundedRectangle(cornerRadius: 10).stroke(object.stable ? Color.yellow : Color.white.opacity(0.7), lineWidth: 3)
                .frame(width: rect.width, height: rect.height).position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
            Text(object.stable ? object.word.uppercased() : "잠깐만, 찾고 있어요…")
                .font(.headline.bold()).padding(8).background(.black.opacity(0.65), in: Capsule())
                .foregroundStyle(.white).position(x: min(size.width - 110, max(110, rect.midX)), y: max(155, rect.minY - 24))
            if object.stable, let selected = store.selected, let image = store.image(for: selected.id) {
                let side: CGFloat = min(170, max(100, rect.width * 0.7))
                let right = rect.maxX + side / 2
                let x = right < size.width - 12 ? right : max(side / 2 + 12, rect.minX - side / 2)
                CharacterSprite(image: image, motion: speech.speaking ? .talk : lesson.motion)
                    .frame(width: side, height: side)
                    .position(x: min(size.width - side / 2, x), y: max(180, min(size.height - 270, rect.midY)))
                    .id(object.id).onTapGesture { lesson.tapCharacter() }
                    .accessibilityAddTraits(.isButton)
            }
        }
    }

    private var dialoguePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("LEVEL \(lesson.level) · FIND \(lesson.word.uppercased())").font(.headline).foregroundStyle(.yellow)
                Spacer()
                if !camera.supportsDual { Text("이 기기는 단독 카메라 모드로 탐험해요.").font(.caption) }
            }
            Text(lesson.line).font(.title2.bold()).lineLimit(2).minimumScaleFactor(0.7)
            if camera.mode == .front { Text("사물을 찾으려면 후면 카메라로 전환해 주세요.") }
            else if !lesson.targetVisible && camera.running { Text(camera.recognitionStatus).font(.subheadline) }
            HStack {
                if lesson.stage == .complete {
                    Button("다음 미션") {
                        speech.stop(); lesson.next(level: store.archive.level); camera.engine.setTarget(lesson.word)
                    }.buttonStyle(.borderedProminent).tint(.purple).disabled(!active || !camera.running)
                } else if lesson.stage != .searching {
                    ForEach(lesson.answers, id: \.self) { answer in
                        Button(answer) { speech.stop(); lesson.answer(answer, input: "touch") }
                            .buttonStyle(.borderedProminent).tint(.purple).disabled(!lesson.targetVisible || !camera.running)
                    }
                }
                Button { speech.stop(); lesson.repeatLine() } label: { Label("다시 듣기", systemImage: "speaker.wave.2.fill") }
                    .disabled(!active || !camera.running)
                Button("힌트") { speech.stop(); lesson.hint() }.disabled(!active || !camera.running)
                Button {
                    if speech.listening || speech.preparing { speech.stop() }
                    else { speech.listen(consent: store.archive.microphoneConsent, expected: [lesson.word, "Here"]) { lesson.answer($0, input: "speech") } }
                } label: {
                    Label(speech.listening ? "듣기 중지" : speech.preparing ? "준비 중" : "말하기", systemImage: speech.listening ? "mic.fill" : "mic")
                }.disabled(!active || !camera.running || !lesson.targetVisible || lesson.stage == .complete)
                Spacer()
            }.buttonStyle(.bordered)
            if !speech.message.isEmpty { Text(speech.message).font(.subheadline).foregroundStyle(.yellow) }
            HStack {
                ForEach(CameraMode.allCases.filter { $0 != .dual || camera.supportsDual }) { mode in
                    Button(mode.title) {
                        stopAll(); camera.mode = mode; startAll()
                    }.disabled(camera.busy || !store.archive.cameraConsent)
                }
                if !camera.running { Button("다시 시작", action: startAll).disabled(camera.busy || !store.archive.cameraConsent || store.selected == nil) }
                Button(showDiagnostics ? "진단 접기" : "진단 보기") { showDiagnostics.toggle() }
                if lesson.stage == .searching {
                    Button("다른 사물 찾기") {
                        lesson.next(level: store.archive.level); camera.engine.setTarget(lesson.word)
                    }.disabled(!active || !camera.running)
                }
            }.font(.subheadline).buttonStyle(.bordered)
            if showDiagnostics {
                Text(camera.diagnostics).font(.caption)
                Text(String(format: "후면 %d / %.1f fps · 전면 %d / %.1f fps", camera.rearFrames, camera.rearFPS, camera.frontFrames, camera.frontFPS)).font(.caption)
                if let object = camera.detected { Text(String(format: "탐지 신뢰도 %.2f · %@", object.confidence, object.tracking ? "추적 중" : "탐지 갱신")).font(.caption) }
            }
        }.padding(18).background(.black.opacity(0.80), in: RoundedRectangle(cornerRadius: 24))
    }
    private func startAll() {
        guard store.archive.cameraConsent, let character = store.selected else { return }
        active = true
        camera.engine.setTarget(lesson.word)
        camera.start()
        lesson.begin(level: store.archive.level, characterName: character.name,
                     speak: { speech.speak($0) }, onComplete: { word, level, input in
            store.record(word: word, level: level, input: input, characterID: character.id)
        })
    }
    private func stopAll() { active = false; lesson.stop(); speech.stop(); camera.stop() }
}
