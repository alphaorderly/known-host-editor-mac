import Foundation

enum KnownHostsParser {
    static func parse(_ data: Data) throws -> [KnownHostEntry] {
        guard let text = String(data: data, encoding: .utf8) else {
            throw KnownHostsStoreError.unreadableEncoding
        }

        return splitPreservingLineEndings(text).enumerated().map { index, record in
            parseLine(record.line, lineEnding: record.ending, lineNumber: index + 1)
        }
    }

    static func parse(_ text: String) -> [KnownHostEntry] {
        splitPreservingLineEndings(text).enumerated().map { index, record in
            parseLine(record.line, lineEnding: record.ending, lineNumber: index + 1)
        }
    }

    private static func splitPreservingLineEndings(_ text: String) -> [(line: String, ending: String)] {
        var records: [(line: String, ending: String)] = []
        var start = text.startIndex
        var index = start

        while index < text.endIndex {
            if text[index].isNewline {
                let next = text.index(after: index)
                records.append((String(text[start..<index]), String(text[index])))
                start = next
                index = next
            } else {
                index = text.index(after: index)
            }
        }

        if start < text.endIndex {
            records.append((String(text[start..<text.endIndex]), ""))
        }

        return records
    }

    private static func parseLine(_ rawLine: String, lineEnding: String, lineNumber: Int) -> KnownHostEntry {
        let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

        if rawLine.isEmpty {
            return entry(lineNumber: lineNumber, rawLine: rawLine, lineEnding: lineEnding, state: .blank)
        }

        if trimmed.isEmpty {
            return entry(lineNumber: lineNumber, rawLine: rawLine, lineEnding: lineEnding, state: .blank)
        }

        if trimmed.hasPrefix("#") {
            let comment = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            return entry(lineNumber: lineNumber, rawLine: rawLine, lineEnding: lineEnding, comment: comment, state: .comment)
        }

        let fields = rawLine.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        var marker: String?
        var fieldIndex = 0
        if fields.first?.hasPrefix("@") == true {
            marker = fields[fieldIndex]
            fieldIndex += 1
        }

        guard fields.count - fieldIndex >= 3 else {
            return entry(lineNumber: lineNumber, rawLine: rawLine, lineEnding: lineEnding, marker: marker, state: .invalid)
        }

        let hostField = fields[fieldIndex]
        let keyType = fields[fieldIndex + 1]
        let key = fields[fieldIndex + 2]
        let comment = fields.count > fieldIndex + 3 ? fields[(fieldIndex + 3)...].joined(separator: " ") : nil
        let hosts = hostField.split(separator: ",").map(String.init)
        let isHashed = hostField.hasPrefix("|1|")
        let preview = keyPreview(for: key)

        return entry(
            lineNumber: lineNumber,
            rawLine: rawLine,
            lineEnding: lineEnding,
            marker: marker,
            hosts: hosts,
            keyType: keyType,
            keyPreview: preview,
            comment: comment,
            state: isHashed ? .hashed : .valid
        )
    }

    private static func keyPreview(for key: String) -> String {
        guard key.count > 18 else { return key }
        return "\(key.prefix(10))...\(key.suffix(8))"
    }

    private static func entry(
        lineNumber: Int,
        rawLine: String,
        lineEnding: String,
        marker: String? = nil,
        hosts: [String] = [],
        keyType: String? = nil,
        keyPreview: String? = nil,
        comment: String? = nil,
        state: EntryState
    ) -> KnownHostEntry {
        KnownHostEntry(
            id: UUID(),
            lineNumber: lineNumber,
            rawLine: rawLine,
            lineEnding: lineEnding,
            marker: marker,
            hosts: hosts,
            keyType: keyType,
            keyPreview: keyPreview,
            comment: comment,
            state: state
        )
    }
}
