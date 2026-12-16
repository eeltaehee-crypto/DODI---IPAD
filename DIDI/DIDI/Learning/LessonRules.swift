import Foundation

enum LessonRules {
    static let objects = ["book", "cup", "chair", "table", "teddy bear", "bottle", "plant"]
    static func normalize(_ text: String) -> String {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }.joined(separator: " ")
    }
    static func accepts(_ text: String, word: String, location: Bool = false) -> Bool {
        let answer = normalize(text)
        if location { return ["here", "it s here", "it is here", "here it is"].contains(answer) }
        return [word, "a \(word)", "it s a \(word)", "it is a \(word)", "this is a \(word)", "i found a \(word)"].contains(answer)
    }
}
