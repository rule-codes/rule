#if Command
    import Lint
    import Lint_Place

    extension Lint.Framework {

        package enum API {}
    }

    extension Lint.Framework.API {

        package static let owners: [Swift::String: Swift::String] = [
            "FileManager": " Foundation Integration",
            "NSFileCoordinator": " Foundation Integration",
            "NSFileVersion": " Foundation Integration",
            "NSMetadataQuery": " Foundation Integration",
            "startAccessingSecurityScopedResource": " Foundation Integration",
            "stopAccessingSecurityScopedResource": " Foundation Integration",
            "bookmarkData": " Foundation Integration",
            "resolvingBookmarkData": " Foundation Integration",
            "startDownloadingUbiquitousItem": " Foundation Integration",
            "contentsOf": " Foundation Integration",
            "thermalState": " Darwin",
            "isLowPowerModeEnabled": " Darwin",
            "beginActivity": " Darwin",
            "PDFDocument": " PDFKit",
            "PDFPage": " PDFKit",
            "JSONSerialization": "",
            "Process()": "",
            "Pipe": "",
            "executableURL": "",
            "terminationHandler": "",
            "waitUntilExit": "",
            "readDataToEndOfFile": "",
        ]

        package static let replacements: [Swift::String: Swift::String] = [
            "JSONSerialization": "swift-json",
            "Process()": "swift-process, inside Thread.Pool.shared.run",
            "Pipe": "swift-process, inside Thread.Pool.shared.run",
            "executableURL": "swift-process, inside Thread.Pool.shared.run",
            "terminationHandler": "swift-process, inside Thread.Pool.shared.run",
            "waitUntilExit": "swift-process, inside Thread.Pool.shared.run",
            "readDataToEndOfFile": "swift-process, inside Thread.Pool.shared.run",
        ]

        package static func owns(_ target: Swift::String?, _ name: Swift::String) -> Swift::Bool {
            guard let suffix = owners[name], !suffix.isEmpty, let target else { return false }
            return target.count > suffix.count && target.hasSuffix(suffix)
        }
    }
#endif
