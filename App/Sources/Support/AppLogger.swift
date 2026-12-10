import OSLog

enum AppLogger {
    private static let subsystem = "com.alcolife.headroom"
    static let menuBar = Logger(subsystem: subsystem, category: "MenuBar")
    static let panel = Logger(subsystem: subsystem, category: "Panel")
    static let settings = Logger(subsystem: subsystem, category: "Settings")
    static let quotaSync = Logger(subsystem: subsystem, category: "QuotaSync")
    static let reset = Logger(subsystem: subsystem, category: "Reset")
    static let keychain = Logger(subsystem: subsystem, category: "Keychain")
}
