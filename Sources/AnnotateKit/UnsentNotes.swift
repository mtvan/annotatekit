// Notes that haven't been sent, kept on disk so they survive the app being reinstalled, killed or
// crashing. In memory alone, installing a new build wiped them.
// The controller hands over a snapshot shortly after every change, the note being typed included.
// Files go to Application Support, not `.annotate`: the Mac copies that folder, and in the Simulator
// every device shares the project's one.

#if DEBUG && canImport(UIKit)
#if canImport(AnnotateCore) // the CocoaPods build compiles AnnotateCore into this module
import AnnotateCore
#endif
import UIKit

/// `@unchecked` for the UIImages, as in `SendJob`: immutable and safe to use from any thread.
struct UnsentNotes: @unchecked Sendable {
    struct Screen {
        let index: Int
        let capturedAt: Date
        let image: UIImage
        let thumbnail: [UInt8]?
        let elements: [ScreenElement]?
    }

    struct Attachment {
        let id: UUID
        let image: UIImage
    }

    var annotations: [Annotation] = []
    /// Only the screens notes are on.
    var screens: [Screen] = []
    var attachments: [UUID: [Attachment]] = [:]

    // MARK: Disk

    private struct File: Codable {
        struct Screen: Codable {
            var index: Int
            var capturedAt: Date
            var scale: Double
            var picture: String
            var thumbnail: Data?
            var elements: [ScreenElement]?
        }

        var annotations: [Annotation]
        var screens: [Screen]
        /// Attached images by note id; each is kept as `<image id>.jpg`.
        var attachments: [String: [UUID]]
    }

    private static let folder = URL.applicationSupportDirectory.appending(path: "AnnotateUnsent", directoryHint: .isDirectory)
    private static let list = folder.appending(path: "notes.json")

    /// Pictures go first and the list last, so a list on disk always has its pictures.
    func save() {
        let files = FileManager.default
        guard !annotations.isEmpty else {
            try? files.removeItem(at: Self.folder)
            return
        }
        try? files.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        var kept: Set<String> = [Self.list.lastPathComponent]
        /// A picture never changes under its name, so it's encoded once.
        func keep(_ name: String, _ data: () -> Data?) -> Bool {
            let url = Self.folder.appending(path: name)
            if !files.fileExists(atPath: url.path) {
                guard let data = data(), (try? data.write(to: url, options: .atomic)) != nil else { return false }
            }
            kept.insert(name)
            return true
        }
        let screens = screens.compactMap { screen -> File.Screen? in
            let name = "screen-\(Int(screen.capturedAt.timeIntervalSinceReferenceDate * 1000)).png"
            guard keep(name, { screen.image.pngData() }) else { return nil }
            return File.Screen(index: screen.index, capturedAt: screen.capturedAt, scale: Double(screen.image.scale),
                               picture: name, thumbnail: screen.thumbnail.map { Data($0) }, elements: screen.elements)
        }
        let attachments = attachments.map { note, images in
            (note.uuidString, images.filter { image in keep("\(image.id).jpg") { image.image.jpegData(compressionQuality: 0.9) } }.map(\.id))
        }
        let file = File(annotations: annotations, screens: screens, attachments: Dictionary(uniqueKeysWithValues: attachments))
        guard let data = try? JSONEncoder().encode(file), (try? data.write(to: Self.list, options: .atomic)) != nil else { return }
        for name in (try? files.contentsOfDirectory(atPath: Self.folder.path)) ?? [] where !kept.contains(name) {
            try? files.removeItem(at: Self.folder.appending(path: name))
        }
    }

    /// Nil when everything was sent. A note whose screen can't be read is left out: it has nothing to point at.
    static func load() -> UnsentNotes? {
        guard let data = try? Data(contentsOf: list), let file = try? JSONDecoder().decode(File.self, from: data) else { return nil }
        func picture(_ name: String, scale: Double = 1) -> UIImage? {
            (try? Data(contentsOf: folder.appending(path: name))).flatMap { UIImage(data: $0, scale: scale) }
        }
        var notes = UnsentNotes()
        notes.screens = file.screens.compactMap { screen in
            picture(screen.picture, scale: screen.scale).map {
                Screen(index: screen.index, capturedAt: screen.capturedAt, image: $0, thumbnail: screen.thumbnail.map { [UInt8]($0) }, elements: screen.elements)
            }
        }
        let readable = Set(notes.screens.map(\.index))
        notes.annotations = file.annotations.filter { readable.contains($0.screen) }
        for note in notes.annotations {
            let images = (file.attachments[note.id.uuidString] ?? []).compactMap { id in picture("\(id).jpg").map { Attachment(id: id, image: $0) } }
            if !images.isEmpty { notes.attachments[note.id] = images }
        }
        return notes.annotations.isEmpty ? nil : notes
    }
}
#endif
