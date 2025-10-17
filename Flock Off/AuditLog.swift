/* PRD: AuditLog — local storage of user actions (PDF generation, mail compose opens, copies) for evidentiary trail
Note: local-only by default. If you add server sync, require explicit consent and legal guidance.
*/
import Foundation

final class AuditLog {
    static let shared = AuditLog()
    private(set) var entries: [AuditEntry] = []
    private let queue = DispatchQueue(label: "com.flockoff.audit")

    private init() {
        loadFromDisk()
    }

    func record(action: AuditAction, details: [String: String]? = nil) {
        let entry = AuditEntry(id: UUID().uuidString, action: action, details: details ?? [:], timestamp: Date())
        queue.sync {
            entries.append(entry)
            saveToDisk()
        }
    }

    func lastActionTime(_ action: AuditAction) -> Date? {
        return entries.last { $0.action == action }?.timestamp
    }

    private var fileURL: URL {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("optout_audit_log.json")
    }

    private func saveToDisk() {
        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: fileURL, options: [.atomicWrite])
        } catch {
            print("Failed to save audit log:", error)
        }
    }

    private func loadFromDisk() {
        do {
            let data = try Data(contentsOf: fileURL)
            let decoded = try JSONDecoder().decode([AuditEntry].self, from: data)
            self.entries = decoded
        } catch {
            self.entries = []
        }
    }

    func exportCSV() -> URL? {
        let header = "id,action,timestamp,details\n"
        let rows = entries.map { entry -> String in
            let detailsJSON = (try? JSONEncoder().encode(entry.details)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
            return "\"\(entry.id)\",\"\(entry.action.rawValue)\",\"\(ISO8601DateFormatter().string(from: entry.timestamp))\",\"\(detailsJSON)\""
        }
        let csv = ([header] + rows).joined(separator: "\n")
        let exportURL = FileManager.default.temporaryDirectory.appendingPathComponent("optout_audit_\(Int(Date().timeIntervalSince1970)).csv")
        do {
            try csv.data(using: .utf8)?.write(to: exportURL)
            return exportURL
        } catch {
            print("CSV export failed:", error)
            return nil
        }
    }
}

struct AuditEntry: Codable {
    let id: String
    let action: AuditAction
    let details: [String: String]
    let timestamp: Date
}

enum AuditAction: String, Codable {
    case generatedPDF
    case openedMailComposer
    case openedMailClientFallback
    case copiedToClipboard
    case sharedPDF
    case generatedEvidenceImage
}
