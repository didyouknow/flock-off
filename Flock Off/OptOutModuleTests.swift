#if canImport(XCTest)
import XCTest
@testable import Flock_Off

final class OptOutModuleTests: XCTestCase {

    func testDefaultTemplateIncludesSecurityClause() throws {
        let body = OptOutTemplates.defaultEmailBody
        XCTAssertTrue(body.contains("Data security & access risk:"))
    }

    func testPDFGeneratorCreatesFile() throws {
        let gen = PDFGenerator()
        let url = try gen.createLetterPDF(title: "Test", body: "Hello World")
        let data = try Data(contentsOf: url)
        XCTAssertTrue(data.count > 100)
    }

    func testAuditLogPersists() throws {
        let log = AuditLog.shared
        let countBefore = log.entries.count
        log.record(action: .copiedToClipboard)
        let countAfter = log.entries.count
        XCTAssertEqual(countAfter, countBefore + 1)
        let csvURL = log.exportCSV()
        XCTAssertNotNil(csvURL)
    }
}
#endif
