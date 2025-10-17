/* PRD: ContactCompanyView
Purpose: Allow users to contact companies or public officials with a prefilled opt-out template.
Guardrails: Uses device mail composer or phone dialer. No automated bulk sending. Rate limits and confirmation prompts required.
*/
import SwiftUI
import MessageUI

struct ContactCompanyView: View {
    @State private var emailBody: String = OptOutTemplates.defaultEmailBody
    @State private var emailSubject: String = OptOutTemplates.defaultSubject
    @State private var showMailComposer = false
    @State private var mailResult: Result<MFMailComposeResult, Error>? = nil
    @State private var lastSentAt: Date? = nil
    @State private var showRateLimitAlert = false

    // Example contacts — populate from trusted sources or a curated list.
    let companyEmail: String = "privacy@flocksafety.com"
    let companyPhone: String = "1-844-356-7879" // example placeholder

    var body: some View {
        Form {
            Section(header: Text("Recipient")) {
                HStack {
                    Text("Email")
                    Spacer()
                    Text(companyEmail).foregroundColor(.secondary).multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Phone")
                    Spacer()
                    Text(companyPhone).foregroundColor(.secondary)
                }
            }

            Section(header: Text("Message")) {
                TextField("Subject", text: $emailSubject)
                TextEditor(text: $emailBody)
                    .frame(minHeight: 150)
            }

            Section {
                Button(action: sendEmailTapped) {
                    HStack {
                        Image(systemName: "envelope")
                        Text("Send Email (opens Mail)")
                    }
                }
                Button(action: callPhoneTapped) {
                    HStack {
                        Image(systemName: "phone")
                        Text("Call / Leave Voicemail")
                    }
                }
                Button(action: copyToClipboard) {
                    HStack {
                        Image(systemName: "doc.on.doc")
                        Text("Copy letter to clipboard")
                    }
                }
                Button(action: exportPDF) {
                    HStack {
                        Image(systemName: "printer")
                        Text("Download / Print Letter (PDF)")
                    }
                }
            }

            Section(footer: Text("Please be respectful and lawful. Do not spam or harass. Contact only publicly listed addresses.").font(.footnote)) { EmptyView() }
        }
        .navigationTitle("Contact & Opt-Out")
        .alert("Too many sends", isPresented: $showRateLimitAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please wait a few minutes before sending another request to the same recipient.")
        }
        .sheet(isPresented: $showMailComposer) {
            MailComposeView(subject: emailSubject, recipients: [companyEmail], body: emailBody) { result in
                self.mailResult = result
                self.lastSentAt = Date()
            }
        }
    }

    // MARK: - Actions

    func sendEmailTapped() {
        if let last = lastSentAt, Date().timeIntervalSince(last) < 60 {
            showRateLimitAlert = true
            return
        }
        guard MFMailComposeViewController.canSendMail() else {
            // Fallback: open a mailto: URL
            let encodedSubject = emailSubject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let encodedBody = emailBody.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "mailto:\(companyEmail)?subject=\(encodedSubject)&body=\(encodedBody)") {
                UIApplication.shared.open(url)
                self.lastSentAt = Date()
            }
            return
        }
        showMailComposer = true
    }

    func callPhoneTapped() {
        guard let url = URL(string: "tel://\(companyPhone.filter { $0.isNumber })") else { return }
        UIApplication.shared.open(url)
    }

    func copyToClipboard() {
        UIPasteboard.general.string = "Subject: \(emailSubject)\n\n\(emailBody)"
    }

    func exportPDF() {
        // TODO: Implement a basic PDF render of the emailBody using UIGraphicsPDFRenderer
    }
}
