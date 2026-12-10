import Foundation
import HeadroomCore
import Testing

struct AppAppearanceModeTests {
    @Test func preferenceValues() {
        #expect(AppAppearanceMode.allCases == [.system, .light, .dark])
        #expect(AppAppearanceMode.allCases.map(\.rawValue) == ["system", "light", "dark"])
        #expect(AppAppearanceMode.resolve(rawValue: nil) == .system)
        #expect(AppAppearanceMode.resolve(rawValue: "sepia") == .system)
    }

    @Test(arguments: AppAppearanceMode.allCases)
    func roundTrip(_ mode: AppAppearanceMode) throws {
        #expect(AppAppearanceMode.resolve(rawValue: mode.rawValue) == mode)
        let data = try JSONEncoder().encode(mode)
        #expect(try JSONDecoder().decode(AppAppearanceMode.self, from: data) == mode)
    }

    @Test func titles() {
        #expect(AppAppearanceMode.allCases.map { $0.displayTitle(chinese: true) } == ["跟随系统", "浅色", "深色"])
        #expect(AppAppearanceMode.allCases.map { $0.displayTitle(chinese: false) } == ["System", "Light", "Dark"])
    }
}
