/* PRD: MailComposeView — wrapper around MFMailComposeViewController */
import SwiftUI
import MessageUI

struct MailComposeView: UIViewControllerRepresentable {
    var subject: String
    var recipients: [String]
    var body: String
    var completion: ((Result<MFMailComposeResult, Error>) -> Void)?

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.setSubject(subject)
        vc.setToRecipients(recipients)
        vc.setMessageBody(body, isHTML: false)
        vc.mailComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(completion: completion)
    }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        var completion: ((Result<MFMailComposeResult, Error>) -> Void)?

        init(completion: ((Result<MFMailComposeResult, Error>) -> Void)? = nil) {
            self.completion = completion
        }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult,
                                   error: Error?) {
            if let error = error {
                completion?(.failure(error))
            } else {
                completion?(.success(result))
            }
            controller.dismiss(animated: true)
        }
    }
}
