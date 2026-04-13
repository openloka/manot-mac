import AppKit
import Foundation

/// Manages local image storage for notes.
///
/// Images are stored at:
///   `~/Library/Application Support/ManotApp/images/{noteId}/{uuid}.{ext}`
enum ImageStorageManager {

    private static let imagesDirName = "images"

    // MARK: - Public

    /// Save image data to disk for a given note, returning the full file path.
    @MainActor
    static func saveImage(data: Data, noteId: UUID, fileExtension: String = "png") -> String? {
        let dir = noteDirectory(for: noteId)
        createDirectoryIfNeeded(dir)

        let filename = UUID().uuidString + "." + fileExtension
        let filePath = dir.appendingPathComponent(filename)

        do {
            try data.write(to: filePath)
            return filePath.path
        } catch {
            print("ImageStorageManager: failed to write image – \(error)")
            return nil
        }
    }

    /// Copy an image file from an external path into the managed directory.
    @MainActor
    static func copyImage(from sourceURL: URL, noteId: UUID) -> String? {
        let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension
        let dir = noteDirectory(for: noteId)
        createDirectoryIfNeeded(dir)

        let filename = UUID().uuidString + "." + ext
        let destURL = dir.appendingPathComponent(filename)

        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
            return destURL.path
        } catch {
            print("ImageStorageManager: failed to copy image – \(error)")
            return nil
        }
    }

    /// Delete all images associated with a note.
    static func deleteImages(for noteId: UUID) {
        let dir = noteDirectory(for: noteId)
        try? FileManager.default.removeItem(at: dir)
    }

    /// Delete all images for a list of note IDs (used when deleting a folder).
    static func deleteImages(for noteIds: [UUID]) {
        for id in noteIds {
            deleteImages(for: id)
        }
    }

    // MARK: - Private

    private static func appSupportDirectory() -> URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("ManotApp")
    }

    private static func noteDirectory(for noteId: UUID) -> URL {
        appSupportDirectory()
            .appendingPathComponent(imagesDirName)
            .appendingPathComponent(noteId.uuidString)
    }

    private static func createDirectoryIfNeeded(_ url: URL) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
