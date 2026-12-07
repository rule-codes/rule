public import Rule_Model
import Byte
import File_System
import struct Swift.String

extension Rule.Repository {
    public enum Policy {}
}

extension Rule.Repository.Policy {
    /// The UTF-8 text of the file at `path`, or `nil` when the path is
    /// invalid, missing, or unreadable.
    static func text(at path: Swift.String) -> Swift.String? {
        let filePath: File.Path
        do { filePath = try File.Path(path) } catch { return nil }
        do throws(Either<File.System.Read.Full.Error, Never>) {
            return try File(filePath).read.full { view in
                var storage = [Byte]()
                storage.reserveCapacity(view.count)
                for index in view.indices {
                    storage.append(view[index])
                }
                return Swift.String(decoding: storage, as: Swift.UTF8.self)
            }
        } catch {
            return nil
        }
    }

    /// The entry names of the directory at `path`, or `nil` when the
    /// path is invalid, missing, or not a directory.
    static func names(at path: Swift.String) -> [Swift.String]? {
        let filePath: File.Path
        do { filePath = try File.Path(path) } catch { return nil }
        let entries: [File.Directory.Entry]
        do { entries = try File.Directory.Contents.list(at: .init(filePath)) } catch { return nil }
        return entries.map { Swift.String(lossy: $0.name) }
    }

    /// Whether a directory exists at `path`.
    static func isDirectory(at path: Swift.String) -> Swift.Bool {
        let filePath: File.Path
        do { filePath = try File.Path(path) } catch { return false }
        return File(filePath).stat.isDirectory
    }
}
