import AppKit
import Foundation

enum KnownHostsStoreError: LocalizedError {
    case unreadableEncoding
    case noBackupAvailable

    var errorDescription: String? {
        switch self {
        case .unreadableEncoding:
            "known_hosts is not valid UTF-8 text."
        case .noBackupAvailable:
            "No known_hosts backup is available to restore."
        }
    }
}

@MainActor
final class KnownHostsStore: ObservableObject {
    @Published private(set) var entries: [KnownHostEntry] = []
    @Published private(set) var deletedEntryIDs: Set<KnownHostEntry.ID> = []
    @Published var selectedEntryIDs: Set<KnownHostEntry.ID> = []
    @Published var searchText = ""
    @Published var filter = EntryFilter.all
    @Published var message: String?
    @Published var errorMessage: String?
    @Published var reloadToken = UUID()
    private var selectionAnchorEntryID: KnownHostEntry.ID?

    let knownHostsURL: URL

    init(knownHostsURL: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh/known_hosts")) {
        self.knownHostsURL = knownHostsURL
    }

    var hasUnsavedChanges: Bool {
        !deletedEntryIDs.isEmpty
    }

    var activeEntries: [KnownHostEntry] {
        entries.filter { !deletedEntryIDs.contains($0.id) }
    }

    var selectedEntry: KnownHostEntry? {
        guard selectedEntryIDs.count == 1, let id = selectedEntryIDs.first else {
            return nil
        }
        return entries.first { $0.id == id }
    }

    var selectedEntries: [KnownHostEntry] {
        entries.filter { selectedEntryIDs.contains($0.id) }
    }

    var hasSelection: Bool {
        !selectedEntryIDs.isEmpty
    }

    var selectedEntriesAreAllDeleted: Bool {
        hasSelection && selectedEntryIDs.allSatisfy { deletedEntryIDs.contains($0) }
    }

    var filteredEntries: [KnownHostEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return entries.filter { entry in
            let matchesFilter: Bool
            switch filter {
            case .all:
                matchesFilter = true
            case .hosts:
                matchesFilter = entry.state == .valid || entry.state == .hashed
            case .hashed:
                matchesFilter = entry.state == .hashed
            case .invalid:
                matchesFilter = entry.state == .invalid
            case .deleted:
                matchesFilter = deletedEntryIDs.contains(entry.id)
            }

            let matchesSearch = query.isEmpty || entry.searchText.contains(query)
            return matchesFilter && matchesSearch
        }
    }

    func load() {
        do {
            if FileManager.default.fileExists(atPath: knownHostsURL.path) {
                let data = try Data(contentsOf: knownHostsURL)
                entries = try KnownHostsParser.parse(data)
            } else {
                entries = []
            }
            deletedEntryIDs = []
            selectedEntryIDs = Set(entries.prefix(1).map(\.id))
            selectionAnchorEntryID = selectedEntryIDs.first
            message = "Loaded \(entries.count) entries"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func requestReload() {
        reloadToken = UUID()
    }

    func stageDeleteSelectedEntry() {
        deletedEntryIDs.formUnion(selectedEntryIDs)
    }

    func restoreSelectedEntry() {
        deletedEntryIDs.subtract(selectedEntryIDs)
    }

    func selectAllFilteredEntries() {
        selectedEntryIDs = Set(filteredEntries.map(\.id))
        selectionAnchorEntryID = filteredEntries.first?.id
    }

    func clearSelection() {
        selectedEntryIDs = []
        selectionAnchorEntryID = nil
    }

    func selectEntry(_ entryID: KnownHostEntry.ID, extendingRange: Bool, preservingSelection: Bool) {
        if extendingRange, let rangeIDs = selectionRangeIDs(endingAt: entryID) {
            if preservingSelection {
                selectedEntryIDs.formUnion(rangeIDs)
            } else {
                selectedEntryIDs = rangeIDs
            }
            return
        }

        if preservingSelection {
            if selectedEntryIDs.contains(entryID) {
                selectedEntryIDs.remove(entryID)
            } else {
                selectedEntryIDs.insert(entryID)
            }
        } else {
            selectedEntryIDs = [entryID]
        }

        selectionAnchorEntryID = entryID
    }

    private func selectionRangeIDs(endingAt entryID: KnownHostEntry.ID) -> Set<KnownHostEntry.ID>? {
        let visibleEntries = filteredEntries
        let anchor = selectionAnchorEntryID ?? selectedEntryIDs.first ?? entryID

        guard
            let anchorIndex = visibleEntries.firstIndex(where: { $0.id == anchor }),
            let endIndex = visibleEntries.firstIndex(where: { $0.id == entryID })
        else {
            selectionAnchorEntryID = entryID
            return nil
        }

        let bounds = min(anchorIndex, endIndex)...max(anchorIndex, endIndex)
        return Set(visibleEntries[bounds].map(\.id))
    }

    func save() {
        do {
            try saveChanges()
            let count = deletedEntryIDs.count
            load()
            message = count == 1 ? "Deleted 1 entry and saved backup" : "Deleted \(count) entries and saved backup"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restoreLatestBackup() {
        do {
            let backupURL = try latestBackupURL()
            let originalPermissions = try existingPermissions(defaultingTo: 0o600)
            try FileManager.default.copyItemReplacingDestination(from: backupURL, to: knownHostsURL)
            try FileManager.default.setAttributes([.posixPermissions: originalPermissions], ofItemAtPath: knownHostsURL.path)
            load()
            message = "Restored \(backupURL.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revealBackupFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([knownHostsURL.deletingLastPathComponent()])
    }

    private func saveChanges() throws {
        let fileManager = FileManager.default
        let directoryURL = knownHostsURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let permissions = try existingPermissions(defaultingTo: 0o600)
        if fileManager.fileExists(atPath: knownHostsURL.path) {
            let backupURL = uniqueBackupURL()
            try fileManager.copyItem(at: knownHostsURL, to: backupURL)
        }

        let output = entries
            .filter { !deletedEntryIDs.contains($0.id) }
            .map { $0.rawLine + $0.lineEnding }
            .joined()

        try Data(output.utf8).write(to: knownHostsURL, options: .atomic)
        try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: knownHostsURL.path)
    }

    private func existingPermissions(defaultingTo defaultPermissions: Int) throws -> Int {
        guard FileManager.default.fileExists(atPath: knownHostsURL.path) else {
            return defaultPermissions
        }

        let attributes = try FileManager.default.attributesOfItem(atPath: knownHostsURL.path)
        return attributes[.posixPermissions] as? Int ?? defaultPermissions
    }

    private func uniqueBackupURL() -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let baseName = "known_hosts.backup-\(formatter.string(from: Date()))"
        let directoryURL = knownHostsURL.deletingLastPathComponent()
        var candidate = directoryURL.appendingPathComponent(baseName)
        var counter = 2

        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directoryURL.appendingPathComponent("\(baseName)-\(counter)")
            counter += 1
        }

        return candidate
    }

    private func latestBackupURL() throws -> URL {
        let directoryURL = knownHostsURL.deletingLastPathComponent()
        let backups = try FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )
        .filter { $0.lastPathComponent.hasPrefix("known_hosts.backup-") }
        .sorted { lhs, rhs in
            let leftDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rightDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return leftDate > rightDate
        }

        guard let latest = backups.first else {
            throw KnownHostsStoreError.noBackupAvailable
        }

        return latest
    }
}

enum EntryFilter: String, CaseIterable, Identifiable {
    case all
    case hosts
    case hashed
    case invalid
    case deleted

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all:
            "All"
        case .hosts:
            "Hosts"
        case .hashed:
            "Hashed"
        case .invalid:
            "Invalid"
        case .deleted:
            "Deleted"
        }
    }
}

private extension FileManager {
    func copyItemReplacingDestination(from sourceURL: URL, to destinationURL: URL) throws {
        if fileExists(atPath: destinationURL.path) {
            try removeItem(at: destinationURL)
        }
        try copyItem(at: sourceURL, to: destinationURL)
    }
}
