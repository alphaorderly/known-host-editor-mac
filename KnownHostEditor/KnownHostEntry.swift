import Foundation

enum EntryState: String, CaseIterable, Identifiable {
    case valid
    case hashed
    case comment
    case blank
    case invalid

    var id: String { rawValue }

    var label: String {
        switch self {
        case .valid:
            "Host"
        case .hashed:
            "Hashed"
        case .comment:
            "Comment"
        case .blank:
            "Blank"
        case .invalid:
            "Invalid"
        }
    }
}

struct KnownHostEntry: Identifiable, Equatable {
    let id: UUID
    let lineNumber: Int
    let rawLine: String
    let lineEnding: String
    let marker: String?
    let hosts: [String]
    let keyType: String?
    let keyPreview: String?
    let comment: String?
    let state: EntryState

    var displayTitle: String {
        switch state {
        case .valid:
            hosts.joined(separator: ", ")
        case .hashed:
            "Hashed host"
        case .comment:
            comment?.isEmpty == false ? comment! : "Comment"
        case .blank:
            "Blank line"
        case .invalid:
            rawLine.isEmpty ? "Invalid entry" : rawLine
        }
    }

    var subtitle: String {
        switch state {
        case .valid, .hashed:
            [marker, keyType, keyPreview].compactMap { $0 }.joined(separator: "  ")
        case .comment:
            "Line \(lineNumber)"
        case .blank:
            "Line \(lineNumber)"
        case .invalid:
            "Could not parse line \(lineNumber)"
        }
    }

    var searchText: String {
        ([displayTitle, subtitle, marker, keyType, keyPreview, comment, rawLine] + hosts)
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()
    }
}
