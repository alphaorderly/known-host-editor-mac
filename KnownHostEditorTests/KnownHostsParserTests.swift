import XCTest

final class KnownHostsParserTests: XCTestCase {
    func testParsesNormalHost() {
        let entries = KnownHostsParser.parse("github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI1234567890 comment\n")

        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].state, .valid)
        XCTAssertEqual(entries[0].hosts, ["github.com"])
        XCTAssertEqual(entries[0].keyType, "ssh-ed25519")
        XCTAssertEqual(entries[0].comment, "comment")
        XCTAssertEqual(entries[0].lineEnding, "\n")
    }

    func testParsesMultipleHostsAndMarker() {
        let entries = KnownHostsParser.parse("@cert-authority host.example.com,10.0.0.1 ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC comment with spaces")

        XCTAssertEqual(entries[0].state, .valid)
        XCTAssertEqual(entries[0].marker, "@cert-authority")
        XCTAssertEqual(entries[0].hosts, ["host.example.com", "10.0.0.1"])
        XCTAssertEqual(entries[0].comment, "comment with spaces")
    }

    func testParsesHashedHosts() {
        let entries = KnownHostsParser.parse("|1|salt|hash ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI1234567890")

        XCTAssertEqual(entries[0].state, .hashed)
        XCTAssertEqual(entries[0].displayTitle, "Hashed host")
    }

    func testParsesCommentsAndBlankLines() {
        let entries = KnownHostsParser.parse("# personal laptop\n\n   \n")

        XCTAssertEqual(entries.map(\.state), [.comment, .blank, .blank])
        XCTAssertEqual(entries[0].comment, "personal laptop")
    }

    func testParsesInvalidTruncatedLines() {
        let entries = KnownHostsParser.parse("@revoked only-two-fields\n")

        XCTAssertEqual(entries[0].state, .invalid)
        XCTAssertEqual(entries[0].marker, "@revoked")
    }

    func testPreservesCRLFAndFinalLineWithoutNewline() {
        let entries = KnownHostsParser.parse("one ssh-rsa AAAA\r\ntwo ssh-rsa BBBB")

        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries[0].lineEnding, "\r\n")
        XCTAssertEqual(entries[1].lineEnding, "")
    }
}
