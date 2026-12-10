import Foundation

actor AntigravityQuotaService {
    private let scanner = AntigravityUsageScanner()
    func read(manual: Bool) async -> AntigravityUsage {
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".gemini")
        async let metrics = scanner.scan(root: root)
        let account = AntigravityAccount.read(manual: manual)
        var usage = await metrics
        usage.account = account
        usage.didCheckAccount = true
        if let account { usage.updatedAt = account.updatedAt }
        return usage
    }
}
