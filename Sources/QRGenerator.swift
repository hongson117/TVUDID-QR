import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

enum QRPayloadMode: String, CaseIterable {
    case udidOnly
    case fullSummary
}

enum QRGenerator {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func payload(
        udid: String,
        result: UDIDExtractionResult,
        mode: QRPayloadMode
    ) -> String {
        switch mode {
        case .udidOnly:
            return udid
        case .fullSummary:
            var lines: [String] = [
                "UDID: \(udid)",
                "Model: \(result.deviceModelName) (\(result.deviceModelID))",
                "tvOS: \(result.osVersion)"
            ]
            if let team = result.profile?.teamName {
                lines.append("Team: \(team)")
            }
            return lines.joined(separator: "\n")
        }
    }

    /// Generates a crisp, nearest-neighbor scaled QR code image with a clean white quiet zone
    /// so phone cameras scan reliably from sofa distance on bright or dark TV screens.
    static func makeImage(for text: String, targetPixelSize: CGFloat = 900) -> UIImage? {
        guard let data = text.data(using: .utf8), !data.isEmpty else { return nil }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let extent = outputImage.extent.integral
        guard extent.width > 0, extent.height > 0 else { return nil }

        let scale = max(1, floor(targetPixelSize / max(extent.width, extent.height)))
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else {
            return nil
        }

        let qrSize = CGSize(width: scaled.extent.width, height: scaled.extent.height)
        let quietZone = floor(max(qrSize.width, qrSize.height) * 0.08)
        let totalSize = CGSize(
            width: qrSize.width + quietZone * 2,
            height: qrSize.height + quietZone * 2
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: totalSize, format: format)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: totalSize))
            ctx.cgContext.interpolationQuality = .none
            ctx.cgContext.translateBy(x: 0, y: totalSize.height)
            ctx.cgContext.scaleBy(x: 1, y: -1)
            ctx.cgContext.draw(
                cgImage,
                in: CGRect(x: quietZone, y: quietZone, width: qrSize.width, height: qrSize.height)
            )
        }
    }
}
