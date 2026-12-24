import Foundation

public final class UserDefaultsPreferencesStore: PreferencesStoring, @unchecked Sendable {
    public static let defaultKey = "com.cleaningtime.preferences.v1"

    private let userDefaults: UserDefaults
    private let storageKey: String
    private let lock = NSLock()

    public init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = UserDefaultsPreferencesStore.defaultKey
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
    }

    public func load() -> CleaningPreferences {
        lock.withLock {
            guard let data = userDefaults.data(forKey: storageKey),
                  let decoded = try? JSONDecoder().decode(CleaningPreferences.self, from: data) else {
                return .default
            }
            return decoded.validated()
        }
    }

    public func save(_ preferences: CleaningPreferences) {
        let validated = preferences.validated()
        lock.withLock {
            guard let data = try? JSONEncoder().encode(validated) else {
                return
            }
            userDefaults.set(data, forKey: storageKey)
        }
    }
}
