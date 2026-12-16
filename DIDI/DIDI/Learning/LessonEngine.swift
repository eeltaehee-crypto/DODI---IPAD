import SwiftUI

@MainActor
final class LessonEngine: ObservableObject {
    enum Stage: Equatable { case searching, answering, location, complete }
    @Published private(set) var word = "book"
    @Published private(set) var line = "Can you find a book?"
    @Published private(set) var stage: Stage = .searching
    @Published private(set) var motion: CharacterMotion = .idle
    @Published private(set) var level = 1
    @Published private(set) var targetVisible = false
    private var hintTask: Task<Void, Never>?
    private var index = 0
    private var errors = 0
    private var speaker: ((String) -> Void)?
    private var completed: ((String, Int, String) -> Void)?

    var answers: [String] {
        if stage == .location { return ["Here!", "Hello!"] }
        if level == 1 || errors >= 2 { return [word.capitalized + "!"] }
        if level == 3 || level == 4 {
            return ["It's a \(word).", "It's a \(LessonRules.objects[(index + 1) % LessonRules.objects.count])."]
        }
        return [word.capitalized, LessonRules.objects[(index + 1) % LessonRules.objects.count].capitalized]
    }
    func begin(level: Int, characterName: String, speak: @escaping (String) -> Void,
               onComplete: @escaping (String, Int, String) -> Void) {
        self.speaker = speak; self.completed = onComplete; self.level = level
        stage = .searching; targetVisible = false; errors = 0
        say("Hello! I'm \(characterName). Can you find a \(word)?")
        scheduleHint()
    }
    func observe(_ object: DetectedObject?) {
        targetVisible = object?.stable == true && object?.word == word
        guard targetVisible, stage == .searching else { return }
        stage = .answering
        motion = .popup
        switch level {
        case 1: say("\(word.capitalized)! This is a \(word).")
        case 2: say("You found a \(word)! Tap your friend!")
        case 3: say("This is a \(word). Choose the matching sentence!")
        case 4: say("What is this? Say: It's a \(word).")
        default: say("What is this?")
        }
        scheduleHint()
    }
    func answer(_ text: String, input: String) {
        guard targetVisible, stage == .answering || stage == .location else { return }
        guard LessonRules.accepts(text, word: word, location: stage == .location) else {
            errors += 1; hint(); return
        }
        if level == 5 && stage == .answering {
            stage = .location
            say("Great! Where is the \(word)?")
            scheduleHint()
            return
        }
        stage = .complete; hintTask?.cancel(); motion = .happy
        say("Yes! Great job! You found a \(word)!")
        completed?(word, level, input)
    }
    func tapCharacter() {
        guard targetVisible else { return }
        if level == 2 && stage == .answering { answer(word, input: "touch") }
        else { motion = .wave; repeatLine() }
    }
    func next(level: Int) {
        hintTask?.cancel()
        index = (index + 1) % LessonRules.objects.count
        word = LessonRules.objects[index]; self.level = level
        stage = .searching; targetVisible = false; errors = 0; motion = .idle
        say("Can you find a \(word)?"); scheduleHint()
    }
    func hint() {
        if stage == .searching { say("Find a \(word). Move slowly. \(word.capitalized)!") }
        else if stage == .location { say("Say: Here!") }
        else if stage != .complete { say("Say: \(word.capitalized)!") }
    }
    func repeatLine() { speaker?(line) }
    func stop() { hintTask?.cancel(); targetVisible = false }
    private func say(_ text: String) { line = text; speaker?(text) }
    private func scheduleHint() {
        hintTask?.cancel()
        hintTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(14)) } catch { return }
            self?.hint()
        }
    }
}
