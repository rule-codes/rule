#if Command && os(macOS)
    import File_System
    import Process
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Compose.testing Tests` {
        @Test(.timeLimit(.minutes(5)))
        func `a test that needs a newer macOS than its package states compiles in the composition, as SwiftPM compiles it`() async throws {
            let root = "/tmp/rule-compose-testing-\(Swift.UInt64.random(in: .min ... .max))"
            defer {
                do { try File.System.Delete.delete(at: File.Path("\(root)"), contents: .deleted) } catch {}
            }
            let checkout = "\(root)/lens"
            for folder in ["Sources/Lens", "Tests/Lens Tests"] {
                try File.Directory(File.Path("\(checkout)/\(folder)")).create.recursive()
            }
            try File(File.Path("\(checkout)/Package.swift")).write.atomic(
                """
                // swift-tools-version: 6.0
                import PackageDescription

                let package = Package(
                    name: "lens",
                    platforms: [.macOS(.v12)],
                    targets: [.target(name: "Lens"), .testTarget(name: "Lens Tests", dependencies: ["Lens"])]
                )
                """
            )
            try File(File.Path("\(checkout)/Sources/Lens/Lens.swift")).write.atomic("public let lens = 1\n")
            try File(File.Path("\(checkout)/Tests/Lens Tests/LensTests.swift")).write.atomic(
                "import Testing\n\n@Test func waits() { let limit: Duration = .seconds(1); #expect(limit > .zero) }\n"
            )
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(File.Path("\(checkout)")))
            let testing = try #require(try await Rule.Application.Compose.testing())
            let composition = try Rule::Rule.Composition([member], testing: testing)
            let composed = File.Directory(File.Path("\(root)/composed"))
            try composition.write(into: composed)
            let compose = Rule.Application.Compose(repositories: [checkout], into: "\(composed.path)")
            let manifest = try File.Path("\(composed.path)/packages/lens/Package.swift")
            let written = try Rule::Rule.Composition.text(at: manifest)
            let flag = written.split(whereSeparator: \.isNewline).first { $0.contains("\"-target\"") }.map(Swift.String.init) ?? "none"
            let variants = [
                ("as composed", written),
                ("unconditional", written.replacingOccurrences(of: ", .when(platforms: [.macOS])))", with: "))")),
                (
                    "frontend",
                    written.replacingOccurrences(
                        of: flag,
                        with: "settings.append(.unsafeFlags([\"-Xfrontend\", \"-disable-availability-checking\"]))"
                    )
                ),
            ]
            var found: [Swift.String] = []
            for (label, text) in variants {
                try File(manifest).write.atomic(text)
                let build = try await compose.swift(["build", "--build-tests"], in: composed, log: "\(root)/build.log")
                let lines = build.text.split(whereSeparator: \.isNewline).filter { $0.contains("error:") }.prefix(1)
                found.append("\(label): \(build.status) \(lines.joined().prefix(350))")
            }
            #expect(Swift.Bool(false), "\(found.joined(separator: "\n"))")
        }
    }
#endif
