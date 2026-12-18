import Combine
import Foundation
import UIKit

struct PracticeEntry: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    let lessonID: String
    let metGoal: Bool
    var feedback: DrawingFeedback?
    var accountID: UUID?
}

@MainActor
final class PracticeStore: ObservableObject {
    @Published private var index = Index()
    @Published var storageError: String?
    @Published var accountID: UUID?

    var entries: [PracticeEntry] {
        index.entries.filter { $0.accountID == nil || $0.accountID == accountID }
    }

    private var folder: URL {
        URL.applicationSupportDirectory.appending(path: "KittyDrawCoach", directoryHint: .isDirectory)
    }

    private var indexURL: URL { folder.appending(path: "sessions.json") }
    private var syncing = false

    init() {
        do {
            let data = try Data(contentsOf: indexURL)
            let decoder = JSONDecoder()
            if let current = try? decoder.decode(Index.self, from: data) {
                index = current
            } else {
                index = Index(entries: try decoder.decode([PracticeEntry].self, from: data))
            }
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            index = Index()
        } catch {
            storageError = "Your practice journal couldn’t be opened. Your saved data is safe."
        }
    }

    func recommendation(for skill: DrawingSkill, experience: Experience) -> Lesson? {
        let choices = skill.lessons
        let history = entries.filter { Lesson.find($0.lessonID)?.skill == skill }
        guard let recent = history.first,
              let position = choices.firstIndex(where: { $0.id == recent.lessonID }) else {
            return choices.dropFirst(experience.startingIndex).first ?? choices.first
        }
        let tried = Set(history.map(\.lessonID))
        let rotated = Array(choices.dropFirst(position + 1)) + choices.prefix(position + 1)
        if let fresh = rotated.first(where: { !tried.contains($0.id) }) { return fresh }
        // Revisit an earlier challenge, but avoid suggesting the same drawing twice.
        let alternatives = rotated.dropLast()
        return alternatives.first { candidate in
            history.first(where: { $0.lessonID == candidate.id })?.metGoal == false
        } ?? rotated.first
    }

    func save(photo: UIImage, lesson: Lesson, metGoal: Bool, feedback: DrawingFeedback?) throws -> PracticeEntry {
        guard storageError == nil else { throw StorageIssue.indexUnavailable }
        guard let data = photo.jpegData(compressionQuality: 0.82) else { throw StorageIssue.imageUnavailable }
        let entry = PracticeEntry(lessonID: lesson.id, metGoal: metGoal, feedback: feedback, accountID: accountID)
        try insert(entry, photo: data)
        return entry
    }

    func image(_ entry: PracticeEntry) -> UIImage? {
        UIImage(contentsOfFile: imageURL(entry.id).path)
    }

    func remove(_ entry: PracticeEntry) throws {
        guard storageError == nil else { throw StorageIssue.indexUnavailable }
        guard let saved = index.entries.first(where: { $0.id == entry.id }) else { return }
        var updated = index
        updated.entries.removeAll { $0.id == entry.id }
        if let owner = saved.accountID { updated.deletions[owner, default: []].insert(entry.id) }
        try updateIndex(updated)
        try? FileManager.default.removeItem(at: imageURL(entry.id))
    }

    func sync(account: DrawingAccount) async throws {
        guard storageError == nil else { throw StorageIssue.indexUnavailable }
        guard !syncing else { return }
        try checkAccount(account)
        syncing = true
        defer { syncing = false }

        let remote = try await snapshot(account)
        try checkAccount(account)
        let local = index.entries.filter { $0.accountID == nil || $0.accountID == account.id }
        var claimed = index
        for offset in claimed.entries.indices where claimed.entries[offset].accountID == nil {
            claimed.entries[offset].accountID = account.id
        }
        try updateIndex(claimed)
        let remoteIDs = Set(remote.entries.map(\.id)).union(remote.deleted)
        for entry in local where !remoteIDs.contains(entry.id) {
            try checkAccount(account)
            guard index.entries.contains(where: { $0.id == entry.id }) else { continue }
            let photo = try Data(contentsOf: imageURL(entry.id))
            let data = try JSONEncoder().encode(Backup(entry: entry, photo: photo))
            _ = try await CommunityService.request("account/journal/\(entry.id)", method: "PUT", body: data, token: account.key)
        }
        let pending = index.deletions[account.id] ?? []
        for id in pending {
            try checkAccount(account)
            _ = try await CommunityService.request("account/journal/\(id)", method: "DELETE", token: account.key)
        }
        let latest = try await snapshot(account)
        try checkAccount(account)
        var reconciled = index
        reconciled.entries.removeAll { $0.accountID == account.id && latest.deleted.contains($0.id) }
        reconciled.deletions[account.id]?.subtract(pending)
        try updateIndex(reconciled)
        for id in latest.deleted where !index.entries.contains(where: { $0.id == id }) {
            try? FileManager.default.removeItem(at: imageURL(id))
        }
        for var entry in latest.entries {
            if index.entries.contains(where: { $0.id == entry.id }) ||
                index.deletions[account.id]?.contains(entry.id) == true { continue }
            let photo = try await CommunityService.request("account/journal/\(entry.id)/photo", token: account.key)
            try checkAccount(account)
            guard index.deletions[account.id]?.contains(entry.id) != true, UIImage(data: photo) != nil else { continue }
            entry.accountID = account.id
            try insert(entry, photo: photo)
        }
    }

    private func snapshot(_ account: DrawingAccount) async throws -> Snapshot {
        let data = try await CommunityService.request("account/journal", token: account.key)
        return try JSONDecoder().decode(Snapshot.self, from: data)
    }

    private func checkAccount(_ account: DrawingAccount) throws {
        try Task.checkCancellation()
        guard accountID == account.id else { throw AccountError.accountChanged }
    }

    private func insert(_ entry: PracticeEntry, photo: Data) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let path = imageURL(entry.id)
        try photo.write(to: path, options: .atomic)
        var updated = index
        updated.entries.append(entry)
        updated.entries.sort { $0.date > $1.date }
        do {
            try updateIndex(updated)
        } catch {
            try? FileManager.default.removeItem(at: path)
            throw error
        }
    }

    private func imageURL(_ id: UUID) -> URL {
        folder.appending(path: "\(id.uuidString).jpg")
    }

    private func updateIndex(_ updated: Index) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(updated)
        try data.write(to: indexURL, options: .atomic)
        index = updated
    }

    private struct Index: Codable {
        var entries: [PracticeEntry] = []
        var deletions: [UUID: Set<UUID>] = [:]
    }

    private struct Backup: Encodable {
        let entry: PracticeEntry
        let photo: Data
    }

    private struct Snapshot: Decodable {
        let entries: [PracticeEntry]
        let deleted: Set<UUID>
    }

    private enum StorageIssue: LocalizedError {
        case indexUnavailable, imageUnavailable

        var errorDescription: String? {
            switch self {
            case .indexUnavailable: "Couldn’t open the practice journal."
            case .imageUnavailable: "Couldn’t prepare the drawing photo."
            }
        }
    }
}
