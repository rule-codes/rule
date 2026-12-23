#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `owned api`: Self {
            Self(
                "owned api",
                statement: "an owned API is reached only in its owner.",
                reason: nil,
                basis: .judgement(nil),
                fix: "call the owner's API (swift-file-system, the core's interfaces) instead. Uses through a typealias are not "
                    + "tracked.",
                cases: [
                    .init(
                        "no owner",
                        "`‹name›` is reached outside its owner. No target may use it; use ‹replacement›. Fix: call the owner's API "
                            + "(swift-file-system, the core's interfaces) instead. Uses through a typealias are not tracked."
                    ),
                    .init(
                        "outside its owner",
                        "`‹name›` is reached outside its owner. Only a target named '…‹owner›' may. Fix: call the owner's API "
                            + "(swift-file-system, the core's interfaces) instead. Uses through a typealias are not tracked."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "references, type names and calls that name an owned API outside its owner; tests, comments, strings "
                        + "and uses through a typealias are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "file manager",
                        at: "Sources/Almanac SQLite/Originals.swift",
                        "let files = FileManager.default"
                    ),
                    .breach(
                        "qualified",
                        at: "Sources/Almanac SQLite/Originals.swift",
                        "try Foundation.FileManager.default.removeItem(at: url)"
                    ),
                    .breach(
                        "security scope",
                        at: "Sources/Almanac SQLite/Originals.swift",
                        "let scoped = url.startAccessingSecurityScopedResource()"
                    ),
                    .breach(
                        "power",
                        at: "Sources/Almanac Reading/Processing.swift",
                        "let hot = ProcessInfo.processInfo.thermalState == .serious"
                    ),
                    .breach(
                        "reading a file",
                        at: "Sources/Dossier Reading/Reading.swift",
                        "let bytes = try Data(contentsOf: url)"
                    ),
                    .breach(
                        "pdf document",
                        at: "Sources/Dossier Shelf/Placement.swift",
                        "let document = PDFDocument(url: url)"
                    ),
                    .breach(
                        "type alias",
                        at: "Sources/Almanac/Files.swift",
                        "typealias Files = FileManager"
                    ),
                    .passes(
                        "in its owner",
                        at: "Sources/File System Foundation Integration/File.Bookmark.swift",
                        "let files = FileManager.default\nlet scoped = url.startAccessingSecurityScopedResource()"
                    ),
                    .passes(
                        "power in its owner",
                        at: "Sources/Lector Darwin/Lector.Queue.Power+Darwin.swift",
                        "let hot = ProcessInfo.processInfo.thermalState == .serious"
                    ),
                    .passes(
                        "pdf document in its owner",
                        at: "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift",
                        "let document = PDFDocument(data: data)"
                    ),
                    .passes(
                        "in a comment or string",
                        at: "Sources/Almanac/Notes.swift",
                        "// FileManager is not used here\nlet name = \"FileManager\""
                    ),
                    .passes(
                        "near miss",
                        at: "Sources/Almanac/Files.swift",
                        "let manager = File.Manager()\nlet bytes = try Data(count: 4)"
                    ),
                    .breach(
                        "foundation process",
                        at: "Sources/Orchard Stats/Stats.swift",
                        count: 4,
                        "let process = Process()\nprocess.executableURL = url\nprocess.standardOutput = Pipe()\nprocess.waitUntilExit()"
                    ),
                    .passes(
                        "swift process",
                        at: "Sources/Orchard Stats/Stats.swift",
                        "let output = try Process.Spawn.run(Process.Spawn.Configuration(executable: path))"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Almanac Tests/Originals Tests.swift",
                        "let files = FileManager.default"
                    ),
                ]
            )
        }
    }
#endif
