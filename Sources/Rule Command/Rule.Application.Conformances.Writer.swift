#if Command
    import File_System
    import Rule
    import Rule_Conformance

    extension Rule.Application.Conformances {
        static func written(
            _ changes: [Rule::Rule.Conformance.Change],
            root: Swift.String,
            files: [File.Path]
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Conformance.Change: Swift.String] {
            var originals: [File.Path: Swift.String] = [:]
            for file in files {
                originals[file] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(root)/\(file)"))
            }
            let writer = Writer(root: root, originals: originals)
            if let failure = try await writer.proof([]) {
                try await writer.apply([])
                let why = "the package does not pass before the change: \(failure)"
                return .init(uniqueKeysWithValues: changes.map { ($0, why) })
            }
            let settled = try await Rule::Rule.Conformance.Change.settled(changes) { tried async throws(Rule::Rule.Error) in
                try await writer.proof(tried)
            }
            try await writer.apply(settled.kept)
            return settled.refused
        }
    }

    extension Rule.Application.Conformances {
        struct Writer {
            let root: Swift.String
            let originals: [File.Path: Swift.String]
        }
    }

    extension Rule.Application.Conformances.Writer {
        func apply(_ changes: [Rule::Rule.Conformance.Change]) async throws(Rule::Rule.Error) {
            for (file, original) in originals {
                let text = Rule::Rule.Conformance.Change.text(original, file: file, applying: changes)
                try Rule.Application.Rename.write(text, to: Rule.Application.Compose.path("\(root)/\(file)"))
            }
        }

        func proof(_ changes: [Rule::Rule.Conformance.Change]) async throws(Rule::Rule.Error) -> Swift.String? {
            try await apply(changes)
            let test = try await Rule.Application.Sweep.Lint.run(["swift", "test", "--package-path", root, "--enable-all-traits"])
            if test.code == 0 { return nil }
            let output = test.out + "\n" + test.err
            if output.contains("no tests found") {
                let build = try await Rule.Application.Sweep.Lint.run(["swift", "build", "--package-path", root, "--enable-all-traits"])
                return build.code == 0 ? nil : "it does not build: " + Rule.Application.Conformances.tail(build.err + build.out)
            }
            let errors = Rule::Rule.Conformance.Diagnostic.all(in: output).filter(\.error)
            if let error = errors.first { return "it does not build: \(error.file):\(error.line): \(error.message)" }
            return "its tests do not pass: " + Rule.Application.Conformances.tail(output)
        }
    }
#endif
