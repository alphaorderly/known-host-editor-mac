import XCTest

@MainActor
final class KnownHostsStoreTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("KnownHostEditorTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectory {
            try? FileManager.default.removeItem(at: tempDirectory)
        }
    }

    func testSaveDeletesOnlySelectedLineAndCreatesBackup() throws {
        let knownHostsURL = tempDirectory.appendingPathComponent(".ssh/known_hosts")
        try FileManager.default.createDirectory(at: knownHostsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = """
        first.example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI111 first
        second.example.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC second
        # keep comment
        """
        try original.write(to: knownHostsURL, atomically: true, encoding: .utf8)

        let store = KnownHostsStore(knownHostsURL: knownHostsURL)
        store.load()
        store.selectedEntryIDs = [store.entries[1].id]
        store.stageDeleteSelectedEntry()
        store.save()

        let saved = try String(contentsOf: knownHostsURL, encoding: .utf8)
        XCTAssertTrue(saved.contains("first.example.com"))
        XCTAssertFalse(saved.contains("second.example.com"))
        XCTAssertTrue(saved.contains("# keep comment"))

        let backups = try FileManager.default.contentsOfDirectory(atPath: knownHostsURL.deletingLastPathComponent().path)
            .filter { $0.hasPrefix("known_hosts.backup-") }
        XCTAssertEqual(backups.count, 1)

        let backup = try String(contentsOf: knownHostsURL.deletingLastPathComponent().appendingPathComponent(backups[0]), encoding: .utf8)
        XCTAssertEqual(backup, original)
    }

    func testSelectAllFilteredAndDeleteSelectedEntries() throws {
        let knownHostsURL = tempDirectory.appendingPathComponent(".ssh/known_hosts")
        try FileManager.default.createDirectory(at: knownHostsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = """
        first.example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI111 first
        second.example.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC second
        # keep comment
        """
        try original.write(to: knownHostsURL, atomically: true, encoding: .utf8)

        let store = KnownHostsStore(knownHostsURL: knownHostsURL)
        store.load()
        store.filter = .hosts
        store.selectAllFilteredEntries()
        store.stageDeleteSelectedEntry()
        store.save()

        let saved = try String(contentsOf: knownHostsURL, encoding: .utf8)
        XCTAssertFalse(saved.contains("first.example.com"))
        XCTAssertFalse(saved.contains("second.example.com"))
        XCTAssertTrue(saved.contains("# keep comment"))
    }

    func testShiftRangeSelectionUsesFilteredOrder() throws {
        let knownHostsURL = tempDirectory.appendingPathComponent(".ssh/known_hosts")
        try FileManager.default.createDirectory(at: knownHostsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = """
        first.example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI111 first
        # comment
        second.example.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC second
        third.example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI333 third
        """
        try original.write(to: knownHostsURL, atomically: true, encoding: .utf8)

        let store = KnownHostsStore(knownHostsURL: knownHostsURL)
        store.load()
        store.filter = .hosts

        let visible = store.filteredEntries
        store.selectEntry(visible[0].id, extendingRange: false, preservingSelection: false)
        store.selectEntry(visible[2].id, extendingRange: true, preservingSelection: false)

        XCTAssertEqual(store.selectedEntryIDs, Set(visible.map(\.id)))
    }

    func testShiftCommandRangeSelectionAddsToExistingSelection() throws {
        let knownHostsURL = tempDirectory.appendingPathComponent(".ssh/known_hosts")
        try FileManager.default.createDirectory(at: knownHostsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = """
        first.example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI111 first
        second.example.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC second
        third.example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI333 third
        """
        try original.write(to: knownHostsURL, atomically: true, encoding: .utf8)

        let store = KnownHostsStore(knownHostsURL: knownHostsURL)
        store.load()
        let visible = store.filteredEntries

        store.selectEntry(visible[0].id, extendingRange: false, preservingSelection: false)
        store.selectEntry(visible[2].id, extendingRange: true, preservingSelection: true)

        XCTAssertEqual(store.selectedEntryIDs, Set(visible.map(\.id)))
    }

    func testRestoreLatestBackup() throws {
        let knownHostsURL = tempDirectory.appendingPathComponent(".ssh/known_hosts")
        try FileManager.default.createDirectory(at: knownHostsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "current ssh-rsa AAAA\n".write(to: knownHostsURL, atomically: true, encoding: .utf8)
        try "backup ssh-rsa BBBB\n".write(
            to: knownHostsURL.deletingLastPathComponent().appendingPathComponent("known_hosts.backup-20260625-160000"),
            atomically: true,
            encoding: .utf8
        )

        let store = KnownHostsStore(knownHostsURL: knownHostsURL)
        store.restoreLatestBackup()

        let restored = try String(contentsOf: knownHostsURL, encoding: .utf8)
        XCTAssertEqual(restored, "backup ssh-rsa BBBB\n")
    }
}
