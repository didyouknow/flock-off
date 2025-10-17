/* PRD: Opt-Out Form — lawful opt-out requests, PDF export, local audit logging
Guardrails: Client-side send only (opens device mail). No automated mass sending. Generates timestamped PDF for certified mail and stores audit log locally for counsel.
*/
import SwiftUI
import MessageUI
import UniformTypeIdentifiers
import CryptoKit

struct OptOutFormView: View {
    @State private var fullName = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var postalAddress = ""
    @State private var licensePlate = ""
    @State private var vehicleInfo = ""
    @State private var includeClassActionNote = true
    @State private var includeSecurityRiskNote = true

    @State private var subject = "Request to Opt Out of Data Collection / Retention — [Your Full Name]"
    @State private var bodyText: String = ""
    @State private var showMailCompose = false
    @State private var lastGeneratedFileURL: URL? = nil
    @State private var showShareSheet = false
    @State private var auditLog = AuditLog.shared

    let recipientEmail = "privacy@flocksafety.com" // update responsibly

    var body: some View {
        Form {
            Section("Your information") {
                TextField("Full name", text: $fullName)
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                TextField("Phone", text: $phone)
                    .keyboardType(.phonePad)
                TextField("Postal address (optional)", text: $postalAddress)
            }

            Section("Vehicle information") {
                TextField("License plate (or N/A)", text: $licensePlate)
                TextField("Vehicle make/model (optional)", text: $vehicleInfo)
            }

            Section("Options") {
                Toggle("Include data-security/foreign access risk note", isOn: $includeSecurityRiskNote)
                Toggle("Include legal-preservation & class-action notice", isOn: $includeClassActionNote)
                Button("Preview generated letter", action: generateLetterBody)
                Button("Generate PDF (for certified mail)", action: generatePDFAndLog)
            }

            Section {
                Button(action: openMailClient) {
                    Label("Open Mail (send from your account)", systemImage: "envelope")
                }

                Button(action: copyToClipboard) {
                    Label("Copy letter to clipboard", systemImage: "doc.on.doc")
                }

                if let url = lastGeneratedFileURL {
                    Button(action: { showShareSheet = true }) {
                        Label("Share / Print PDF", systemImage: "square.and.arrow.up")
                    }
                    .sheet(isPresented: $showShareSheet) {
                        ShareSheet(activityItems: [url])
                    }
                }
            }
        }
        .navigationTitle("Opt-Out Request")
        .onAppear { generateLetterBody() }
        .sheet(isPresented: $showMailCompose) {
            MailComposeView(subject: subject, recipients: [recipientEmail], body: bodyText) { _ in
                auditLog.record(action: .openedMailComposer, details: ["recipient": recipientEmail])
            }
        }
    }

    // MARK: - Actions

    func generateLetterBody() {
        let now = ISO8601DateFormatter().string(from: Date())

        var parts: [String] = []
        parts.append("Date: \(now)")
        parts.append("")
        parts.append("To: Data Protection Officer")
        parts.append("Organization: Flock Safety, Inc.")
        parts.append("")
        parts.append("Dear Sir or Madam,")
        parts.append("")
        parts.append("My name is \(fullName.isEmpty ? "[Full name]" : fullName).")
        parts.append("I am requesting that you cease the collection, processing, storage, and retention of any data regarding my vehicle and/or license plate (including images, plate reads, and any derived data) insofar as such data pertains to me, and that you delete any records you hold that identify my vehicle or person.")
        parts.append("")
        parts.append("Identifying information I provide (if any):")
        parts.append("License plate: \(licensePlate.isEmpty ? "N/A" : licensePlate)")
        parts.append("Vehicle: \(vehicleInfo.isEmpty ? "N/A" : vehicleInfo)")
        parts.append("Email: \(email.isEmpty ? "N/A" : email)")
        parts.append("Phone: \(phone.isEmpty ? "N/A" : phone)")
        parts.append("Postal address: \(postalAddress.isEmpty ? "N/A" : postalAddress)")
        parts.append("")
        parts.append("Please confirm in writing within 30 days:")
        parts.append("1) Whether you hold any images, plate reads, logs, or other data related to the above identifiers.")
        parts.append("2) A description of the types of data you have retained and the dates thereof.")
        parts.append("3) That you will delete these records and any derived data, and confirmation when that deletion is complete.")
        parts.append("4) The legal basis under which you claim to be retaining my data, and your retention schedules.")
        parts.append("5) Contact information for the person or office handling data deletion requests.")
        parts.append("")

        if includeSecurityRiskNote {
            parts.append("Data security & access risk:")
            parts.append("Given the sensitivity and scale of ALPR data, there is a non-trivial risk of unauthorized access by criminal actors or foreign adversaries if safeguards fail. Please describe your technical and organizational measures (including encryption at rest/in transit, access controls, third-party sharing, and any cross-border transfers) and how you mitigate risks of unauthorized disclosure.")
            parts.append("")
        }

        if includeClassActionNote {
            parts.append("Note on preservation of records:")
            parts.append("I am preserving a copy of this request and associated records. If you continue to retain or process this data in violation of applicable law, I (and others) intend to preserve our rights, including but not limited to collective legal remedies. This is not a threat of harassment — it is a statement that affected individuals are documenting their requests and may consult counsel and pursue appropriate legal remedies where available.")
            parts.append("")
        }

        parts.append("Sincerely,")
        parts.append(fullName.isEmpty ? "[Full name]" : fullName)
        if !email.isEmpty { parts.append("Email: \(email)") }
        if !phone.isEmpty { parts.append("Phone: \(phone)") }
        if !postalAddress.isEmpty { parts.append("Address: \(postalAddress)") }

        self.bodyText = parts.joined(separator: "\n")
    }

    func openMailClient() {
        // rate-limiting and anti-abuse: only allow one composer open per 10s
        let tenSecondsAgo = Date().addingTimeInterval(-10)
        if let last = AuditLog.shared.lastActionTime(.openedMailComposer), last > tenSecondsAgo {
            return
        }
        generateLetterBody()
        if MFMailComposeViewController.canSendMail() {
            showMailCompose = true
            auditLog.record(action: .openedMailComposer, details: ["recipient": recipientEmail])
        } else {
            let encodedSubject = subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let encodedBody = bodyText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "mailto:\(recipientEmail)?subject=\(encodedSubject)&body=\(encodedBody)") {
                UIApplication.shared.open(url)
                auditLog.record(action: .openedMailClientFallback, details: ["url": url.absoluteString])
            }
        }
    }

    func copyToClipboard() {
        UIPasteboard.general.string = "Subject: \(subject)\n\n\(bodyText)"
        auditLog.record(action: .copiedToClipboard, details: nil)
    }

    func generatePDFAndLog() {
        generateLetterBody()
        let pdfCreator = PDFGenerator()
        do {
            let url = try pdfCreator.createLetterPDF(title: "Opt-Out Request - \(fullName)", body: bodyText)
            self.lastGeneratedFileURL = url
            let data = try Data(contentsOf: url)
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            auditLog.record(action: .generatedPDF, details: [
                "fileURL": url.absoluteString,
                "sha256": hash
            ])
        } catch {
            print("PDF generation failed:", error)
        }
    }
}

