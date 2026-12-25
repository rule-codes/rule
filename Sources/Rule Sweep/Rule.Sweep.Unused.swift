#if Command
    package import Git
    package import JSON
    package import Rule
    package import Rule_Composition

    extension Rule.Sweep {
        package enum Unused {}
    }

    extension Rule.Sweep.Unused {
        package static func dependents(of name: Swift.String, in graph: [Rule.Composition.Plan.Node]) -> [Swift.String] {
            graph.filter { $0.name != name && $0.dependencies.contains(name) }.map(\.name).sorted()
        }

        package static func line(
            name: Swift.String,
            sha: Git.Object.ID?,
            status: Swift.Int,
            output: Swift.String,
            error: Swift.String,
            missing: Swift.Int = 0
        ) -> JSON {
            guard status == 0, let package = package(in: output) else {
                let said = Rule.Sweep.Checks.first(error)
                return notrun(name: name, sha: sha, detail: said.isEmpty ? "rule codes unused --json ended with \(status)" : said)
            }
            let names = Swift.Int(package["names"]) ?? 0
            let unused = Swift.Int(package["unused names"]) ?? 0
            let dependents = package["dependents"].array?.count ?? 0
            var detail = "\(unused) of \(names) public names used by none of \(dependents) dependents"
            if missing > 0 { detail += "; \(missing) dependents not fetched" }
            return .object([
                ("name", .string(name)), ("sha", .string(sha?.description ?? "")), ("state", .string("green")), ("detail", .string(detail)),
                ("names", .number(names)), ("unused names", .number(unused)), ("dependents", .number(dependents)),
            ])
        }

        package static func notrun(name: Swift.String, sha: Git.Object.ID?, detail: Swift.String) -> JSON {
            .object([("name", .string(name)), ("sha", .string(sha?.description ?? "")), ("state", .string("notrun")), ("detail", .string(Swift.String(detail.prefix(300))))])
        }

        static func package(in output: Swift.String) -> JSON? {
            for text in output.split(separator: "\n").reversed() where text.hasPrefix("{") {
                let parsed: JSON
                do { parsed = try JSON.parse(Swift.String(text)) } catch { continue }
                guard !Swift.String(parsed["package"]).isEmpty, Swift.Int(parsed["names"]) != nil else { continue }
                return parsed
            }
            return nil
        }
    }
#endif
