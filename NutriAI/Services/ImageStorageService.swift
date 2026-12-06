import Foundation
import UIKit

/// Manages optional local meal photograph storage strictly inside the app's sandbox Documents/MealPhotos folder.
/// Photos are only persisted when the user explicitly opts in via Privacy Settings.
final class ImageStorageService {
    static let shared = ImageStorageService()

    private let fileManager = FileManager.default
    private let folderName = "MealPhotos"

    private var photosDirectoryURL: URL {
        let base = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent(folderName, isDirectory: true)
    }

    func saveMealPhoto(_ image: UIImage) -> String? {
        guard let data = ImagePreprocessor.prepareJPEGData(from: image, maxDimension: 1024, compressionQuality: 0.72) else {
            return nil
        }
        let dir = photosDirectoryURL
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let filename = "meal_\(UUID().uuidString).jpg"
        let fileURL = dir.appendingPathComponent(filename)
        do {
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
            return filename
        } catch {
            return nil
        }
    }

    func loadMealPhoto(filename: String) -> UIImage? {
        let url = photosDirectoryURL.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func deleteMealPhoto(filename: String) {
        let url = photosDirectoryURL.appendingPathComponent(filename)
        try? fileManager.removeItem(at: url)
    }

    @discardableResult
    func deleteAllMealPhotos() -> Int {
        let dir = photosDirectoryURL
        guard let files = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return 0
        }
        var removed = 0
        for file in files {
            if (try? fileManager.removeItem(at: file)) != nil {
                removed += 1
            }
        }
        return removed
    }

    func storedPhotoCount() -> Int {
        let dir = photosDirectoryURL
        let files = (try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files.count
    }
}
