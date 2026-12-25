#if Command
    package import Git
    internal import JSON
    package import Rule
    package import Rule_Composition
    package import Sweep

    extension Rule.Sweep {
        package enum Reports {}
    }

    extension Rule.Sweep.Reports {
        package static func interface(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, status: Swift.Int, error: Swift.String) -> Sweep::Sweep.Check {
            let said = last(error)
            guard status == 0 else {
                let why = said.isEmpty ? "census interface ended with \(status)" : said
                return line(name: name, owner: owner, sha: sha, state: .notrun, detail: why)
            }
            return line(name: name, owner: owner, sha: sha, state: .green, detail: said.isEmpty ? "the interface is read" : said)
        }

        package static func readme(
            rule: Swift.String,
            repository: Rule.Repository.Slug,
            interface: Swift.String?,
            checking: Swift.Bool = true
        ) -> [Swift.String] {
            [rule, "codes", "readme", "--repository", repository.description] + (checking ? ["--check", "--json"] : []) + (interface.map { ["--interface", $0] } ?? [])
        }

        package static func writes(_ readme: Sweep::Sweep.Readme, output: Swift.String) -> Swift.Bool {
            guard readme.check.state == .red, let checked = Rule.Sweep.Checks.objects(output).last else { return false }
            return (Swift.Int(checked["README-HANDWRITTEN"]) ?? 0) == 0
        }

        package static func readme(_ readme: Sweep::Sweep.Readme, read interface: Sweep::Sweep.State) -> Sweep::Sweep.Readme {
            guard readme.check.state == .red, interface != .green else { return readme }
            var unread = readme
            unread.check.state = .notrun
            unread.check.detail = Rule.Sweep.Checks.unread
            unread.findings = nil
            return unread
        }

        package static func readme(_ readme: Sweep::Sweep.Readme, after outcome: Rule.Sweep.Harness.Push.Outcome) -> Sweep::Sweep.Readme {
            var after = readme
            let told: Swift.String
            switch outcome {
            case .pushed(let commit):
                after.check.state = .notrun
                told = "the generator wrote the README again, as \(commit.description.prefix(9)); the next sweep judges it"

            case .moved(let reason):
                after.check.state = .notrun
                told = "the README of the new head is owed: \(reason)"

            case .refused(let reason):
                told = "\(readme.check.detail); the generated README was not taken: \(reason)"
            }
            after.check.detail = Swift.String(told.prefix(300))
            if after.check.state == .notrun { after.findings = nil }
            return after
        }

        package static func coverage(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, status: Swift.Int, output: Swift.String, error: Swift.String) -> Sweep::Sweep.Check {
            guard let (package, state) = package(in: output, status: status) else {
                return line(name: name, owner: owner, sha: sha, state: .notrun, detail: why(error, "rule codes coverage --json", status))
            }
            let functions = Swift.Int(package["functions"]) ?? 0
            let never = Swift.Int(package["never executed"]) ?? 0
            let lines = Swift.Int(package["lines"]) ?? 0
            let executed = Swift.Int(package["lines executed"]) ?? 0
            if state == .red, functions == 0, Swift.Bool(package["tests passed"]) == false {
                return line(name: name, owner: owner, sha: sha, state: .notrun, detail: Rule.Sweep.Reason(log: error).error ?? why(error, "rule codes coverage --json", status))
            }
            let detail =
                state == .empty
                ? "no public function"
                : "\(never) of \(functions) functions never ran; \(executed) of \(lines) lines ran"
            return line(name: name, owner: owner, sha: sha, state: state, detail: detail)
        }

        package static func conformances(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, status: Swift.Int, output: Swift.String, error: Swift.String) -> Sweep::Sweep.Check {
            guard let (package, state) = package(in: output, status: status) else {
                return line(name: name, owner: owner, sha: sha, state: .notrun, detail: why(error, "rule codes conformances --json", status))
            }
            let types = Swift.Int(package["types"]) ?? 0
            let missing = Swift.Int(package["possible and missing"]) ?? 0
            let redundant = Swift.Int(package["declared and inferred"]) ?? 0
            let unknown = Swift.Int(package["unknown"]) ?? 0
            let detail =
                state == .empty
                ? "no public value type"
                : "\(types) types: \(missing) possible and missing, \(redundant) declared and inferred, \(unknown) not asked"
            return line(name: name, owner: owner, sha: sha, state: state, detail: detail)
        }

        package static func laws(
            name: Swift.String,
            owner: Swift.String,
            sha: Git.Object.ID,
            status: Swift.Int,
            output: Swift.String,
            error: Swift.String,
            passed: Swift.Bool = true
        ) -> Sweep::Sweep.Check {
            guard let (package, state) = package(in: output, status: status) else {
                return line(name: name, owner: owner, sha: sha, state: .notrun, detail: why(error, "rule codes laws --json", status))
            }
            let never = Swift.Int(package["never executed"]) ?? 0
            guard passed || never == 0 else {
                return line(name: name, owner: owner, sha: sha, state: .notrun, detail: "the tests failed, so which laws they run is not known")
            }
            guard state != .empty else {
                return line(name: name, owner: owner, sha: sha, state: state, detail: "no public protocol that others can conform to")
            }
            let lawless = Swift.Int(package["without laws"]) ?? 0
            let counts =
                "\(lawless) of \(Swift.Int(package["protocols"]) ?? 0) protocols have no law function; \(never) of \(Swift.Int(package["laws"]) ?? 0) law functions never ran"
            let found = findings(in: output)
            var detail = counts
            for (index, finding) in found.enumerated() {
                guard detail.count + finding.count <= 950 else {
                    detail += "; and \(found.count - index) more"
                    break
                }
                detail += (index == 0 ? ": " : ", ") + finding
            }
            return line(name: name, owner: owner, sha: sha, state: state, detail: detail, limit: 1000)
        }

        static func findings(in output: Swift.String) -> [Swift.String] {
            output.split(separator: "\n").compactMap { text in
                guard text.contains("\"without laws\"") || text.contains("\"never executed\"") else { return nil }
                let parsed: JSON
                do { parsed = try JSON.parse(Swift.String(text)) } catch { return nil }
                let subject = Swift.String(parsed["protocol"])
                let named = subject.isEmpty ? Swift.String(parsed["law"]) : subject
                guard !named.isEmpty else { return nil }
                return "\(named) (\(Swift.String(parsed["file"])))"
            }
        }

        package static func passed(_ output: Swift.String, status: Swift.Int) -> Swift.Bool {
            package(in: output, status: status).map { Swift.Bool($0.0["tests passed"]) != false } ?? false
        }

        package static func tested(_ names: [Swift.String], in nodes: [Rule.Composition.Plan.Node]) -> Swift.Set<Swift.String> {
            var dependencies: [Swift.String: [Swift.String]] = [:]
            for node in nodes { dependencies[node.name] = node.dependencies }
            var tested: Swift.Set<Swift.String> = []
            var next = names
            while let name = next.popLast() {
                guard tested.insert(name).inserted else { continue }
                next += dependencies[name] ?? []
            }
            return tested
        }

        package static func notrun(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, detail: Swift.String) -> Sweep::Sweep.Check {
            line(name: name, owner: owner, sha: sha, state: .notrun, detail: detail)
        }

        static func package(in output: Swift.String, status: Swift.Int) -> (JSON, Sweep::Sweep.State)? {
            guard status <= 1 else { return nil }
            for text in output.split(separator: "\n").reversed() where text.hasPrefix("{") {
                let parsed: JSON
                do { parsed = try JSON.parse(Swift.String(text)) } catch { continue }
                guard !Swift.String(parsed["package"]).isEmpty else { continue }
                guard let state = Sweep::Sweep.State(rawValue: Swift.String(parsed["state"])), [.green, .red, .excepted, .empty].contains(state) else { return nil }
                return (parsed, state)
            }
            return nil
        }

        static func why(_ error: Swift.String, _ command: Swift.String, _ status: Swift.Int) -> Swift.String {
            let said = Rule.Sweep.Checks.first(error)
            return said.isEmpty ? "\(command) ended with \(status)" : said
        }

        static func line(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, state: Sweep::Sweep.State, detail: Swift.String, limit: Swift.Int = 300) -> Sweep::Sweep.Check {
            .init(name: name, owner: owner, sha: sha, state: state, detail: Swift.String(detail.prefix(limit)))
        }

        static func last(_ text: Swift.String) -> Swift.String {
            let line = text.split(separator: "\n").last { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
            return Swift.String(line.prefix(300))
        }
    }
#endif
