#if Command
    internal import JSON
    import Rule

    extension Rule.Source.Application {
        static func rules(in output: Swift.String, prefix: Swift.String) -> [Swift.String: [Swift.String]] {
            let document: JSON
            do throws(JSON.Error) { document = try JSON.parse(output) } catch { return [:] }
            var found: [Swift.String: Swift.Set<Swift.String>] = [:]
            for record in document.array ?? [] {
                guard let object = record.dictionary, let ruleJSON = object["rule_id"], let fileJSON = object["file"]
                else { continue }
                let token: Swift.String
                let file: Swift.String
                do throws(JSON.Error) {
                    token = try Swift.String(json: ruleJSON)
                    file = try Swift.String(json: fileJSON)
                } catch {
                    continue
                }
                guard file.hasPrefix(prefix) else { continue }
                found[Swift.String(file.dropFirst(prefix.count)), default: []].insert(token)
            }
            return found.mapValues { $0.sorted() }
        }

        static func superfluousDisables(
            in output: Swift.String,
            prefix: Swift.String
        ) -> [Swift.String: [(line: Swift.Int, rule: Swift.String)]] {
            let document: JSON
            do throws(JSON.Error) { document = try JSON.parse(output) } catch { return [:] }
            var found: [Swift.String: [(line: Swift.Int, rule: Swift.String)]] = [:]
            for record in document.array ?? [] {
                guard let object = record.dictionary,
                    let ruleJSON = object["rule_id"], let fileJSON = object["file"],
                    let lineJSON = object["line"], let reasonJSON = object["reason"]
                else { continue }
                let token: Swift.String
                let file: Swift.String
                let line: Swift.Int
                let reason: Swift.String
                do throws(JSON.Error) {
                    token = try Swift.String(json: ruleJSON)
                    file = try Swift.String(json: fileJSON)
                    line = try Swift.Int(json: lineJSON)
                    reason = try Swift.String(json: reasonJSON)
                } catch {
                    continue
                }
                guard token == "superfluous_disable_command", file.hasPrefix(prefix) else { continue }
                let quoted = reason.split(separator: "'", omittingEmptySubsequences: false)
                guard quoted.count >= 3, !quoted[1].isEmpty else { continue }
                found[Swift.String(file.dropFirst(prefix.count)), default: []].append((line, Swift.String(quoted[1])))
            }
            return found
        }

        static func withoutSuperfluousDisables(
            _ text: Swift.String,
            _ disables: [(line: Swift.Int, rule: Swift.String)]
        ) -> Swift.String {
            var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
            var removed: Swift.Set<Swift.Int> = []
            for disable in disables {
                let index = disable.line - 1
                guard lines.indices.contains(index), !removed.contains(index),
                    let edit = Self.directive(lines[index], without: disable.rule, command: "swiftlint:disable")
                else { continue }
                switch edit {
                case .kept(let line):
                    lines[index] = line

                case .gone(let line, let region):
                    if let line {
                        lines[index] = line
                    } else {
                        removed.insert(index)
                        var next = index + 1
                        while lines.indices.contains(next),
                            lines[next].trimmingPrefix(while: \.isWhitespace).hasPrefix("// REASON:")
                        {
                            removed.insert(next)
                            next += 1
                        }
                    }
                    guard region else { continue }
                    enabling: for later in lines.indices where later > index && !removed.contains(later) {
                        guard let enable = Self.directive(lines[later], without: disable.rule, command: "swiftlint:enable")
                        else { continue }
                        switch enable {
                        case .kept(let line): lines[later] = line

                        case .gone(let line, _):
                            if let line { lines[later] = line } else { removed.insert(later) }
                        }
                        break enabling
                    }
                }
            }
            return lines.enumerated().filter { !removed.contains($0.offset) }.map(\.element).joined(separator: "\n")
        }

        private enum Directive {
            case kept(Swift.String)
            case gone(Swift.String?, region: Swift.Bool)
        }

        private static func directive(_ line: Swift.String, without rule: Swift.String, command: Swift.String) -> Directive? {
            guard let comment = line.firstRange(of: "//"), let start = line[comment.upperBound...].firstRange(of: command)
            else { return nil }
            let rest = line[start.upperBound...]
            let modifier = rest.prefix { !$0.isWhitespace }
            guard modifier.isEmpty || [":next", ":this", ":previous"].contains(modifier) else { return nil }
            let rules = rest.dropFirst(modifier.count).split(whereSeparator: \.isWhitespace).map(Swift.String.init)
            guard rules.contains(rule) else { return nil }
            let others = rules.filter { $0 != rule }
            if !others.isEmpty {
                return .kept(Swift.String(line[..<start.upperBound]) + modifier + " " + others.joined(separator: " "))
            }
            let before = line[..<comment.lowerBound]
            let region = modifier.isEmpty
            if before.allSatisfy(\.isWhitespace) { return .gone(nil, region: region) }
            return .gone(Swift.String(before.reversed().drop(while: \.isWhitespace).reversed()), region: region)
        }
    }
#endif
