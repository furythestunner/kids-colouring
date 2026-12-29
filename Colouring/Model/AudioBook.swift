import CryptoKit
import UIKit

/// A picture book the app reads aloud by itself: one recording, and a picture for each part of it.
/// The books come from the private themes repo (books.json lists them, the files are in books/<id>/), never from this
/// app's own repo: they are the family's private stories (Balázs, 2026-12-24). tools/publish_book.py writes them there.
struct AudioBook: Codable, Identifiable {
    let id: String
    /// Only for VoiceOver: the child's screen shows no text.
    let title: String
    let version: Int
    let sound: String
    let pages: [Page]
    /// Every file of the book and its SHA-256 in hex.
    let files: [String: String]
    /// The folder the book is in on the stories tab, by the title under it ("... kalandjai"). None: the book lies on the
    /// tab itself (the songs).
    var series: String?

    struct Page: Codable {
        let picture: String
        /// The second of the recording where this page comes.
        let start: Double
    }

    struct Index: Codable { let books: [AudioBook] }

    static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Books", isDirectory: true)
    }

    private var folder: URL { Self.root.appendingPathComponent(id, isDirectory: true) }
    var soundURL: URL { folder.appendingPathComponent(sound) }
    func picture(_ n: Int) -> UIImage? { UIImage(contentsOfFile: folder.appendingPathComponent(pages[n].picture).path) }

    /// The page that belongs to a second of the recording.
    func page(at second: Double) -> Int { pages.lastIndex { $0.start <= second } ?? 0 }

    /// The names are safe to use as files, and nothing is missing from the list.
    private var isSound: Bool {
        ThemeDownloader.isValidThemeID(id) && !pages.isEmpty && files.keys.allSatisfy(ThemeDownloader.isValidFileName)
            && files[sound] != nil && pages.allSatisfy { files[$0.picture] != nil }
    }

    private var isComplete: Bool {
        files.keys.allSatisfy { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }
    }

    /// The books on this iPad.
    static func all() -> [AudioBook] {
        if UserDefaults.standard.bool(forKey: "test.audioBook") { writeSamples() }
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return folders.compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("book.json")),
                  let book = try? JSONDecoder().decode(AudioBook.self, from: data),
                  book.id == folder.lastPathComponent, book.isSound, book.isComplete else { return nil }
            return book
        }
        .sorted { $0.id < $1.id }
    }

    // MARK: Download

    /// Fetches new and changed books and deletes the ones that are no longer on the list. Returns the titles of the new ones
    /// and the first error of a single book: one broken book does not keep the others from arriving.
    static func sync(with downloader: ThemeDownloader) async throws -> ([String], Error?) {
        let list: Data
        do {
            list = try await downloader.fetch("books.json")
        } catch SyncError.http(404) {
            return ([], nil) // no book was ever published
        }
        let books = try JSONDecoder().decode(Index.self, from: list).books
        let here = all()
        for old in here where !books.contains(where: { $0.id == old.id }) {
            try? FileManager.default.removeItem(at: old.folder)
        }
        var new: [String] = []
        var firstError: Error?
        for book in books where here.first(where: { $0.id == book.id })?.version != book.version {
            do {
                guard book.isSound else { throw SyncError.badFileName(book.id) }
                try await book.download(with: downloader)
                new.append(book.title)
            } catch let error where ThemeDownloader.affectsOneThemeOnly(error) {
                firstError = firstError ?? error
            }
        }
        // A book that only moved to another folder is not downloaded again.
        for book in books where here.contains(where: { $0.id == book.id && $0.version == book.version && $0.series != book.series }) {
            do {
                try JSONEncoder().encode(book).write(to: book.folder.appendingPathComponent("book.json"), options: .atomic)
                new.append(book.title)
            } catch {
                firstError = firstError ?? error
            }
        }
        return (new, firstError)
    }

    /// Into a hidden folder first, then swapped in: a broken download never replaces a good book.
    private func download(with downloader: ThemeDownloader) async throws {
        let fm = FileManager.default
        let tmp = Self.root.appendingPathComponent(".tmp-\(id)", isDirectory: true)
        try? fm.removeItem(at: tmp)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        for (name, hash) in files.sorted(by: { $0.key < $1.key }) {
            try Task.checkCancellation()
            let data = try await downloader.fetch("books/\(id)/\(name)")
            guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == hash else { throw SyncError.unchecked(title) }
            try data.write(to: tmp.appendingPathComponent(name), options: .atomic)
        }
        try JSONEncoder().encode(self).write(to: tmp.appendingPathComponent("book.json"), options: .atomic)
        if fm.fileExists(atPath: folder.path) {
            _ = try fm.replaceItemAt(folder, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: folder)
        }
    }

    /// For the UI test (-test.audioBook YES): three plain pages and a song of the app, once beside the folders and twice in one.
    private static func writeSamples() {
        writeSample(id: "sample", series: nil)
        writeSample(id: "sample-a", series: "Próba kalandjai")
        writeSample(id: "sample-b", series: "Próba kalandjai")
    }

    private static func writeSample(id: String, series: String?) {
        let pages = [0.0, 4, 24].enumerated().map { Page(picture: "p\($0).png", start: $1) } // the middle page is long: the test is slow
        let book = AudioBook(id: id, title: "Próba", version: 1, sound: "sound.m4a", pages: pages,
                             files: ["sound.m4a": "", "p0.png": "", "p1.png": "", "p2.png": ""], series: series)
        guard !book.isComplete, let song = Bundle.main.url(forResource: "music1", withExtension: "m4a") else { return }
        try? FileManager.default.createDirectory(at: book.folder, withIntermediateDirectories: true)
        try? FileManager.default.copyItem(at: song, to: book.soundURL)
        for (n, colour) in [UIColor.systemTeal, .systemOrange, .systemPurple].enumerated() {
            let size = CGSize(width: 400, height: 300)
            let png = UIGraphicsImageRenderer(size: size).pngData { colour.setFill(); $0.fill(CGRect(origin: .zero, size: size)) }
            try? png.write(to: book.folder.appendingPathComponent("p\(n).png"))
        }
        try? JSONEncoder().encode(book).write(to: book.folder.appendingPathComponent("book.json"))
    }
}
