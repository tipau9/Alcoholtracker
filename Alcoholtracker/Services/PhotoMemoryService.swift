import UIKit
import ImageIO
import CryptoKit
import Security

// MARK: - PhotoMemoryService
//
// nonisolated: callers load images off the main actor (Task.detached in the
// photo views), and everything here is pure file/CG work.

nonisolated enum PhotoMemoryService {

    // Saved photos are capped at this edge length; full camera resolution
    // would grow Documents by several MB per memory without visible benefit.
    private static let maxStoredDimension: CGFloat = 2048

    private static var photosDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("PhotoMemories", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // Photos are encrypted per account: AES-GCM with a random key per user id
    // in the Keychain. Another account on this device has no key the app would
    // use for them, and a backup holds only ciphertext (the key travels only in
    // encrypted backups, so a new phone restored from one keeps the photos).
    // `owner == nil`: taken signed out (or before encryption), plain JPEG until
    // HistorySyncService encrypts it for the account that owns the device data.

    /// Writes the photo; encrypted for `owner` when given. Returns the filename.
    static func save(_ image: UIImage, owner: String?) -> String? {
        let scaled = resizedToFit(image, maxDimension: maxStoredDimension)
        guard let jpeg = scaled.jpegData(compressionQuality: 0.75) else { return nil }
        return write(jpeg, owner: owner)
    }

    static func load(_ filename: String, owner: String?) -> UIImage? {
        guard let data = jpegData(filename, owner: owner) else { return nil }
        return UIImage(data: data)
    }

    // Decodes directly at thumbnail size via ImageIO instead of the full JPEG:
    // the strip shows 76 pt cells and full decodes caused memory spikes and
    // scroll jank with many memories.
    static func loadThumbnail(_ filename: String, owner: String?, maxPixel: CGFloat = 240) -> UIImage? {
        guard let data = jpegData(filename, owner: owner) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }

    /// Encrypts an unowned (plain) photo for `owner` into a new file and returns
    /// its name. The plain file is kept: the caller deletes it once the new
    /// name is saved, so a failed save never leaves a row without its photo.
    static func encryptCopy(_ filename: String, owner: String) -> String? {
        guard let jpeg = jpegData(filename, owner: nil) else { return nil }
        return write(jpeg, owner: owner)
    }

    private static func write(_ jpeg: Data, owner: String?) -> String? {
        let data: Data
        let filename: String
        if let owner {
            guard let key = PhotoKeychain.key(for: owner, create: true),
                  let sealed = try? AES.GCM.seal(jpeg, using: key).combined else { return nil }
            data = sealed
            filename = "\(UUID().uuidString).enc"
        } else {
            data = jpeg
            filename = "\(UUID().uuidString).jpg"
        }
        do {
            try data.write(to: photosDirectory.appendingPathComponent(filename), options: .atomic)
            return filename
        } catch {
            return nil
        }
    }

    private static func jpegData(_ filename: String, owner: String?) -> Data? {
        guard let data = try? Data(contentsOf: photosDirectory.appendingPathComponent(filename))
        else { return nil }
        guard let owner else {
            // The unowned path reads plain JPEGs only; an .enc file always needs
            // its owner's key.
            return filename.hasSuffix(".enc") ? nil : data
        }
        guard filename.hasSuffix(".enc"),
              let key = PhotoKeychain.key(for: owner, create: false),
              let box = try? AES.GCM.SealedBox(combined: data)
        else { return nil }
        return try? AES.GCM.open(box, using: key)
    }

    static func delete(_ filename: String) {
        let url = photosDirectory.appendingPathComponent(filename)
        try? FileManager.default.removeItem(at: url)
    }

    static func fileExists(_ filename: String) -> Bool {
        FileManager.default.fileExists(atPath: photosDirectory.appendingPathComponent(filename).path)
    }

    /// Self-check hook: is the stored file free of any readable image?
    static func isEncryptedOnDisk(_ filename: String) -> Bool {
        guard let data = try? Data(contentsOf: photosDirectory.appendingPathComponent(filename))
        else { return false }
        return filename.hasSuffix(".enc") && UIImage(data: data) == nil
    }

    private static func resizedToFit(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > maxDimension, maxSide > 0 else { return image }
        let factor = maxDimension / maxSide
        let newSize = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - Keychain

/// One random 256-bit key per account id. AfterFirstUnlock (not ThisDeviceOnly):
/// readable by the background photo work after a reboot's first unlock, and
/// carried by encrypted backups so a restored phone can still open the photos.
nonisolated enum PhotoKeychain {
    private static let service = "com.tipau.Alcoholtracker.photos"

    static func key(for owner: String, create: Bool) -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: owner,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data {
            return SymmetricKey(data: data)
        }
        guard create else { return nil }
        let key = SymmetricKey(size: .bits256)
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: owner,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecValueData as String: key.withUnsafeBytes { Data($0) },
        ]
        switch SecItemAdd(add as CFDictionary, nil) {
        case errSecSuccess: return key
        // Another thread created it first: use that one, never a second key.
        case errSecDuplicateItem: return Self.key(for: owner, create: false)
        default: return nil
        }
    }

    /// Self-check cleanup and account deletion only: without the key the
    /// account's photos can never be opened again.
    static func deleteKey(for owner: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: owner,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
