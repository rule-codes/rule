#if Command
    import Foundation

    enum Fixture {
        static func sibling(of filePath: Swift.String, _ relative: Swift.String) -> Swift.String {
            URL(fileURLWithPath: filePath).deletingLastPathComponent()
                .appendingPathComponent(relative).path
        }

        static func ancestor(of filePath: Swift.String, levels: Swift.Int) -> Swift.String {
            var url = URL(fileURLWithPath: filePath)
            for _ in 0..<levels { url.deleteLastPathComponent() }
            return url.path
        }

        static func join(_ base: Swift.String, _ relative: Swift.String) -> Swift.String {
            URL(fileURLWithPath: base).appending(path: relative).path
        }

        static func parent(of path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path).deletingLastPathComponent().path
        }

        static func lastComponent(of path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path).lastPathComponent
        }

        static var temporaryRoot: Swift.String { NSTemporaryDirectory() }

        static func uniqueName() -> Swift.String { UUID().uuidString }

        static func temporaryPath(_ name: Swift.String) -> Swift.String {
            FileManager.default.temporaryDirectory.appending(path: name).path
        }

        static func createDirectory(_ path: Swift.String) throws(Fault) {
            do {
                try FileManager.default.createDirectory(
                    atPath: path,
                    withIntermediateDirectories: true
                )
            } catch {
                throw Fault(error)
            }
        }

        static func remove(_ path: Swift.String) throws(Fault) {
            do {
                try FileManager.default.removeItem(atPath: path)
            } catch {
                throw Fault(error)
            }
        }

        static func exists(_ path: Swift.String) -> Swift.Bool {
            FileManager.default.fileExists(atPath: path)
        }

        static func copy(_ source: Swift.String, to destination: Swift.String) throws(Fault) {
            do {
                try FileManager.default.copyItem(atPath: source, toPath: destination)
            } catch {
                throw Fault(error)
            }
        }

        static func read(_ path: Swift.String) throws(Fault) -> Swift.String {
            do {
                return try Swift.String(contentsOfFile: path, encoding: .utf8)
            } catch {
                throw Fault(error)
            }
        }

        static func write(_ text: Swift.String, to path: Swift.String) throws(Fault) {
            do {
                try text.write(toFile: path, atomically: false, encoding: .utf8)
            } catch {
                throw Fault(error)
            }
        }

        static func write(bytes: [Swift.UInt8], to path: Swift.String) throws(Fault) {
            do {
                try Data(bytes).write(to: URL(fileURLWithPath: path))
            } catch {
                throw Fault(error)
            }
        }

        static func relativeFiles(under root: Swift.String) -> [Swift.String]? {
            FileManager.default.enumerator(atPath: root).map { $0.compactMap { $0 as? Swift.String } }
        }

        static func subdirectories(of path: Swift.String) throws(Fault) -> [Swift.String] {
            do {
                return try FileManager.default.contentsOfDirectory(
                    at: URL(fileURLWithPath: path),
                    includingPropertiesForKeys: [.isDirectoryKey]
                )
                .filter { url in
                    do {
                        return try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
                    } catch {
                        return false
                    }
                }
                .map(\.path)
            } catch {
                throw Fault(error)
            }
        }

        static var setupFailure: any Swift.Error { CocoaError(.fileWriteUnknown) }
    }
#endif
