import Foundation

/// A uniquely named temporary directory holding an empty `target`, a `live`
/// symbolic link to it and a `broken` symbolic link to `missing`.
struct Fixture {
    let root: URL = FileManager.default.temporaryDirectory
        .appending(path: UUID().uuidString)

    var path: Swift.String { root.path }

    private var target: URL { root.appending(path: "target") }

    func createDirectory() throws(Fault) {
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        } catch {
            throw Fault(error)
        }
    }

    func remove() {
        do {
            try FileManager.default.removeItem(at: root)
        } catch {}
    }

    func createEmptyTarget() -> Swift.Bool {
        FileManager.default.createFile(atPath: target.path, contents: Data())
    }

    func linkLiveToTarget() throws(Fault) {
        do {
            try FileManager.default.createSymbolicLink(
                at: root.appending(path: "live"),
                withDestinationURL: target
            )
        } catch {
            throw Fault(error)
        }
    }

    func linkBrokenToMissing() throws(Fault) {
        do {
            try FileManager.default.createSymbolicLink(
                atPath: root.appending(path: "broken").path,
                withDestinationPath: "missing"
            )
        } catch {
            throw Fault(error)
        }
    }
}
