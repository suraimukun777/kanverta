import OSLog

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.kanverta"

    static let conversion = Logger(subsystem: subsystem, category: "conversion")
    static let currency = Logger(subsystem: subsystem, category: "currency")
    static let camera = Logger(subsystem: subsystem, category: "camera")
    static let formula = Logger(subsystem: subsystem, category: "formula")
    static let network = Logger(subsystem: subsystem, category: "network")
    static let widget = Logger(subsystem: subsystem, category: "widget")
    static let data = Logger(subsystem: subsystem, category: "data")
    static let store = Logger(subsystem: subsystem, category: "store")
    static let export = Logger(subsystem: subsystem, category: "export")
    static let location = Logger(subsystem: subsystem, category: "location")
    static let app = Logger(subsystem: subsystem, category: "app")
}
