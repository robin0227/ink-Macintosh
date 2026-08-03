import AppKit
import Foundation

/// Reads the same local pet package that Codex uses for its selected avatar.
///
/// Codex stores the selected avatar in `~/.codex/config.toml` and custom pet
/// assets in `~/.codex/pets/<id>/`. Reading these files at render time keeps the
/// board in sync when the user signs in on another Mac or changes pets there.
final class CodexPetFrameProvider {
    static let shared = CodexPetFrameProvider()

    private struct PetManifest: Decodable {
        let id: String
        let spriteVersionNumber: Int
        let spritesheetPath: String
    }

    private let fileManager = FileManager.default
    private var cachedFrame: NSImage?
    private var cachedAvatarID: String?
    private var cachedSpriteURL: URL?
    private var cachedModificationDate: Date?

    private init() {}

    func currentFrame() -> NSImage? {
        let avatarID = selectedAvatarID()
        guard let spriteURL = locateSpriteURL(for: avatarID) else {
            cachedFrame = nil
            cachedAvatarID = avatarID
            cachedSpriteURL = nil
            cachedModificationDate = nil
            return nil
        }

        let modificationDate = (try? spriteURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if cachedAvatarID == avatarID,
           cachedSpriteURL == spriteURL,
           cachedModificationDate == modificationDate,
           let cachedFrame {
            return cachedFrame
        }

        guard let frame = makeIdleFrame(from: spriteURL) else {
            cachedFrame = nil
            cachedAvatarID = avatarID
            cachedSpriteURL = spriteURL
            cachedModificationDate = modificationDate
            return nil
        }

        cachedAvatarID = avatarID
        cachedSpriteURL = spriteURL
        cachedModificationDate = modificationDate
        cachedFrame = frame
        return frame
    }

    private var codexHome: URL {
        if let configuredHome = ProcessInfo.processInfo.environment["CODEX_HOME"],
           !configuredHome.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: configuredHome, isDirectory: true)
        }
        return fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
    }

    private func selectedAvatarID() -> String? {
        let configURL = codexHome.appendingPathComponent("config.toml")
        guard let contents = try? String(contentsOf: configURL, encoding: .utf8) else { return nil }

        for line in contents.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix("selected-avatar-id"),
                  let equalIndex = trimmed.firstIndex(of: "=") else { continue }

            let valueStart = trimmed.index(after: equalIndex)
            let rawValue = String(trimmed[valueStart...]).trimmingCharacters(in: .whitespacesAndNewlines)
            let unquotedValue = rawValue.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            return unquotedValue.isEmpty ? nil : unquotedValue
        }
        return nil
    }

    private func locateSpriteURL(for avatarID: String?) -> URL? {
        let petsRoot = codexHome.appendingPathComponent("pets", isDirectory: true)

        if let avatarID {
            let petID = avatarID.hasPrefix("custom:") ? String(avatarID.dropFirst("custom:".count)) : avatarID
            let directDirectory = petsRoot.appendingPathComponent(petID, isDirectory: true)
            if let directSpriteURL = spriteURL(in: directDirectory) {
                return directSpriteURL
            }

            // Also inspect manifests in case the folder name and manifest id differ.
            if let directories = try? fileManager.contentsOfDirectory(
                at: petsRoot,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) {
                for directory in directories where manifest(in: directory)?.id == petID {
                    if let spriteURL = spriteURL(in: directory) { return spriteURL }
                }
            }
            // A configured avatar that is not present locally must not silently
            // turn into a different pet.
            return nil
        }

        // Older Codex installations may have the pet package but no selected
        // avatar line. In that case use the most recently changed valid package.
        let directories = (try? fileManager.contentsOfDirectory(
            at: petsRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        let candidates: [(url: URL, modificationDate: Date)] = directories.compactMap { directory in
            guard (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                  let spriteURL = spriteURL(in: directory),
                  let modificationDate = (try? spriteURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else {
                return nil
            }
            return (spriteURL, modificationDate)
        }
        return candidates.sorted { $0.modificationDate > $1.modificationDate }.first?.url
    }

    private func manifest(in directory: URL) -> PetManifest? {
        let manifestURL = directory.appendingPathComponent("pet.json")
        guard let data = try? Data(contentsOf: manifestURL) else { return nil }
        return try? JSONDecoder().decode(PetManifest.self, from: data)
    }

    private func spriteURL(in directory: URL) -> URL? {
        guard let manifest = manifest(in: directory), manifest.spriteVersionNumber == 2 else { return nil }
        let path = manifest.spritesheetPath
        let spriteURL: URL
        if path.hasPrefix("/") {
            spriteURL = URL(fileURLWithPath: path)
        } else {
            spriteURL = directory.appendingPathComponent(path)
        }
        return fileManager.fileExists(atPath: spriteURL.path) ? spriteURL : nil
    }

    private func makeIdleFrame(from spriteURL: URL) -> NSImage? {
        let cellSize = NSSize(width: 192, height: 208)
        guard let spriteSheet = NSImage(contentsOf: spriteURL),
              spriteSheet.size.width >= cellSize.width,
              spriteSheet.size.height >= cellSize.height else {
            return nil
        }

        // v2 row 0 is the idle animation. Its first frame is the approved
        // reduced-motion/default frame used for a neutral front-facing avatar.
        let sourceRect = NSRect(
            x: 0,
            y: spriteSheet.size.height - cellSize.height,
            width: cellSize.width,
            height: cellSize.height
        )
        let frame = NSImage(size: cellSize)
        frame.lockFocus()
        NSColor.clear.setFill()
        NSRect(origin: .zero, size: cellSize).fill()
        NSGraphicsContext.current?.imageInterpolation = .high
        spriteSheet.draw(
            in: NSRect(origin: .zero, size: cellSize),
            from: sourceRect,
            operation: .sourceOver,
            fraction: 1
        )
        frame.unlockFocus()
        return frame
    }
}
