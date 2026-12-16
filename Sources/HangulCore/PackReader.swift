import Foundation

public extension LanguagePack {
    /// Read only public, shipped resources. No bundle is loaded as code.
    static func application(at app: URL, cancelled: @escaping () -> Bool = { false }) -> LanguagePack {
        guard app.isFileURL, app.pathExtension == "app",
              (try? app.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal) == true
        else { return LanguagePack() }
        let root = app.resolvingSymlinksInPath()
        let reader = PackReader(cancelled: cancelled)
        if let resources = reader.folder("Contents/Resources", in: root) {
            reader.apple(resources)
            if let locale = reader.folder("locale", in: resources) { reader.gettext(locale) }
            // T3 has its own action names. Electron's generic browser
            // strings can assign a different meaning to the same verb.
            if reader.t3(root: root, resources: resources) { return reader.pack }
        }
        for name in ["Google Chrome Framework", "Chromium Framework", "Electron Framework"] {
            if let resources = reader.folder("Contents/Frameworks/\(name).framework/Resources", in: root) {
                reader.chromium(resources)
                break
            }
        }
        return reader.pack
    }

    static func appKit(cancelled: @escaping () -> Bool = { false }) -> LanguagePack {
        let reader = PackReader(cancelled: cancelled)
        let path = "/System/Library/Frameworks/AppKit.framework/Resources"
        reader.apple(URL(fileURLWithPath: path).resolvingSymlinksInPath(), system: true)
        return reader.pack
    }
}

/// Used solely on a utility worker. Budgets are per load, not per day or per
/// learner. These caps cover even a large app without walking a bundle tree.
private final class PackReader {
    // A .loctable language can mix literals with nested plural dictionaries.
    // Check each value independently so one plural doesn't discard the table.
    private typealias Table = [String: Any]
    private let portuguese = ["pt_BR", "pt-BR", "pt", "pt_PT", "pt-PT", "Portuguese"]
    private let english = ["en", "en_US", "en-US", "English", "Base", "en_GB", "en-GB"]
    private let korean = ["ko", "ko_KR", "ko-KR", "Korean"]
    private let cancelled: () -> Bool
    private var rowsRemaining = 48_000
    private let maxBytes = 16 * 1024 * 1024
    private let maxFiles = 960
    private let maxEntries = 18_000
    private(set) var pack = LanguagePack()

    init(cancelled: @escaping () -> Bool) { self.cancelled = cancelled }

    private var stopped: Bool {
        if pack.filesRead >= maxFiles || rowsRemaining <= 0 || pack.count >= maxEntries ||
            pack.bytesRead >= maxBytes {
            pack.truncated = true
            return true
        }
        return cancelled()
    }

    // Frameworks commonly have an internal Versions/Current symlink. Allow
    // those, but reject folders that redirect out of the local app.
    func folder(_ relative: String, in root: URL) -> URL? {
        let path = root.appendingPathComponent(relative, isDirectory: true).resolvingSymlinksInPath()
        guard path.path.hasPrefix(root.path + "/"),
              (try? path.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        else { return nil }
        return path
    }

    private func localization(_ names: [String], in root: URL) -> URL? {
        for name in names {
            if let path = folder(name + ".lproj", in: root) { return path }
        }
        return nil
    }

    private func read(_ file: URL) -> Data? {
        guard !stopped else { return nil }
        pack.filesRead += 1
        guard let props = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              props.isRegularFile == true, props.isSymbolicLink != true,
              let size = props.fileSize, size > 0 else { return nil }
        guard size <= min(6 * 1024 * 1024, maxBytes - pack.bytesRead) else {
            pack.truncated = true
            return nil
        }
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        pack.bytesRead += size
        guard let data = try? handle.read(upToCount: size), data.count == size else { return nil }
        return data
    }

    private func dictionary(_ url: URL) -> NSDictionary? {
        guard let data = read(url) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? NSDictionary
    }

    private func files(_ root: URL?, extension suffix: String) -> [String: URL] {
        guard let root, let list = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [], options: [.skipsSubdirectoryDescendants, .skipsHiddenFiles]
        ) else { return [:] }
        var result = [String: URL]()
        for case let file as URL in list.prefix(4096) {
            if cancelled() { break }
            guard file.pathExtension == suffix else { continue }
            let name = file.deletingPathExtension().lastPathComponent
            guard !name.isEmpty, name.utf8.count <= 128,
                  !["InfoPlist", "ServicesMenu", "AppKitErrors"].contains(name) else { continue }
            result[name] = file
        }
        return result
    }

    func apple(_ root: URL, system: Bool = false) {
        let tables = files(root, extension: "loctable")
        let pt = files(localization(portuguese, in: root), extension: "strings")
        let en = files(localization(english, in: root), extension: "strings")
        let ko = files(localization(korean, in: root), extension: "strings")
        let names = Set(tables.keys).union(pt.keys).union(en.keys).union(ko.keys)
        let ui = Set(["Common", "MenuCommands", "Toolbar", "FindPanel", "NSFindPanel", "FontManager",
                      "SavePanel", "NSLocalSavePanel", "NSRemoteSavePanel", "TextFinder", "WindowTabs",
                      "NSPreferences", "NSFontPanel", "NSToolbarConfigPanel", "Printing", "TextSystem",
                      "NSInspectorBarItems", "Undo", "NSTextViewContextMenu", "NSSearchBar"])
        let ordered = names.filter { !system || ui.contains($0) }.sorted {
            (priority($0), $0) < (priority($1), $1)
        }
        for name in ordered.prefix(480) {
            guard !stopped else { break }
            autoreleasepool {
                let kind = LanguagePack.Kind(table: name)
                if let file = tables[name], let languages = dictionary(file) {
                    func get(_ identifiers: [String]) -> Table? {
                        for identifier in identifiers {
                            if let values = languages[identifier] as? Table, !values.isEmpty { return values }
                        }
                        return nil
                    }
                    let target = get(korean)
                    add(get(portuguese), language: .pt, target: target, kind: kind)
                    addEnglish(get(english), target: target, kind: kind)
                }
                if pt[name] != nil || en[name] != nil || ko[name] != nil {
                    func get(_ url: URL?) -> Table? {
                        guard let url else { return nil }
                        return dictionary(url) as? Table
                    }
                    let target = get(ko[name])
                    add(get(pt[name]), language: .pt, target: target, kind: kind)
                    addEnglish(get(en[name]), target: target, kind: kind)
                }
            }
        }
        if ordered.count > 480 { pack.truncated = true }
    }

    private func priority(_ name: String) -> Int {
        if name == "Localizable" || name == "LocalizableMerged" { return 0 }
        if LanguagePack.Kind(table: name) != .generic { return 1 }
        return 2
    }

    private func addEnglish(_ source: Table?, target: Table?, kind: LanguagePack.Kind) {
        if let source {
            add(source, language: .en, target: target, kind: kind)
        } else if let target {
            for (key, value) in target {
                if stopped { break }
                rowsRemaining -= 1
                guard let ko = value as? String, CommandText.looksLikeSource(key) else { continue }
                pack.add(key, language: .en, korean: ko, key: key, kind: kind)
            }
        }
    }

    func gettext(_ root: URL) {
        func catalogs(_ locales: [String]) -> [String: URL] {
            for name in locales {
                if let dir = folder(name + "/LC_MESSAGES", in: root) {
                    let entries = files(dir, extension: "mo")
                    if !entries.isEmpty { return entries }
                }
            }
            return [:]
        }
        let pt = catalogs(["pt_BR.UTF-8", "pt_BR", "pt", "pt_PT"])
        let ko = catalogs(["ko_KR.UTF-8", "ko_KR", "ko"])
        for name in Set(pt.keys).union(ko.keys).sorted().prefix(12) {
            guard !stopped else { return }
            let source = pt[name].flatMap(read).flatMap(Gettext.read) ?? [:]
            let target = ko[name].flatMap(read).flatMap(Gettext.read) ?? [:]
            add(source, language: .pt, target: target, kind: .generic)
            for key in Set(source.keys).union(target.keys) {
                guard !stopped else { return }
                rowsRemaining -= 1
                guard let label = key.split(separator: "\u{04}").last else { continue }
                pack.add(String(label), language: .en, korean: target[key], key: key, kind: .generic)
            }
        }
    }

    private func isLocalFile(_ url: URL) -> Int? {
        guard let props = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              props.isRegularFile == true, props.isSymbolicLink != true else { return nil }
        return props.fileSize
    }

    func t3(root: URL, resources: URL) -> Bool {
        let archive = resources.appendingPathComponent("app.asar")
        guard !stopped, let length = isLocalFile(archive),
              let contents = folder("Contents", in: root),
              dictionary(contents.appendingPathComponent("Info.plist"))?["CFBundleIdentifier"] as? String == T3Catalog.bundleID,
              !stopped, let file = try? FileHandle(forReadingFrom: archive) else { return false }
        defer { try? file.close() }
        pack.filesRead += 1
        guard let translations = T3Catalog.read(length: length, cancelled: cancelled, bytes: { offset, size in
            guard size <= self.maxBytes - self.pack.bytesRead else { self.pack.truncated = true; return nil }
            do {
                try file.seek(toOffset: UInt64(offset))
                self.pack.bytesRead += size
                return try file.read(upToCount: size)
            } catch { return nil }
        }) else { return false }
        let before = pack.count
        add(translations.portuguese, language: .pt, target: translations.korean, kind: .generic)
        add(translations.english, language: .en, target: translations.korean, kind: .generic)
        return pack.count > before
    }

    func chromium(_ root: URL) {
        func get(_ names: [String]) -> Table? {
            guard let localized = localization(names, in: root),
                  let data = read(localized.appendingPathComponent("locale.pak")) else { return nil }
            return ChromiumStrings.read(data)
        }
        let target = get(korean)
        add(get(portuguese), language: .pt, target: target, kind: .generic)
        add(get(english), language: .en, target: target, kind: .generic)
    }

    private func add(_ table: Table?, language: SourceLanguage, target: Table?, kind: LanguagePack.Kind) {
        guard let table else { return }
        for (key, raw) in table {
            if rowsRemaining % 128 == 0 && stopped { break }
            guard pack.count < maxEntries else { pack.truncated = true; break }
            rowsRemaining -= 1
            guard let source = raw as? String else { continue }
            let value = target?[key]
            guard value == nil || value is String else { continue }
            pack.add(source, language: language, korean: value as? String, key: key, kind: kind)
        }
    }
}
