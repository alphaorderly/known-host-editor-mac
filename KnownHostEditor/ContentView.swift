import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var store: KnownHostsStore
    @State private var showingReloadConfirmation = false

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                filterBar
                    .padding([.horizontal, .top], 12)
                    .padding(.bottom, 8)

                List(selection: $store.selectedEntryIDs) {
                    ForEach(store.filteredEntries) { entry in
                        EntryRow(entry: entry, isDeleted: store.deletedEntryIDs.contains(entry.id))
                            .tag(entry.id)
                            .contentShape(Rectangle())
                            .highPriorityGesture(
                                TapGesture().onEnded {
                                    select(entry)
                                }
                            )
                    }
                }
                .listStyle(.sidebar)
            }
            .navigationSplitViewColumnWidth(min: 300, ideal: 360)
        } detail: {
            DetailView(
                entry: store.selectedEntry,
                selectedCount: store.selectedEntryIDs.count,
                isDeleted: store.selectedEntry.map { store.deletedEntryIDs.contains($0.id) } ?? false
            )
        }
        .searchable(text: $store.searchText, placement: .sidebar, prompt: "Search hosts, keys, comments")
        .toolbar {
            ToolbarItemGroup {
                Button {
                    reloadOrConfirm()
                } label: {
                    Label("Reload", systemImage: "arrow.clockwise")
                        .labelStyle(.titleAndIcon)
                }
                .keyboardShortcut("r", modifiers: [.command])
                .help("Reload known_hosts")

                Button {
                    store.save()
                } label: {
                    Label("Save", systemImage: "tray.and.arrow.down")
                        .labelStyle(.titleAndIcon)
                }
                .keyboardShortcut("s", modifiers: [.command])
                .help("Save staged deletions")
                .disabled(!store.hasUnsavedChanges)

                Button {
                    store.restoreLatestBackup()
                } label: {
                    Label("Undo Latest Save", systemImage: "arrow.uturn.backward")
                        .labelStyle(.titleAndIcon)
                }
                .keyboardShortcut("z", modifiers: [.command])
                .help("Restore the latest known_hosts backup")

                Button {
                    store.revealBackupFolder()
                } label: {
                    Label("Reveal Backup Folder", systemImage: "folder")
                        .labelStyle(.titleAndIcon)
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
                .help("Show the .ssh folder in Finder")
            }

            ToolbarItemGroup {
                if store.selectedEntriesAreAllDeleted {
                    Button {
                        store.restoreSelectedEntry()
                    } label: {
                        Label(restoreButtonTitle, systemImage: "plus.circle")
                            .labelStyle(.titleAndIcon)
                    }
                    .keyboardShortcut(.delete, modifiers: [.command])
                    .help("Restore selected staged deletions")
                } else {
                    Button(role: .destructive) {
                        store.stageDeleteSelectedEntry()
                    } label: {
                        Label(deleteButtonTitle, systemImage: "trash")
                            .labelStyle(.titleAndIcon)
                    }
                    .keyboardShortcut(.delete, modifiers: [.command])
                    .help("Stage selected entries for deletion")
                    .disabled(!store.hasSelection)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            statusBar
        }
        .onAppear {
            store.load()
        }
        .onChange(of: store.reloadToken) {
            reloadOrConfirm()
        }
        .confirmationDialog("Discard unsaved deletions?", isPresented: $showingReloadConfirmation) {
            Button("Discard and Reload", role: .destructive) {
                store.load()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Reloading will clear staged deletions that have not been saved.")
        }
    }

    private var filterBar: some View {
        Picker("Filter", selection: $store.filter) {
            ForEach(EntryFilter.allCases) { filter in
                Text(filter.label).tag(filter)
            }
        }
        .pickerStyle(.segmented)
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            if store.hasUnsavedChanges {
                Label("\(store.deletedEntryIDs.count) staged deletion\(store.deletedEntryIDs.count == 1 ? "" : "s")", systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
            } else {
                Label("\(store.activeEntries.count) active entries", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if store.selectedEntryIDs.count > 1 {
                Text("\(store.selectedEntryIDs.count) selected")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let message = store.message {
                Text(message)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let errorMessage = store.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .lineLimit(1)
            }
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.bar)
    }

    private func reloadOrConfirm() {
        if store.hasUnsavedChanges {
            showingReloadConfirmation = true
        } else {
            store.load()
        }
    }

    private var deleteButtonTitle: String {
        store.selectedEntryIDs.count > 1 ? "Delete Entries" : "Delete Entry"
    }

    private var restoreButtonTitle: String {
        store.selectedEntryIDs.count > 1 ? "Restore Entries" : "Restore Entry"
    }

    private func select(_ entry: KnownHostEntry) {
        let modifiers = NSEvent.modifierFlags
        store.selectEntry(
            entry.id,
            extendingRange: modifiers.contains(.shift),
            preservingSelection: modifiers.contains(.command)
        )
    }
}

private struct EntryRow: View {
    let entry: KnownHostEntry
    let isDeleted: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(entry.displayTitle)
                        .font(.body)
                        .lineLimit(1)

                    if isDeleted {
                        Text("Deleted")
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.red.opacity(0.14), in: Capsule())
                            .foregroundStyle(.red)
                    }
                }

                Text(entry.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .opacity(isDeleted ? 0.55 : 1)
        .padding(.vertical, 3)
    }

    private var iconName: String {
        switch entry.state {
        case .valid:
            "server.rack"
        case .hashed:
            "lock.shield"
        case .comment:
            "text.bubble"
        case .blank:
            "line.3.horizontal"
        case .invalid:
            "exclamationmark.triangle"
        }
    }

    private var iconColor: Color {
        switch entry.state {
        case .valid:
            .accentColor
        case .hashed:
            .purple
        case .comment, .blank:
            .secondary
        case .invalid:
            .orange
        }
    }
}
