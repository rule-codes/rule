#if Command
    internal import Cardinal
    package import Git
    internal import JSON
    internal import Rule
    internal import Rule_Counted
    package import Sweep

    extension Rule.Sweep {
        package enum Checks {}
    }

    extension Rule.Sweep.Checks {
        package static func allocations(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, status: Swift.Int, output: Swift.String, error: Swift.String) -> Sweep::Sweep.Allocations {
            var lines: [Sweep::Sweep.Allocations.Line] = []
            var package: JSON = .null
            func line(_ state: Sweep::Sweep.State, _ detail: Swift.String, tally: (over: Cardinal, remaining: Cardinal, failed: Cardinal)? = nil) -> Sweep::Sweep.Allocations {
                .init(
                    name: name,
                    owner: owner,
                    sha: sha,
                    state: state,
                    detail: Swift.String(detail.prefix(300)),
                    over: tally?.over,
                    remaining: tally?.remaining,
                    failed: tally?.failed,
                    lines: lines
                )
            }
            for text in output.split(separator: "\n") where text.hasPrefix("{") {
                let said: JSON
                do { said = try JSON.parse(Swift.String(text)) } catch { continue }
                guard Swift.String(said["package"]).isEmpty else {
                    package = said
                    continue
                }
                do throws(JSON.Error) {
                    lines.append(try .init(json: said))
                } catch {
                    return line(.notrun, "a line of rule codes allocations --count is not one of its kinds: \(error)")
                }
            }
            guard let said = Sweep::Sweep.State(rawValue: Swift.String(package["state"])), said != .offplatform, status <= 1 || (status == 2 && said == .notrun) else {
                return line(.notrun, first(error).isEmpty ? "rule codes allocations --count ended with \(status)" : first(error))
            }
            let causes = Causes(lines)
            let counted = Swift.Int(package["counted"]) ?? 0
            let over = Swift.Int(package["over"]) ?? 0
            let absent = Swift.Int(package["absent"]) ?? 0
            let summary =
                "\(counted) calls counted, \(over) over, \(causes.hand.count) to count by hand, \(causes.failed) the tool failed on"
                + (causes.written > 0 ? ", \(causes.written) with a hand-written call and no count" : "")
                + (absent > 0 ? ", \(absent) not on the platform of the count" : "")
                + (Swift.String(package["compared"]).isEmpty ? "" : "; \(Swift.String(package["compared"]))")
            var detail: Swift.String
            switch (said, absent) {
            case (.empty, _) where !causes.hand.isEmpty: detail = "no public call the tool can count; " + summary
            case (.empty, 0): detail = "no public call"
            case (.empty, _): detail = "no public call on the platform of the count, \(absent) on others"
            case (.notbuilt, _): detail = first(error)
            case (.notrun, _) where causes.failed > 0: detail = "the tool failed on \(causes.failed) declarations (\(causes.text)); " + summary
            case (.notrun, _): detail = first(error).isEmpty ? summary : first(error)
            default: detail = summary
            }
            if said == .red || (said == .notrun && causes.failed > 0), !first(error).isEmpty { detail += "; \(first(error))" }
            return line(said, detail, tally: (over: Cardinal(UInt(clamping: over)), remaining: Cardinal(UInt(clamping: causes.hand.count)), failed: Cardinal(UInt(clamping: causes.failed))))
        }

        package static func offplatform(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, platforms: [Swift.String], os: Swift.String) -> Sweep::Sweep.Allocations? {
            let platform = os == "linux" ? "linux" : "apple"
            guard !platforms.isEmpty, !platforms.contains(platform) else { return nil }
            let detail = "its inventory row names platforms \(platforms.joined(separator: ",")), not \(platform)"
            return .init(name: name, owner: owner, sha: sha, state: .offplatform, detail: Swift.String(detail.prefix(300)), lines: [])
        }

        package static func validate(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, status: Swift.Int, output: Swift.String) -> Sweep::Sweep.Check {
            let state: Sweep::Sweep.State =
                switch status {
                case 0: .green
                case 1: .red
                default: .notrun
                }
            let detail = first(output).isEmpty && state == .notrun ? "rule codes ci -- package validate ended with \(status)" : first(output)
            return .init(name: name, owner: owner, sha: sha, state: state, detail: detail)
        }

        package static func hops(
            name: Swift.String,
            owner: Swift.String,
            sha: Git.Object.ID,
            key: Swift.String = "",
            status: Swift.Int,
            output: Swift.String,
            error: Swift.String
        ) -> Sweep::Sweep.Hops {
            guard let counts = counts(Sweep::Sweep.Hops.Counts.self, in: objects(output), of: name, status: status) else {
                let why = first(error).isEmpty ? "rule codes hops --json ended with \(status)" : first(error)
                return .init(check: .init(name: name, owner: owner, sha: sha, state: .notrun, detail: why), key: key)
            }
            let detail = "\(counts.switches) of \(counts.functions) functions can change executor"
            return .init(check: .init(name: name, owner: owner, sha: sha, state: .green, detail: detail), key: key, counts: counts)
        }

        package static func hidden(
            name: Swift.String,
            owner: Swift.String,
            sha: Git.Object.ID,
            key: Swift.String = "",
            status: Swift.Int,
            output: Swift.String,
            error: Swift.String
        ) -> Sweep::Sweep.Hidden {
            let objects = objects(output)
            guard let counts = counts(Sweep::Sweep.Hidden.Counts.self, in: objects, of: name, status: status) else {
                let why = first(error).isEmpty ? "rule codes hidden --json ended with \(status)" : first(error)
                return .init(check: .init(name: name, owner: owner, sha: sha, state: .notrun, detail: why), key: key)
            }
            var entries: [Sweep::Sweep.Hidden.Entry] = []
            for object in objects where !Swift.String(object["function"]).isEmpty {
                do throws(JSON.Error) { entries.append(try .init(json: object)) } catch {
                    return .init(check: .init(name: name, owner: owner, sha: sha, state: .notrun, detail: "a function of rule codes hidden --json is not read: \(error)"), key: key)
                }
            }
            let detail = "\(counts.hidden) of \(counts.functions) functions read state they are not given, \(counts.unknown) could not be followed"
            return .init(check: .init(name: name, owner: owner, sha: sha, state: .green, detail: detail), key: key, counts: counts, entries: entries)
        }

        package static func secrets(
            _ hidden: Sweep::Sweep.Hidden,
            name: Swift.String,
            status: Swift.Int,
            output: Swift.String,
            error: Swift.String
        ) -> Sweep::Sweep.Hidden {
            var joined = hidden
            let counts = objects(output).first { Swift.String($0["package"]) == name }
            guard status <= 1, let counts, let marked = Swift.Int(counts["marked"]) else {
                let why = first(error).isEmpty ? "rule codes secrets --json ended with \(status)" : first(error)
                joined.check.state = .notrun
                joined.check.detail += "; secrets: \(why)"
                return joined
            }
            guard marked > 0 else { return hidden }
            let leaks = Swift.Int(counts["leaks"]) ?? 0
            let unknown = Swift.Int(counts["unknown"]) ?? 0
            if status == 1 { joined.check.state = .red }
            joined.check.detail += "; \(marked) functions take a secret: \(leaks) steps depend on it, \(unknown) unknown (rule codes secrets)"
            return joined
        }

        package static func readme(name: Swift.String, owner: Swift.String, sha: Git.Object.ID, status: Swift.Int, output: Swift.String, error: Swift.String) -> Sweep::Sweep.Readme {
            let text = output.split(separator: "\n").last { $0.hasPrefix("{") }.map(Swift.String.init) ?? ""
            let checked: JSON
            do { checked = try JSON.parse(text) } catch { checked = .null }
            let found: Sweep::Sweep.Readme.Findings?
            do { found = try .init(json: checked) } catch { found = nil }
            guard status <= 1, let findings = found, let said = Sweep::Sweep.State(rawValue: Swift.String(checked["state"])), [.green, .red, .empty].contains(said) else {
                let why = first(error).isEmpty ? "rule codes readme --check ended with \(status)" : first(error)
                return .init(check: .init(name: name, owner: owner, sha: sha, state: .notrun, detail: why))
            }
            guard findings.stale == 0 else {
                return .init(check: .init(name: name, owner: owner, sha: sha, state: .notrun, detail: unread))
            }
            guard said != .empty else {
                return .init(check: .init(name: name, owner: owner, sha: sha, state: .empty, detail: Swift.String(checked["ground"])), findings: findings)
            }
            let parts = (findings.json.object ?? []).compactMap { code, count in Swift.Int(count).flatMap { $0 > 0 ? "\(code) \($0)" : nil } }
            let handwritten = Swift.String(checked["handwritten"] as JSON?).map { "; the generator does not write \($0)" } ?? ""
            let detail = parts.isEmpty ? "the README is the generated one" : parts.joined(separator: ", ") + handwritten
            return .init(check: .init(name: name, owner: owner, sha: sha, state: said, detail: Swift.String(detail.prefix(300))), findings: findings)
        }

        static let unread = "no interface of this head was read, so its README is not judged"

        package static func notrun(
            name: Swift.String,
            owner: Swift.String,
            sha: Git.Object.ID,
            detail: Swift.String
        ) -> (allocations: Sweep::Sweep.Allocations, validate: Sweep::Sweep.Check, readme: Sweep::Sweep.Readme) {
            let check = Sweep::Sweep.Check(name: name, owner: owner, sha: sha, state: .notrun, detail: detail)
            return (.init(name: name, owner: owner, sha: sha, state: .notrun, detail: detail, lines: []), check, .init(check: check))
        }

        static func objects(_ output: Swift.String) -> [JSON] {
            output.split(separator: "\n").filter { $0.hasPrefix("{") }.compactMap { text in
                do { return try JSON.parse(Swift.String(text)) } catch { return nil }
            }
        }

        static func counts<Counts: JSON.Coded>(_: Counts.Type, in objects: [JSON], of name: Swift.String, status: Swift.Int) -> Counts? {
            guard status == 0, let said = objects.first(where: { Swift.String($0["package"]) == name }) else { return nil }
            do { return try Counts(json: said) } catch { return nil }
        }

        static func first(_ text: Swift.String) -> Swift.String {
            let line = text.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
            return Swift.String(line.prefix(300))
        }
    }
#endif
