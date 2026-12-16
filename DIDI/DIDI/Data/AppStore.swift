import Foundation
import PencilKit
import SwiftUI

struct DidiCharacter: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var created: Date
}

struct LearningEntry: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var word: String
    var level: Int
    var characterID: UUID
    var input: String
}

struct LocalArchive: Codable {
    var characters: [DidiCharacter] = []
    var selectedID: UUID?
    var records: [LearningEntry] = []
    var level = 1
    var autoLevel = true
    var cameraConsent = false
    var microphoneConsent = false
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var archive = LocalArchive()
    @Published var error: String?
    private let root: URL
    private var images: [UUID: UIImage] = [:]
    private var readable = true

    var selected: DidiCharacter? { archive.characters.first { $0.id == archive.selectedID } }
    var words: [String] { Array(Set(archive.records.map(\.word))).sorted() }

    init(directory: URL? = nil) {
        root = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DIDI", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            var url = root
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
            let index = root.appendingPathComponent("archive.json")
            if FileManager.default.fileExists(atPath: index.path) {
                archive = try JSONDecoder().decode(LocalArchive.self, from: Data(contentsOf: index))
            }
        } catch {
            readable = false // Never overwrite an unreadable archive with empty defaults.
            self.error = "저장된 자료를 열지 못했습니다. 원본은 보존합니다. \(error.localizedDescription)"
        }
    }

    func image(for id: UUID) -> UIImage? {
        if let image = images[id] { return image }
        let image = UIImage(contentsOfFile: folder(id).appendingPathComponent("character.png").path)
        images[id] = image
        return image
    }

    @discardableResult
    func save(drawing: PKDrawing, name: String) -> Bool {
        guard !drawing.strokes.isEmpty, !drawing.bounds.isEmpty else {
            error = "친구를 먼저 그려 주세요."; return false
        }
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        let character = DidiCharacter(id: UUID(), name: clean.isEmpty ? "DIDI" : clean, created: Date())
        let bounds = drawing.bounds.insetBy(dx: -12, dy: -12)
        // PKDrawing renders ink only, not the white canvas. Preserve the editable original.
        let scale = min(2, 2048 / max(bounds.width, bounds.height))
        let image = drawing.image(from: bounds, scale: scale)
        guard let png = image.pngData() else { error = "PNG를 만들지 못했습니다."; return false }
        do {
            guard readable else { throw StoreFailure.unreadable }
            let directory = folder(character.id)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try drawing.dataRepresentation().write(to: directory.appendingPathComponent("original.drawing"), options: [.atomic, .completeFileProtection])
            try png.write(to: directory.appendingPathComponent("character.png"), options: [.atomic, .completeFileProtection])
            var next = archive
            next.characters.append(character)
            next.selectedID = character.id
            try persist(next)
            images[character.id] = image
            return true
        } catch {
            try? FileManager.default.removeItem(at: folder(character.id))
            self.error = "그림을 저장하지 못했습니다. \(error.localizedDescription)"
            return false
        }
    }

    func select(_ id: UUID) { update { $0.selectedID = id } }
    func rename(_ id: UUID, name: String) {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        guard !clean.isEmpty else { return }
        update { value in
            if let index = value.characters.firstIndex(where: { $0.id == id }) { value.characters[index].name = clean }
        }
    }
    func settings(level: Int, automatic: Bool, camera: Bool, microphone: Bool) {
        update { $0.level = min(5, max(1, level)); $0.autoLevel = automatic
            $0.cameraConsent = camera; $0.microphoneConsent = microphone }
    }
    func record(word: String, level: Int, input: String, characterID: UUID) {
        update { value in
            value.records.append(LearningEntry(word: word, level: level, characterID: characterID, input: input))
            if value.autoLevel {
                let successes = value.records.filter { $0.level == value.level }.count
                if successes > 0 && successes % 5 == 0 { value.level = min(5, value.level + 1) }
            }
        }
    }
    func clearRecords() { update { $0.records = [] } }
    func deleteAll() {
        do {
            // Fixed app-private directory only. No shared documents or camera media.
            for file in try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
                try FileManager.default.removeItem(at: file)
            }
            readable = true
            try persist(LocalArchive())
            images.removeAll()
        } catch { self.error = "자료 삭제를 완료하지 못했습니다. \(error.localizedDescription)" }
    }
    private func folder(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }
    private func update(_ mutate: (inout LocalArchive) -> Void) {
        var next = archive
        mutate(&next)
        do { try persist(next) } catch { self.error = "저장하지 못했습니다. \(error.localizedDescription)" }
    }
    private func persist(_ value: LocalArchive) throws {
        guard readable else { throw StoreFailure.unreadable }
        try JSONEncoder().encode(value).write(to: root.appendingPathComponent("archive.json"), options: [.atomic, .completeFileProtection])
        archive = value
    }
    private enum StoreFailure: LocalizedError {
        case unreadable
        var errorDescription: String? { "기존 저장 자료를 확인하거나 보호자 화면에서 초기화해 주세요." }
    }
}
