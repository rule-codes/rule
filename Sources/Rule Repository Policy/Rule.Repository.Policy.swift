#if Command
    import Byte
    import File_System
    public import Rule

    import struct Swift.String

    extension Rule.Repository {
        public enum Policy {}
    }

    extension Rule.Repository.Policy {
        static func text(at path: File.Path) -> Swift.String? {
            do throws(Either<File.System.Read.Full.Error, Never>) {
                return try File(path).read.full { view in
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

        static func names(at directory: File.Directory) -> [Swift.String]? {
            let entries: [File.Directory.Entry]
            do { entries = try File.Directory.Contents.list(at: directory) } catch { return nil }
            return entries.map { Swift.String(lossy: $0.name) }
        }

        static func isDirectory(at path: File.Path) -> Swift.Bool { File(path).stat.isDirectory }
    }
#endif
