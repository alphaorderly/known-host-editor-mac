import SwiftUI

@main
struct KnownHostEditorApp: App {
    @StateObject private var store = KnownHostsStore()

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .frame(minWidth: 880, minHeight: 560)
        }
        .commands {
            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    store.save()
                }
                .keyboardShortcut("s", modifiers: [.command])
                .disabled(!store.hasUnsavedChanges)
            }

            CommandGroup(after: .saveItem) {
                Button("Reload") {
                    store.requestReload()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Undo Latest Save") {
                    store.restoreLatestBackup()
                }
                .keyboardShortcut("z", modifiers: [.command])

                Button("Reveal Backup Folder") {
                    store.revealBackupFolder()
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
            }

            CommandGroup(after: .pasteboard) {
                Button(store.selectedEntriesAreAllDeleted ? "Restore Selected Entries" : "Delete Selected Entries") {
                    if store.selectedEntriesAreAllDeleted {
                        store.restoreSelectedEntry()
                    } else {
                        store.stageDeleteSelectedEntry()
                    }
                }
                .keyboardShortcut(.delete, modifiers: [.command])
                .disabled(!store.hasSelection)
            }

            CommandMenu("Selection") {
                Button("Select All") {
                    store.selectAllFilteredEntries()
                }
                .keyboardShortcut("a", modifiers: [.command])
                .disabled(store.filteredEntries.isEmpty)

                Button("Clear Selection") {
                    store.clearSelection()
                }
                .keyboardShortcut(.escape, modifiers: [])
                .disabled(!store.hasSelection)
            }
        }
    }
}
