#if Command
    import Byte
    import File_System
    package import Rule

    import struct Swift.String

    extension Rule.CI {
        package enum Validation {}
    }

    extension Rule.CI.Validation {

        internal static func text(at path: Swift.String) -> Swift.String? {
            let filePath: File.Path
            do { filePath = try File.Path(path) } catch { return nil }
            do throws(Either<File.System.Read.Full.Error, Never>) {
                return try File(filePath).read.full { bytes in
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

        internal static func strictText(at path: Swift.String) -> Swift.String? {
            let filePath: File.Path
            do { filePath = try File.Path(path) } catch { return nil }
            do throws(Either<File.System.Read.Full.Error, Never>) {
                return try File(filePath).read.full { bytes in
                    var storage = [Byte]()
                    storage.reserveCapacity(bytes.count)
                    for index in bytes.indices {
                        storage.append(bytes[index])
                    }
                    return Swift.String(validating: storage, as: Swift.UTF8.self)
                }
            } catch {
                return nil
            }
        }

        internal static func names(at path: Swift.String) -> [Swift.String]? {
            let filePath: File.Path
            do { filePath = try File.Path(path) } catch { return nil }
            let entries: [File.Directory.Entry]
            do { entries = try File.Directory.Contents.list(at: .init(filePath)) } catch { return nil }
            return entries.map { Swift.String(lossy: $0.name) }
        }

        internal static func exists(_ path: Swift.String) -> Swift.Bool {
            let filePath: File.Path
            do { filePath = try File.Path(path) } catch { return false }
            return File.System.Stat.exists(at: filePath)
        }

        internal static func isDirectory(_ path: Swift.String) -> Swift.Bool {
            let filePath: File.Path
            do { filePath = try File.Path(path) } catch { return false }
            return File(filePath).stat.isDirectory
        }

        internal static func isFile(_ path: Swift.String) -> Swift.Bool {
            let filePath: File.Path
            do { filePath = try File.Path(path) } catch { return false }
            return File(filePath).stat.isFile
        }

        internal static func filesRecursively(at path: Swift.String) -> [Swift.String] {
            var results: [Swift.String] = []
            walk(path, relative: "", into: &results)
            return results.sorted()
        }

        private static func walk(
            _ directory: Swift.String,
            relative prefix: Swift.String,
            into results: inout [Swift.String]
        ) {
            guard let entries = names(at: directory)?.sorted() else { return }
            for name in entries {
                let child = "\(directory)/\(name)"
                let relative = prefix.isEmpty ? name : "\(prefix)/\(name)"
                if isDirectory(child) {
                    walk(child, relative: relative, into: &results)
                } else {
                    results.append(relative)
                }
            }
        }
    }
#endif
