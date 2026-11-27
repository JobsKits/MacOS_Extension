import Foundation

@main
enum ReadOnlyProbe {
    static func main() throws {
        let paths = CommandLine.arguments.dropFirst()
        let strict = try SendToCore.volumes()
        let preview = try SendToCore.volumes(requireWriteAccess: false)
        for path in paths {
            let url = URL(fileURLWithPath: path)
            let values = try url.resourceValues(forKeys: [.volumeIsLocalKey, .volumeIsReadOnlyKey, .volumeNameKey])
            print("path=\(path) local=\(String(describing: values.volumeIsLocal)) readOnly=\(String(describing: values.volumeIsReadOnly)) writable=\(FileManager.default.isWritableFile(atPath: path)) strict=\(strict.contains { $0.url.path == path }) preview=\(preview.contains { $0.url.path == path })")
        }
    }
}
