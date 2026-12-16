# DIDI 단계별 구현 보고

2026-12-16 / 신규 네이티브 프로젝트 0.2.

사용자의 추가 요청에 따라 PHASE 2 소스를 유지하고 후속 기능을 순서대로 확장했습니다. 실기기 기술 검증 대기는 그대로 남아 있으며 이후 코드 구현을 진행했다는 이유로 PHASE 2 또는 전체 개발을 완료 처리하지 않습니다.

## 데이터 흐름

`DRAW → PKDrawing 원본 + 투명 PNG → AppStore → 선택한 캐릭터`

`AVCaptureMultiCamSession → 실제 후면 CMSampleBuffer → YOLOv3TinyFP16/Vision → 안정성 검사 → Vision 객체 추적 → aspect-fill 좌표 변환 → 선택한 PNG 표시`

`안정 탐지 → LessonEngine → 영어 음성·자막 → 로컬 Speech 또는 터치 → 정답 판정 → 로컬 학습 기록`

전면 카메라는 별도 실제 프리뷰 포트로 PIP에 연결합니다. 얼굴 픽셀은 저장·전송하지 않습니다. 런타임 네트워크 클라이언트와 서버 API 키가 없습니다.

## PHASE 1 — 설계

- 구현: SwiftUI 네이티브 iPad 앱, 가로 모드, Apple 기본 프레임워크 중심 구성.
- 파일: `DIDIApp.swift`, Xcode 프로젝트, plist.
- 테스트: 프로젝트 참조·plist 정적 검사 통과. Xcode 미실행.
- 미완성: 배포 서명 및 App Store 준비.

## PHASE 2 — 듀얼 카메라

- 구현: 지원 기기/조합/포맷 확인, 후면 전체 화면·전면 PIP, 단독 전환, 권한 거부 및 정지, 수신 프레임 계측.
- 파일: `CameraEngine`, `CameraModel`, `CameraPreview`, `CameraTypes`, `FrameMeter`.
- 기술: AVFoundation. 그래프 구성·start/stop은 직렬 큐, UI 상태는 메인 액터.
- 테스트: 소스 구문 및 프로젝트 등록 확인. 실제 카메라·회전·발열 미검증.
- 다음: 지원·미지원 iPad에서 체크리스트 실행.

## PHASE 3 — 그림

- 구현: 자유 드로잉, 팔레트/색 선택, 굵기, 지우개, undo/redo, 전체 지우기, 이름, 원본·투명 PNG 저장.
- 파일: `DrawView`, `AppStore`.
- 기술: PencilKit, PNG, 앱 전용 Application Support. 긴 이름 제한·빈 그림 거절·실패 안내.
- 테스트: 구문 검사, 저장 회귀 테스트 작성. 드로잉/PNG iOS 런타임 테스트 미실행.
- 미완성: 기존 그림을 다시 여는 편집 UI 및 자동 배경 제거는 제공하지 않음. 원본 파일은 보존.
- 다음: 손가락·Pencil 및 PNG 알파/색상 실기기 확인.

## PHASE 4 — 캐릭터

- 구현: Idle/Bounce/Wave/Jump/Happy/Surprise/Talk/Hide/Pop-up, 이름 변경·캐릭터 선택·미리보기.
- 파일: `CharacterSprite`, `CharacterView`.
- 기술: SwiftUI TimelineView, 원본 스프라이트의 위치/회전/크기/투명도 변화. Reduce Motion 대응.
- 테스트: 구문 검사. 실제 애니메이션·레이아웃 미실행.
- 미완성: 부위별 리깅·입 분리. 원본에 임의의 부위를 추가하지 않음.

## PHASE 5 — 실제 사물 인식

- 구현: 번들 모델 로딩, 실제 후면 샘플에서 7개 클래스 탐지, 신뢰도 0.45 이상, 최소 3회/0.6초 안정 조건, 동일 종류의 다른 물체로 점프할 때 초기화, Vision 추적.
- 파일: `ObjectDetector`, `DetectionGeometry`, `FrameMeter`, `CameraEngine`, 모델 파일.
- 기술: Core ML, VNCoreMLRequest, VNTrackObjectRequest. 일반 상태 추론 최대 4 Hz, 추적 최대 12 Hz. 열 상태 fair에서 추론 최대 약 1.7 Hz. 늦은 프레임 폐기.
- 테스트: 실제 모델 protobuf 구조·NMS·라벨·해시 확인. 안정성 단위 테스트 작성. Core ML 예측 실행/정확도·지연·발열 미측정.
- 다음: 책·컵·의자·식탁·곰 인형·병·화분별 실제 탐지 측정.

## PHASE 6 — 합성

- 구현: 회전된 입력 픽셀 기준 Vision 좌표 → 프리뷰 aspect-fill 좌표, 안정 탐지 후 사물 옆 캐릭터 등장, 추적 갱신·손실 시 숨김, 0.8초 결과 만료.
- 파일: `DetectionGeometry`, `ExploreView`, `CameraModel`.
- 기술: SwiftUI 레이어 합성. 프리뷰와 오버레이가 동일 GeometryReader 영역을 사용.
- 테스트: 좌표 변환·사물 교체·추적만으로 성공 금지 테스트 작성. 실제 회전 정합 미검증.
- 미완성: 전경 분할 마스크·사물 뒤 가림·3D 공간 고정. 이것을 구현했다고 표시하지 않음.

## PHASE 7 — 영어 상호작용

- 구현: 레벨 1 단어/2 찾기·터치/3 문장 선택/4 영어 대답/5 질문·위치 대답, 반복 듣기, 14초 무응답 힌트, 오답 시 단순화, 음성 입력 실패 시 터치 대체.
- 파일: `LessonEngine`, `LessonRules`, `SpeechService`, `PracticeView`, `ExploreView`.
- 기술: AVSpeechSynthesizer, AVAudioEngine, Speech. 지원 확인 후 requiresOnDeviceRecognition만 허용. 최대 7초 음성 입력, 정지/중단 시 요청·탭 제거, 이전 권한 응답 무효화.
- 테스트: 정답 정규화·부정문/부분문자열 거부·중복 성공/추적 손실 처리 테스트 작성. 음성 실기기 미실행.
- 미완성: 전문 발음 평가·자유 AI 대화. 영어 놀이터의 위치 그림은 교육용 도식이며 실제 카메라 공간 관계를 추론하지 않음.

## PHASE 8 — 기록·보호자

- 구현: 캐릭터 도감, 단어 목록, 탐험 시각·레벨·입력 방식 기록, 성취, 동의·레벨·자동 승급 설정, 기록 또는 전체 자료 삭제.
- 파일: `AppStore`, `HomeView`, `JournalView`, `ParentView`.
- 기술: Codable JSON, atomic 쓰기, 파일 보호, 백업 제외. 읽기 실패한 저장 자료를 빈 기본값으로 덮어쓰지 않음.
- 테스트: 저장 재열기·삭제·손상 자료 보존 XCTest 작성. 테스트 실행은 미수행.
- 미완성: 보호자 문제 풀이와 동의는 접근 제한용이며 법적 신원 인증이 아님.

## PHASE 9 — 통합 검증

- 수행: Swift 전체 구문 검사, Xcode 프로젝트 그래프/소스/모델/테스트 등록 검사, plist/scheme XML, 모델 해시·클래스, ZIP 무결성.
- 미수행: Xcode 빌드, XCTest 실행, 시뮬레이터 화면, iPad 카메라·인식·그림·음성·장시간 통합 실행.
- 다음: Mac에서 먼저 컴파일 및 테스트, 이후 실제 iPad에서 전체 흐름 검증. 문제가 나오면 해당 기기/OS·로그를 기준으로 수정해야 함.

각 단계의 “구현”은 코드 작성 범위를 뜻합니다. 현재 환경에서 전체 기능 작동을 보장하거나 실기기 검증 완료를 주장하지 않습니다.
