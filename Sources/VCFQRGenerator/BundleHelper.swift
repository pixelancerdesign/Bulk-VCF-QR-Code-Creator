import Foundation

extension Bundle {
    /// The resource bundle for VCFQRGenerator.
    ///
    /// The SPM-generated `Bundle.module` accessor embeds an absolute path to the
    /// developer's build directory as a fallback. That path doesn't exist on any
    /// other machine, causing a `fatalError` crash at launch.
    ///
    /// This property searches the three locations the bundle can legitimately live:
    ///  1. `Contents/Resources/`  – standard macOS .app install (codesign-compatible)
    ///  2. Next to the executable – `swift run` / development binary
    ///  3. `.app` root            – last resort (matches the SPM accessor's primary path)
    static var appResources: Bundle {
        let bundleName = "VCFQRGenerator_VCFQRGenerator.bundle"

        // 1. Standard .app location: Contents/Resources/<bundle>
        if let resourceURL = Bundle.main.resourceURL,
           let bundle = Bundle(url: resourceURL.appendingPathComponent(bundleName)) {
            return bundle
        }

        // 2. Development: bundle placed next to the linked executable
        if let execURL = Bundle.main.executableURL?.deletingLastPathComponent(),
           let bundle = Bundle(url: execURL.appendingPathComponent(bundleName)) {
            return bundle
        }

        // 3. .app root (matches SPM accessor's primary search path)
        let rootURL = Bundle.main.bundleURL.appendingPathComponent(bundleName)
        if let bundle = Bundle(url: rootURL) {
            return bundle
        }

        // Should never reach here in a correctly assembled app.
        return Bundle.main
    }
}
