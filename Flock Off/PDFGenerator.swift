/* PRD: PDFGenerator — creates printable PDF for certified mail, timestamped and auditable. */
import UIKit
import Foundation
import CoreText

final class PDFGenerator {
    enum PDFError: Error {
        case fileWriteFailed
    }

    /// Creates a simple letter-style PDF and writes it to temporary directory. Returns the file URL.
    func createLetterPDF(title: String, body: String, paperSize: CGSize = CGSize(width: 612, height: 792)) throws -> URL {
        let format = UIGraphicsPDFRendererFormat()
        let metadata: [String: Any] = [
            kCGPDFContextTitle as String: title,
            kCGPDFContextCreator as String: "FlockOff App",
            kCGPDFContextAuthor as String: "FlockOff User"
        ]
        format.documentInfo = metadata as [String: Any]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: paperSize), format: format)

        let data = renderer.pdfData { ctx in
            ctx.beginPage()
            let margin: CGFloat = 40
            let textRect = CGRect(x: margin, y: margin, width: paperSize.width - margin*2, height: paperSize.height - margin*2)

            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .left
            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 14),
                .paragraphStyle: paragraphStyle
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .paragraphStyle: paragraphStyle
            ]

            let timestamp = ISO8601DateFormatter().string(from: Date())
            let headerString = "\(title)\n\nGenerated: \(timestamp)\n\n"
            headerString.draw(at: CGPoint(x: textRect.minX, y: textRect.minY), withAttributes: headerAttrs)

            let bodyStartY = textRect.minY + 50
            let availableRect = CGRect(x: textRect.minX, y: bodyStartY, width: textRect.width, height: textRect.height - 50)
            let attrBody = NSAttributedString(string: body, attributes: bodyAttrs)
            let framesetter = CTFramesetterCreateWithAttributedString(attrBody as CFAttributedString)
            let path = CGMutablePath()
            path.addRect(availableRect)
            let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, attrBody.length), path, nil)
            CTFrameDraw(frame, ctx.cgContext)
        }

        let filename = "OptOut_\(Int(Date().timeIntervalSince1970)).pdf"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: tempURL)
            return tempURL
        } catch {
            throw PDFError.fileWriteFailed
        }
    }
}
