import SwiftUI

struct DetailView: View {
    let entry: KnownHostEntry?
    let selectedCount: Int
    let isDeleted: Bool

    var body: some View {
        Group {
            if let entry {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(entry.displayTitle)
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .textSelection(.enabled)

                                Text("Line \(entry.lineNumber) · \(entry.state.label)")
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if isDeleted {
                                Label("Staged for deletion", systemImage: "trash")
                                    .foregroundStyle(.red)
                            }
                        }

                        metadataGrid(for: entry)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Raw Line")
                                .font(.headline)
                            Text(entry.rawLine.isEmpty ? " " : entry.rawLine)
                                .font(.system(.body, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(.quaternary.opacity(0.7), in: RoundedRectangle(cornerRadius: 8))
                        }

                        if entry.state == .hashed {
                            Label("OpenSSH hashed entries cannot reveal the original hostname. This app preserves the line exactly unless you delete it.", systemImage: "lock")
                                .foregroundStyle(.secondary)
                                .padding(.top, 4)
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if selectedCount > 1 {
                ContentUnavailableView(
                    "\(selectedCount) Entries Selected",
                    systemImage: "checklist",
                    description: Text("Use Delete Entries or Command-Delete to stage them together.")
                )
            } else {
                ContentUnavailableView("No Entry Selected", systemImage: "server.rack", description: Text("Select a known_hosts line to inspect it."))
            }
        }
    }

    private func metadataGrid(for entry: KnownHostEntry) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 10) {
            row("Marker", entry.marker ?? "None")
            row("Hosts", entry.hosts.isEmpty ? "None" : entry.hosts.joined(separator: ", "))
            row("Key Type", entry.keyType ?? "None")
            row("Key Preview", entry.keyPreview ?? "None")
            row("Comment", entry.comment ?? "None")
            row("Line Ending", entry.lineEnding.isEmpty ? "None" : entry.lineEnding.debugDescription)
        }
        .textSelection(.enabled)
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label)
                .foregroundStyle(.secondary)
            Text(value)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
