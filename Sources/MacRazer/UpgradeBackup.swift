// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit

enum UpgradeBackup {
    struct Snapshot: Codable {
        let target: String
        let preferences: Data
        let images: [String: Data]
        var restored = false
    }

    static func save(for version: String, root: URL = StoreDirectory.default,
                     defaults: UserDefaults = .standard, domain: String? = Bundle.main.bundleIdentifier) throws {
        guard let domain else { throw CocoaError(.fileWriteUnknown) }
        let prefs = defaults.persistentDomain(forName: domain) ?? [:]
        let data = try PropertyListSerialization.data(fromPropertyList: prefs, format: .binary, options: 0)
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var images = [String: Data]()
        for photo in BasiliskPhoto.allCases {
            let file = root.appendingPathComponent("Basilisk/\(photo.rawValue).png")
            if fm.fileExists(atPath: file.path) { images[photo.rawValue] = try Data(contentsOf: file) }
        }
        let snapshot = Snapshot(target: version, preferences: data, images: images)
        let file = root.appendingPathComponent("Upgrade.plist")
        let bytes = try PropertyListEncoder().encode(snapshot)
        try bytes.write(to: file, options: .atomic)
        guard try Data(contentsOf: file) == bytes else { throw CocoaError(.fileWriteUnknown) }
    }

    static func restore(version: String, root: URL, defaults: UserDefaults, domain: String) throws {
        let file = root.appendingPathComponent("Upgrade.plist")
        let fm = FileManager.default
        guard fm.fileExists(atPath: file.path) else { return }
        var snapshot = try PropertyListDecoder().decode(Snapshot.self, from: Data(contentsOf: file))
        guard !snapshot.restored, version == snapshot.target else { return }
        guard let prefs = try PropertyListSerialization.propertyList(from: snapshot.preferences, format: nil) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
        let current = defaults.persistentDomain(forName: domain) ?? [:]
        for (key, value) in prefs where current[key] == nil {
            defaults.set(value, forKey: key)
        }
        let saved = defaults.persistentDomain(forName: domain) ?? [:]
        for key in prefs.keys where key.hasPrefix("buttonMappings") {
            guard let value = saved[key] as? NSObject, value.isEqual(prefs[key]) else { throw CocoaError(.fileReadCorruptFile) }
        }
        let folder = root.appendingPathComponent("Basilisk")
        for photo in BasiliskPhoto.allCases {
            guard let bytes = snapshot.images[photo.rawValue] else { continue }
            let dest = folder.appendingPathComponent(photo.rawValue + ".png")
            if !fm.fileExists(atPath: dest.path) {
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
                try bytes.write(to: dest, options: .atomic)
            }
            guard try Data(contentsOf: dest) == bytes else { throw CocoaError(.fileReadCorruptFile) }
        }
        snapshot.restored = true
        try PropertyListEncoder().encode(snapshot).write(to: file, options: .atomic)
    }

    @MainActor static func restoreIfNeeded() {
        guard let domain = Bundle.main.bundleIdentifier else { return }
        do {
            try restore(version: AppInfo.displayVersion, root: StoreDirectory.default, defaults: .standard, domain: domain)
        } catch {
            let alert = NSAlert()
            alert.messageText = "更新后的配置校验未通过"
            alert.informativeText = "请检查按键和图片。备份位置为 " + StoreDirectory.default.appendingPathComponent("Upgrade.plist").path
            alert.runModal()
        }
    }
}
