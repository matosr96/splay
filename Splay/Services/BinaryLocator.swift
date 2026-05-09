import Foundation

enum BinaryLocator {
    static var unar: URL {
        guard let url = Bundle.main.url(forResource: "unar", withExtension: nil) else {
            fatalError("unar binary missing from bundle. Check Copy Files build phase.")
        }
        return url
    }

    static var lsar: URL {
        guard let url = Bundle.main.url(forResource: "lsar", withExtension: nil) else {
            fatalError("lsar binary missing from bundle. Check Copy Files build phase.")
        }
        return url
    }
}
