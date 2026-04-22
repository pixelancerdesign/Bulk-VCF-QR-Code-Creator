import CoreImage
import CoreGraphics
import AppKit

enum PNGQRGenerator {
    /// Generates PNG data for a QR code at the given pixel size.
    static func generate(
        from text: String,
        foreground: String = "#000000",
        background: String = "#ffffff",
        size: Int = 1024
    ) -> Data? {
        guard let data = text.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let ciImage = filter.outputImage else { return nil }

        let ciCtx = CIContext()
        guard let src = ciCtx.createCGImage(ciImage, from: ciImage.extent,
                                            format: .RGBA8,
                                            colorSpace: CGColorSpaceCreateDeviceRGB())
        else { return nil }

        let qrW = src.width
        let qrH = src.height
        guard let cfData = src.dataProvider?.data,
              let ptr   = CFDataGetBytePtr(cfData) else { return nil }
        let bytesPerRow = src.bytesPerRow
        let bytesPerPx  = src.bitsPerPixel / 8

        func rgba(_ hex: String) -> (CGFloat, CGFloat, CGFloat) {
            let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            var rgb: UInt64 = 0
            Scanner(string: h).scanHexInt64(&rgb)
            return (CGFloat((rgb >> 16) & 0xff) / 255,
                    CGFloat((rgb >>  8) & 0xff) / 255,
                    CGFloat( rgb        & 0xff) / 255)
        }
        let (fgR, fgG, fgB) = rgba(foreground)
        let (bgR, bgG, bgB) = rgba(background)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let ctx = CGContext(data: nil,
                                  width: size, height: size,
                                  bitsPerComponent: 8, bytesPerRow: size * 4,
                                  space: colorSpace, bitmapInfo: bitmapInfo.rawValue)
        else { return nil }

        let scale = CGFloat(size) / CGFloat(qrW)

        ctx.setFillColor(red: bgR, green: bgG, blue: bgB, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

        ctx.setFillColor(red: fgR, green: fgG, blue: fgB, alpha: 1)
        for y in 0..<qrH {
            for x in 0..<qrW {
                let offset = y * bytesPerRow + x * bytesPerPx
                if ptr[offset] < 128 {
                    ctx.fill(CGRect(
                        x: CGFloat(x) * scale,
                        y: CGFloat(qrH - y - 1) * scale,
                        width: scale, height: scale
                    ))
                }
            }
        }

        guard let cgResult = ctx.makeImage() else { return nil }
        let nsImage = NSImage(cgImage: cgResult, size: NSSize(width: size, height: size))
        guard let tiff = nsImage.tiffRepresentation,
              let rep  = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [.compressionFactor: 1.0])
    }
}
