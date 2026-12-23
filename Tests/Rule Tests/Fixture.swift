#if Command
    import Foundation
    import Git
    import Git_Client

    enum Fixture {
        static func uniqueName() -> Swift.String { UUID().uuidString }

        static func temporaryPath(_ name: Swift.String) -> Swift.String {
            FileManager.default.temporaryDirectory.appending(path: name).path
        }

        static func resolvedTemporaryPath(_ name: Swift.String) -> Swift.String {
            FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
                .appending(path: name).path
        }

        static var temporaryRoot: Swift.String { NSTemporaryDirectory() }

        static func join(_ base: Swift.String, _ relative: Swift.String) -> Swift.String {
            URL(fileURLWithPath: base).appending(path: relative).path
        }

        static func parent(of path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path).deletingLastPathComponent().path
        }

        static func sibling(of filePath: Swift.String, _ relative: Swift.String) -> Swift.String {
            URL(fileURLWithPath: filePath).deletingLastPathComponent().appending(path: relative).path
        }

        static func lastComponent(of path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path).lastPathComponent
        }

        static func standardized(_ path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path).standardizedFileURL.path
        }

        static func resolvingSymlinks(_ path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        }

        static func createDirectory(_ path: Swift.String) throws(Fault) {
            do {
                try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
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

        @discardableResult
        static func makeDirectory(_ path: Swift.String) -> Swift.Bool {
            do {
                try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
                return true
            } catch {
                return false
            }
        }

        @discardableResult
        static func link(_ path: Swift.String, to destination: Swift.String) -> Swift.Bool {
            do {
                try FileManager.default.createSymbolicLink(atPath: path, withDestinationPath: destination)
                return true
            } catch {
                return false
            }
        }

        @discardableResult
        static func discard(_ path: Swift.String) -> Swift.Bool {
            do {
                try FileManager.default.removeItem(atPath: path)
                return true
            } catch {
                return false
            }
        }

        static func exists(_ path: Swift.String) -> Swift.Bool {
            FileManager.default.fileExists(atPath: path)
        }

        static func isDirectory(_ path: Swift.String) -> Swift.Bool {
            var directory: ObjCBool = false
            return unsafe FileManager.default.fileExists(atPath: path, isDirectory: &directory)
                && directory.boolValue
        }

        static func contents(ofDirectory path: Swift.String) throws(Fault) -> [Swift.String] {
            do {
                return try FileManager.default.contentsOfDirectory(atPath: path)
            } catch {
                throw Fault(error)
            }
        }

        static func move(_ source: Swift.String, to destination: Swift.String) throws(Fault) {
            do {
                try FileManager.default.moveItem(atPath: source, toPath: destination)
            } catch {
                throw Fault(error)
            }
        }

        static func createSymbolicLink(atPath path: Swift.String, destinationPath: Swift.String) throws(Fault) {
            do {
                try FileManager.default.createSymbolicLink(atPath: path, withDestinationPath: destinationPath)
            } catch {
                throw Fault(error)
            }
        }

        @discardableResult
        static func createFile(_ path: Swift.String, contents: [Swift.UInt8]?) -> Swift.Bool {
            do {
                try Data(contents ?? []).write(to: URL(fileURLWithPath: path))
                return true
            } catch {
                return false
            }
        }

        static func readBytes(_ path: Swift.String) throws(Fault) -> [Swift.UInt8] {
            do {
                return [Swift.UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
            } catch {
                throw Fault(error)
            }
        }

        static func readBytesIfPresent(_ path: Swift.String) -> [Swift.UInt8]? {
            FileManager.default.contents(atPath: path).map { [Swift.UInt8]($0) }
        }

        static func readStrictUTF8(_ path: Swift.String) throws(Fault) -> Swift.String {
            do {
                return try Swift.String(contentsOfFile: path, encoding: .utf8)
            } catch {
                throw Fault(error)
            }
        }

        static func write(_ text: Swift.String, toFile path: Swift.String) throws(Fault) {
            do {
                try text.write(toFile: path, atomically: false, encoding: .utf8)
            } catch {
                throw Fault(error)
            }
        }

        static func fileNumber(_ path: Swift.String) throws(Fault) -> Swift.Int? {
            do {
                return try FileManager.default.attributesOfItem(atPath: path)[.systemFileNumber] as? Swift.Int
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

        static func setPermissions(_ path: Swift.String, posix: Swift.Int) throws(Fault) {
            do {
                try FileManager.default.setAttributes([.posixPermissions: posix], ofItemAtPath: path)
            } catch {
                throw Fault(error)
            }
        }

        static func earliestRange(
            of literal: Swift.String,
            in text: Swift.String
        ) -> Swift.Range<Swift.String.Index>? {
            text.range(of: literal)
        }

        static func replacingAll(
            _ target: Swift.String,
            with replacement: Swift.String,
            in text: Swift.String
        ) -> Swift.String {
            text.replacingOccurrences(of: target, with: replacement)
        }

        static func components(of text: Swift.String, separatedBy separator: Swift.String) -> [Swift.String] {
            text.components(separatedBy: separator)
        }

        static var fileWriteUnknown: any Swift.Error { CocoaError(.fileWriteUnknown) }

        static var fileNoSuchFile: any Swift.Error { CocoaError(.fileNoSuchFile) }

        static func createSymbolicLink(_ path: Swift.String, toURLOf destination: Swift.String) throws(Fault) {
            do {
                try FileManager.default.createSymbolicLink(
                    at: URL(fileURLWithPath: path),
                    withDestinationURL: URL(fileURLWithPath: destination)
                )
            } catch {
                throw Fault(error)
            }
        }

        static func write(_ text: Swift.String, toURLPath path: Swift.String) throws(Fault) {
            do {
                try text.write(to: URL(fileURLWithPath: path), atomically: false, encoding: .utf8)
            } catch {
                throw Fault(error)
            }
        }

        static func gitRequiringSuccess(_ arguments: [Swift.String], in directory: Swift.String) throws(Fault) {
            try gitRequiringSuccess(
                arguments,
                currentDirectory: URL(fileURLWithPath: directory, isDirectory: true)
            )
        }

        static func gitRequiringSuccess(_ arguments: [Swift.String], inTemporary name: Swift.String) throws(Fault) {
            try gitRequiringSuccess(
                arguments,
                currentDirectory: FileManager.default.temporaryDirectory.appending(path: name)
            )
        }

        static func gitRequiringSuccess(
            _ arguments: [Swift.String],
            inTemporary name: Swift.String,
            child: Swift.String
        ) throws(Fault) {
            try gitRequiringSuccess(
                arguments,
                currentDirectory: FileManager.default.temporaryDirectory
                    .appending(path: name)
                    .appending(path: child)
            )
        }

        struct Failure: Swift.Error, Swift.CustomStringConvertible {
            let arguments: [Swift.String]
            let directory: Swift.String
            let status: Swift.Int32
            let output: Swift.String

            var description: Swift.String {
                "git \(arguments.joined(separator: " ")) in \(directory) exited \(status): \(output)"
            }
        }

        static func gitRequiringSuccess(
            _ arguments: [Swift.String],
            currentDirectory: URL
        ) throws(Fault) {
            do {
                let process = Foundation.Process()
                let output = Pipe()
                process.executableURL = URL(fileURLWithPath: Git.Client.installed)
                process.arguments = arguments
                process.currentDirectoryURL = currentDirectory
                process.standardOutput = output
                process.standardError = output
                try process.run()
                let diagnostics = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                guard process.terminationStatus == 0 else {
                    throw Failure(
                        arguments: arguments,
                        directory: currentDirectory.path,
                        status: process.terminationStatus,
                        output: Swift.String(decoding: diagnostics, as: Swift.UTF8.self)
                    )
                }
            } catch {
                throw Fault(error)
            }
        }

        static func readStrictUTF8URL(_ path: Swift.String) throws(Fault) -> Swift.String {
            do {
                return try Swift.String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
            } catch {
                throw Fault(error)
            }
        }

        static func posixPermissions(_ path: Swift.String) throws(Fault) -> Swift.Int? {
            do {
                return try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Swift.Int
            } catch {
                throw Fault(error)
            }
        }

        static func isSymbolicLink(_ path: Swift.String) throws(Fault) -> Swift.Bool {
            do {
                return try FileManager.default.attributesOfItem(atPath: path)[.type] as? FileAttributeType
                    == .typeSymbolicLink
            } catch {
                throw Fault(error)
            }
        }

        static func directoryPath(_ path: Swift.String) -> Swift.String {
            URL(fileURLWithPath: path, isDirectory: true).path
        }
    }
#endif
