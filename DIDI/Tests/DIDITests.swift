import XCTest
@testable import DIDI

final class DetectionTests: XCTestCase {
    func testStableRequiresMultipleDetectionsAndElapsedTime() {
        var gate = StabilityGate()
        let box = CGRect(x: 0.2, y: 0.3, width: 0.3, height: 0.3)
        XCTAssertFalse(gate.detect(word: "book", box: box, time: 0))
        XCTAssertFalse(gate.detect(word: "book", box: box, time: 0.25))
        XCTAssertFalse(gate.detect(word: "book", box: box, time: 0.5))
        XCTAssertTrue(gate.detect(word: "book", box: box, time: 0.75))
    }
    func testSwitchingInstancesOrGapsResetsStability() {
        var gate = StabilityGate()
        let a = CGRect(x: 0, y: 0, width: 0.2, height: 0.2)
        let b = CGRect(x: 0.7, y: 0.7, width: 0.2, height: 0.2)
        _ = gate.detect(word: "cup", box: a, time: 0)
        _ = gate.detect(word: "cup", box: a, time: 0.3)
        XCTAssertTrue(gate.detect(word: "cup", box: a, time: 0.6))
        let oldID = gate.id
        XCTAssertFalse(gate.detect(word: "cup", box: b, time: 0.7))
        XCTAssertNotEqual(gate.id, oldID)
        XCTAssertFalse(gate.detect(word: "cup", box: b, time: 3))
    }
    func testTrackingAloneCannotMakeDetectionStable() {
        var gate = StabilityGate()
        let box = CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.5)
        _ = gate.detect(word: "book", box: box, time: 0)
        for _ in 0..<20 { gate.follow(box) }
        XCTAssertFalse(gate.detect(word: "book", box: box, time: 0.7))
    }
    func testAspectFillAndVisionYFlip() {
        let result = DetectionGeometry.screenRect(CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.5),
                                                  image: CGSize(width: 1920, height: 1080), view: CGSize(width: 1024, height: 768))
        XCTAssertEqual(result.minY, 0, accuracy: 0.001)
        XCTAssertEqual(result.height, 384, accuracy: 0.001)
        XCTAssertEqual(result.midX, 512, accuracy: 0.001)
        XCTAssertEqual(result.width, 682.6667, accuracy: 0.01)
    }
    func testDisjointIoUIsZero() {
        XCTAssertEqual(DetectionGeometry.overlap(CGRect(x: 0, y: 0, width: 1, height: 1), CGRect(x: 2, y: 2, width: 1, height: 1)), 0)
    }
}

final class LessonTests: XCTestCase {
    func testWholeUtterancesNotSubstringMatches() {
        XCTAssertTrue(LessonRules.accepts("It's a BOOK!", word: "book"))
        XCTAssertTrue(LessonRules.accepts("teddy bear", word: "teddy bear"))
        XCTAssertFalse(LessonRules.accepts("bookshelf", word: "book"))
        XCTAssertFalse(LessonRules.accepts("not a book", word: "book"))
        XCTAssertFalse(LessonRules.accepts("cup", word: "book"))
        XCTAssertTrue(LessonRules.accepts("Here!", word: "book", location: true))
        XCTAssertFalse(LessonRules.accepts("Nowhere", word: "book", location: true))
    }
    @MainActor func testSuccessCannotRepeatAndNeedsVisibleTarget() {
        let engine = LessonEngine()
        var successes = 0
        engine.begin(level: 5, characterName: "DIDI", speak: { _ in }, onComplete: { _, _, _ in successes += 1 })
        engine.answer("book", input: "touch")
        XCTAssertEqual(successes, 0)
        engine.observe(DetectedObject(id: UUID(), word: "book", confidence: 0.9, box: .zero, imageSize: .zero, stable: true, tracking: false))
        engine.answer("book", input: "touch")
        XCTAssertEqual(engine.stage, .location)
        engine.answer("here", input: "touch")
        engine.answer("here", input: "touch")
        XCTAssertEqual(successes, 1)
        engine.stop()
    }
    @MainActor func testLostObjectDoesNotAwardSuccess() {
        let engine = LessonEngine()
        var successes = 0
        engine.begin(level: 1, characterName: "DIDI", speak: { _ in }, onComplete: { _, _, _ in successes += 1 })
        engine.observe(DetectedObject(id: UUID(), word: "book", confidence: 0.9, box: .zero, imageSize: .zero, stable: true, tracking: false))
        engine.observe(nil)
        engine.answer("book", input: "speech")
        XCTAssertEqual(successes, 0)
        engine.stop()
    }
}

final class StorageTests: XCTestCase {
    @MainActor func testRoundTripAndDeletion() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = AppStore(directory: directory)
        first.settings(level: 2, automatic: false, camera: true, microphone: false)
        first.record(word: "book", level: 2, input: "touch", characterID: UUID())
        let reopened = AppStore(directory: directory)
        XCTAssertEqual(reopened.words, ["book"])
        XCTAssertEqual(reopened.archive.level, 2)
        reopened.deleteAll()
        XCTAssertTrue(AppStore(directory: directory).archive.records.isEmpty)
    }
    @MainActor func testUnreadableArchiveIsNotOverwritten() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("archive.json")
        let invalid = Data("broken archive".utf8)
        try invalid.write(to: url)
        let store = AppStore(directory: directory)
        store.settings(level: 2, automatic: false, camera: true, microphone: false)
        XCTAssertEqual(try Data(contentsOf: url), invalid)
        XCTAssertNotNil(store.error)
    }
}
