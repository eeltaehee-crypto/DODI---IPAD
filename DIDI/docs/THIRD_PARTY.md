# 모델 출처 및 고지

번들 모델: `YOLOv3TinyFP16.mlmodel` (17,769,580 bytes).

Apple [Core ML Models](https://developer.apple.com/machine-learning/models/) 페이지에서 연결한 [모델 파일](https://ml-assets.apple.com/coreml/models/Image/ObjectDetection/YOLOv3Tiny/YOLOv3TinyFP16.mlmodel)을 변경 없이 포함했습니다. 모델 자체 메타데이터의 저자는 Joseph Redmon, Ali Farhadi이며 라이선스 안내는 [pjreddie/darknet](https://github.com/pjreddie/darknet)을 가리킵니다. 해당 프로젝트 LICENSE의 공개 도메인 고지를 `DARKNET-LICENSE.txt`에 원문 보존했습니다. 별도 Ultralytics 패키지나 그 모델은 사용하지 않습니다.

SHA256: `73406178d0f5793d0d5d1e38274acd146a744c2245c9b63a11998a5015925dda`

`DIDI/Models/MODEL_PROVENANCE.json`은 실제 protobuf 파일에서 추출한 입력 크기·클래스·라이선스 메타데이터와 해시를 기록합니다. 416×416 RGB 입력과 NMS 출력의 80개 라벨을 확인했습니다. 앱은 이 중 book, cup, chair, diningtable, teddy bear, bottle, pottedplant만 사용합니다.

TABLE은 식탁, PLANT는 화분 범주에 대응합니다. 모든 종류의 탁자·식물을 인식한다는 뜻이 아닙니다. 모델 크기와 라벨 지원을 확인했지만 이 iPad 앱에서의 정확도·속도·발열은 아직 측정하지 못했습니다.

구현 참고: [Vision 실시간 사물 인식](https://developer.apple.com/documentation/vision/recognizing-objects-in-live-capture), [PencilKit 그림 렌더링](https://developer.apple.com/documentation/pencilkit/pkdrawing-swift.struct/image(from:scale:)), [온디바이스 음성 인식](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportsondevicerecognition).
