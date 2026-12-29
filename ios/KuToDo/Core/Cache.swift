import Foundation

struct Cache: Sendable {
    let file: URL

    #if os(Linux)
    static let root = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/share")
    #else
    static let root = URL.applicationSupportDirectory
    #endif

    init(_ account: Account, root: URL = Cache.root) {
        let server = Data(account.origin.absoluteString.utf8).base64EncodedString().replacing("/", with: "_")
        file = root.appending(path: "KuToDo/\(server)/\(account.session.user.id).json")
    }

    func load() throws -> Workspace {
        do {
            return try JSONDecoder().decode(Workspace.self, from: Data(contentsOf: file))
        } catch CocoaError.fileReadNoSuchFile {
            return Workspace()
        }
    }

    func save(_ workspace: Workspace) throws {
        var directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        options.insert(.completeFileProtection)
        #endif
        try JSONEncoder().encode(workspace).write(to: file, options: options)
    }

    func clear() throws {
        do { try FileManager.default.removeItem(at: file) }
        catch CocoaError.fileNoSuchFile { return }
    }
}
