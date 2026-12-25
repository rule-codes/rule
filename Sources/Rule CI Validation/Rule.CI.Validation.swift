#if Command
    import Byte
    import File_System
    package import Rule

    import struct Swift.String

    extension Rule.CI {
        package enum Validation {}
    }

    extension Rule.CI.Validation {

        internal static func text(at path: File.Path) -> Swift.String? {
            do throws(Either<File.System.Read.Full.Error, Never>) {
                return try File(path).read.full { bytes in
                    var storage = [Byte]()
                    storage.reserveCapacity(bytes.count)
                    for index in bytes.indices {
                        storage.append(bytes[index])
                    }
                    return Swift.String(decoding: storage, as: Swift.UTF8.self)
                }
            } catch {
                return nil
            }
        }

        internal static func names(at directory: File.Directory) -> [Swift.String]? {
            let entries: [File.Directory.Entry]
            do { entries = try File.Directory.Contents.list(at: directory) } catch { return nil }
            return entries.map { Swift.String(lossy: $0.name) }
        }
    }
#endif
