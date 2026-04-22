import CoreImage
import CoreGraphics

enum SVGQRGenerator {
    /// Generates an SVG string for a QR code.
    /// - `sizeAttribute`: optional explicit size string added as `width`/`height` on the SVG element.
    ///   Accepts any CSS value — e.g. `"500"` (px) or `"5cm"`.  When nil, no explicit size is set
    ///   and the SVG scales to its container.
    static func generate(
        from text: String,
        foreground: String = "#000000",
        background: String = "#ffffff",
        padding: Int = 4,
        sizeAttribute: String? = nil
    ) -> String? {
        guard let data = text.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }

        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")

        guard let ciImage = filter.outputImage else { return nil }

        let context = CIContext()
        guard let cgImage = context.createCGImage(
            ciImage,
            from: ciImage.extent,
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        ) else { return nil }

        let width  = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return nil }

        guard let cfData = cgImage.dataProvider?.data,
              let ptr   = CFDataGetBytePtr(cfData) else { return nil }
        let bytesPerRow   = cgImage.bytesPerRow
        let bytesPerPixel = cgImage.bitsPerPixel / 8

        let totalW = width  + padding * 2
        let totalH = height + padding * 2

        var rects = ""
        rects.reserveCapacity(width * height * 40)

        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * bytesPerPixel
                if ptr[offset] < 128 {
                    rects += "<rect x=\"\(x + padding)\" y=\"\(y + padding)\" width=\"1\" height=\"1\"/>"
                }
            }
        }

        let sizeAttrs = sizeAttribute.map { " width=\"\($0)\" height=\"\($0)\"" } ?? ""

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(totalW) \(totalH)"\(sizeAttrs) shape-rendering="crispEdges">
        <rect width="\(totalW)" height="\(totalH)" fill="\(background)"/>
        <g fill="\(foreground)">\(rects)</g>
        </svg>
        """
    }
}
