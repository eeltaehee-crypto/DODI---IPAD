# DIDI 0.2 — 통합 개발 버전

아이가 그린 친구를 실제 카메라의 사물 위치에 등장시키고 영어 미션을 진행하는 iPad 네이티브 앱의 소스입니다. 기존 듀얼 카메라 프로젝트를 확장했습니다.

**코드와 모델은 포함되어 있으나, 이 Windows 환경에서는 Xcode 컴파일·시뮬레이터·실제 iPad 실행을 수행하지 못했습니다. 모든 기능의 실제 작동이 검증된 배포 버전은 아닙니다.**

## 연결한 사용 흐름

1. HOME → 그림 그리기: 손가락/Apple Pencil, 색상, 굵기, 지우개, undo/redo, 전체 지우기.
2. 친구 이름을 정하고 저장: 편집 가능한 원본 `.drawing`과 투명 배경 PNG를 로컬 저장.
3. 나의 캐릭터: 친구 선택·이름 변경·9가지 움직임 미리보기.
4. 탐험 시작: 보호자의 카메라 동의, 선택적인 마이크 동의.
5. 후면 카메라 실제 프레임 → 번들 Core ML 탐지 → Vision 추적 → 안정 탐지 후 사물 옆에 캐릭터 등장.
6. 지원 iPad에서는 동시에 전면 PIP 표시. 미지원이면 후면 단독/전면 전환.
7. 영어 질문을 듣고 음성 또는 터치로 대답. 미션 성공 시 단어와 수준·입력 방식·시각만 저장.
8. 도감에서 기록 확인, 보호자 설정에서 난이도·동의 관리 및 자료 삭제.

별도 영어 놀이터는 명사·색상·위치·행동을 그림 카드와 음성으로 연습합니다. 그림 카드 연습과 실제 카메라 사물 탐험을 화면에서 구분합니다.

## Mac에서 실행

1. ZIP을 풀고 `DIDI.xcodeproj`를 Xcode에서 엽니다. 외부 Swift 패키지나 별도의 모델 다운로드는 필요하지 않습니다.
2. DIDI 타깃 → Signing & Capabilities에서 자신의 Team과 고유 Bundle Identifier를 설정합니다. 기본값은 `com.example.DIDI`입니다.
3. 실제 iPad를 연결하고 실행 대상으로 선택합니다. iPadOS 17.0 이상을 대상으로 하며 설치된 OS를 지원하는 Xcode가 필요합니다.
4. Run → 그림 그리기 → 친구 저장 → 탐험 시작 → 보호자 동의 → 시스템 카메라 권한 허용.
5. 처음에는 밝은 곳에서 책을 화면에 크게 비춥니다. 못 찾으면 ‘다른 사물 찾기’로 컵 등 주변에 있는 대상을 선택합니다.
6. ‘진단 보기’에서 실제 프레임 수신량과 탐지 신뢰도·추적 상태를 확인합니다.

Mac에서 서명 없는 빌드 점검:

```sh
xcodebuild -project DIDI.xcodeproj -scheme DIDI -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

XCTest 실행은 Xcode에서 iPad 시뮬레이터를 선택하고 Product → Test를 사용합니다. CLI는 설치된 시뮬레이터 UUID로 실행합니다.

```sh
xcrun simctl list devices available
xcodebuild -project DIDI.xcodeproj -scheme DIDI \
  -destination 'platform=iOS Simulator,id=YOUR_SIMULATOR_UUID' test
```

명령은 아직 실행하지 않았습니다. 시뮬레이터로 실제 듀얼 카메라·인식 성능을 검증할 수 없습니다.

## 기술 및 파일

| 폴더 | 역할 |
|---|---|
| `DIDI/Camera` | AVFoundation 세션, 권한, 전·후면 프리뷰, 실제 프레임 계측 |
| `DIDI/Recognition` | Vision/Core ML 탐지, 추적, 안정성, 화면 좌표 변환 |
| `DIDI/Models` | Apple 배포 YOLOv3TinyFP16 모델과 출처·해시 |
| `DIDI/Character` | 원본 PNG 전체 변형 기반 9가지 움직임 |
| `DIDI/Data` | 원본·PNG·JSON 저장, 기록·설정·삭제 |
| `DIDI/Learning` | 안전한 시나리오, 음성 출력, 온디바이스 음성 입력 |
| `DIDI/Views` | HOME/DRAW/CHARACTER/EXPLORE/JOURNAL/PARENT 및 영어 놀이터 |
| `Tests` | 탐지·좌표·학습·저장 회귀 테스트 |
| `docs` | 단계별 구현 보고, 검증 결과, 실기기 체크리스트, 모델 고지 |

## 현재 한계

- **AR은 사물 옆 등장 방식의 2D 합성입니다.** 정교한 전경 마스크·사물 뒤 가림·3D 월드 앵커는 구현하지 않았습니다. 화면이 바뀌면 카메라 영상에서 다시 탐지·추적합니다.
- TABLE은 식탁, PLANT는 화분 라벨입니다. 모델은 모든 모양의 책·컵 등을 항상 찾지 못하며 정확도·속도는 실기기 측정이 필요합니다.
- Wave/Talk 등은 원본 그림 전체의 움직임입니다. 손·입 분리 또는 새 신체 부위를 생성하지 않습니다.
- 영어 음성 인식은 온디바이스 지원·권한이 있을 때만 실행합니다. 서버로 자동 전환하지 않습니다. 전사 결과를 발음 정확도 점수로 사용하지 않습니다.
- 얼굴 위치 분석은 선택 기능으로 아직 미구현입니다. 전면 영상은 실시간 PIP 및 프레임 수 확인에만 사용합니다.
- 자동 난이도는 성공 5회 후 승급, 오답 2회 후 쉬운 선택지/힌트로 제한됩니다. 자유 대화 모델은 없습니다.
- 앱 아이콘·App Store 제출·배포 서명·법적 보호자 인증은 별도 준비가 필요합니다.

모델 및 구현 참고 출처는 [THIRD_PARTY.md](docs/THIRD_PARTY.md), 실제 수행/미수행 구분은 [VALIDATION.md](docs/VALIDATION.md)를 확인하세요.
