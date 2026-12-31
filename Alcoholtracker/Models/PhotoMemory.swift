import Foundation
import SwiftData

// MARK: - PhotoMemory

@Model
final class PhotoMemory {
    var id: UUID
    var timestamp: Date
    var filename: String       // JPEG stored in app Documents/PhotoMemories/
    var caption: String?
    var bacAtTime: Double?     // BAC (‰) at moment of capture; nil for non-jam photos
    /// Account (Supabase user id) whose key encrypts the file; nil = taken
    /// signed out or before encryption, a plain JPEG until it is adopted.
    var ownerID: String? = nil

    init(filename: String, caption: String? = nil, bacAtTime: Double? = nil, ownerID: String? = nil) {
        self.id = UUID()
        self.timestamp = Date()
        self.filename = filename
        self.caption = caption
        self.bacAtTime = bacAtTime
        self.ownerID = ownerID
    }

    /// The photos the current user may see: their account's own, plus unowned
    /// ones while signed out or while this account owns the device data (they
    /// are encrypted for it at the next sync). Another account's stay hidden.
    static func visible(_ all: [PhotoMemory], userId: String?) -> [PhotoMemory] {
        guard let userId else { return all.filter { $0.ownerID == nil } }
        let ownsUnowned = HistorySyncService.ownsLocalData(userId)
        return all.filter { $0.ownerID == userId || ($0.ownerID == nil && ownsUnowned) }
    }
}
