import Foundation

// What the files shared with the Mac expect to find around them, in the size the phone needs.

/// Keychain items of the shared files start with the app's own id, never written in the code.
let jarvisBundleID = Bundle.main.bundleIdentifier ?? "jarvis.iphone"

/// The phone's own settings. The keys of the AI services are not here: they live in the Keychain.
struct JarvisConfig: Codable {
    var userName = ""
    var userAbout = ""
    var universityName = ""
    var universityServer = ""
    var universityAgent = ""

    static let directory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("JARVIS", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private static let file = directory.appendingPathComponent("config.json")

    static func load() -> JarvisConfig {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(JarvisConfig.self, from: $0) } ?? JarvisConfig()
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        // Readable only while the phone has been unlocked at least once since it was turned on.
        try? data.write(to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// On the phone the diagnostics only go to the console, in debug builds.
enum Diagnostics {
    static func log(_ line: String) {
        #if DEBUG
        print(line)
        #endif
    }
}
