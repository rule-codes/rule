#if Command
    import File_System
    internal import Package_Manager
    internal import Path
    package import Package_Manager_Model
    internal import Product_Macro
    package import Rule

    extension Rule.Composition {
        @Memberwise
        package struct Failure: Swift.Sendable, Swift.Equatable {
            package var member: Package.Name
            package var inTests: Swift.Bool
            package var message: Swift.String
        }
    }

    extension Rule.Composition.Failure {
        package static let crash = "the compiler crashed on "

        package var isCrash: Swift.Bool { message.hasPrefix(Self.crash) }
    }

    extension Rule.Composition {
        package func failures(in output: Swift.String, root: Swift.String) -> [Failure] {
            var found: [Package.Name: Failure] = [:]
            let lines = Log.plain(output).split(separator: "\n").map(Self.located)
            for (index, line) in lines.enumerated() {
                if let path = Self.path(inError: line) {
                    guard let file = File.Path(checking: path), let (member, inside) = self.member(of: file, root: root), found[member.name] == nil else {
                        continue
                    }
                    let message = "\(member.name)/\(inside)" + line.dropFirst(path.count)
                    found[member.name] = .init(member: member.name, inTests: member.isTest(inside), message: message)
                } else if let path = Self.path(inCrash: line) {
                    guard let file = File.Path(checking: path), let (member, inside) = self.member(of: file, root: root), found[member.name] == nil else {
                        continue
                    }
                    let reason = Self.reason(ofCrashAt: index, in: lines)
                    let message = "\(Failure.crash)\(member.name)/\(inside): \(reason)"
                    found[member.name] = .init(member: member.name, inTests: member.isTest(inside), message: message)
                }
            }
            return found.values.sorted { "\($0.member)" < "\($1.member)" }
        }

        func member(of path: File.Path, root: Swift.String) -> (Member, Swift.String)? {
            for member in members {
                let prefixes = ["\(root)/\(Self.packages)/\(member.name)/", "\(member.checkout.path)/"]
                guard let prefix = prefixes.first(where: path.string.hasPrefix) else { continue }
                return (member, Swift.String(path.string.dropFirst(prefix.count)))
            }
            return nil
        }

        static func path(inCrash line: Swift.Substring) -> Swift.String? {
            guard let command = line.firstRange(of: "swift-frontend -frontend -c ") else { return nil }
            for argument in arguments(line[command.upperBound...]) {
                if argument == "-primary-file" { continue }
                guard argument.hasPrefix("/") else { return nil }
                return argument
            }
            return nil
        }

        static func arguments(_ text: Swift.Substring) -> [Swift.String] {
            var words: [Swift.String] = []
            var word = ""
            var started = false
            var quoted = false
            var escaped = false
            for character in text {
                if escaped {
                    word.append(character)
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                    started = true
                } else if character == "\"" {
                    quoted.toggle()
                    started = true
                } else if character == " " && !quoted {
                    if started { words.append(word) }
                    word = ""
                    started = false
                } else {
                    word.append(character)
                    started = true
                }
            }
            if started { words.append(word) }
            return words
        }

        static func reason(ofCrashAt index: Swift.Int, in lines: [Swift.Substring]) -> Swift.String {
            var start = Swift.max(0, index - 8)
            if let earlier = lines[start..<index].lastIndex(where: { path(inCrash: $0) != nil }) {
                start = earlier + 1
            }
            let before = lines[start..<index]
            if let assertion = before.last(where: { $0.contains("Assertion failed:") }) {
                return Swift.String(assertion.drop { $0 != "A" })
            }
            let after = lines[index..<Swift.min(lines.count, index + 80)]
            if let crash = after.first(where: { $0.contains("Program crashed:") }) {
                return Swift.String(crash.trimmingPrefix("*** ").drop { $0 == " " })
            }
            return "swift-frontend crashed"
        }

        static func located(_ line: Swift.Substring) -> Swift.Substring {
            let mark = "error: "
            guard line.hasPrefix(mark + "/"), !line.contains(": error: ") else { return line }
            let digit = { (character: Swift.Character) in character.isASCII && character.isNumber }
            let text = line.dropFirst(mark.count)
            for index in text.indices where text[index] == ":" {
                let numbers = text[text.index(after: index)...].prefix { digit($0) || $0 == ":" }
                let parts = numbers.split(separator: ":", omittingEmptySubsequences: false)
                guard parts.count == 2, parts.allSatisfy({ !$0.isEmpty }), numbers.endIndex < text.endIndex, text[numbers.endIndex] == " " else { continue }
                return "\(text[..<numbers.endIndex]): \(mark)\(text[numbers.endIndex...].dropFirst())"
            }
            return line
        }

        package static func path(inError line: Swift.Substring) -> Swift.String? {
            guard line.hasPrefix("/"), let error = line.firstRange(of: ": error: ") else { return nil }
            var head = line[..<error.lowerBound]
            for _ in 0..<2 {
                guard let colon = head.lastIndex(of: ":"),
                    !head[head.index(after: colon)...].isEmpty,
                    head[head.index(after: colon)...].allSatisfy({ $0.isASCII && $0.isNumber })
                else { return nil }
                head = head[..<colon]
            }
            return Swift.String(head)
        }
    }

    extension Rule.Composition.Member {
        func isTest(_ inside: Swift.String) -> Swift.Bool {
            if inside.hasPrefix("\(Rule.Composition.testable)/") { return true }
            return manifest.targets.contains { target in
                target.kind == .test && inside.hasPrefix("\(target.path?.string ?? "Tests/\(target.name)")/")
            }
        }

        package var dependencies: Swift.Set<Swift.String> {
            Swift.Set(manifest.dependencies.map { "\($0.identity)".lowercased() })
        }
    }

    extension Rule.Composition {
        package static func dependents(of names: Swift.Set<Package.Name>, among members: [Member]) -> [Package.Name] {
            var reached = Swift.Set(names.map { "\($0)" })
            var found: [Package.Name] = []
            var grew = true
            while grew {
                grew = false
                for member in members where !reached.contains("\(member.name)") {
                    guard !member.dependencies.isDisjoint(with: reached) else { continue }
                    reached.insert("\(member.name)")
                    found.append(member.name)
                    grew = true
                }
            }
            return found.sorted { "\($0)" < "\($1)" }
        }
    }

    extension Rule.Composition {
        package static func layers(of members: [Rule.Composition.Member]) -> [[Package.Name]] {
            let names = Swift.Set(members.map { "\($0.name)" })
            var unit: [Swift.String: Swift.Set<Swift.String>] = [:]
            for loop in loops(among: members) {
                let set = Swift.Set(loop.members.map { "\($0)" })
                for name in set { unit[name] = set }
            }
            var needs: [Swift.String: Swift.Set<Swift.String>] = [:]
            for member in members {
                let own = unit["\(member.name)"] ?? ["\(member.name)"]
                needs["\(member.name)", default: []].formUnion(member.dependencies.intersection(names).subtracting(own))
            }
            for (name, own) in unit {
                for other in own { needs[name, default: []].formUnion(needs[other] ?? []) }
            }
            var depths: [Swift.String: Swift.Int] = [:]
            func depth(_ name: Swift.String) -> Swift.Int {
                if let known = depths[name] { return known }
                let found = (needs[name] ?? []).map { depth($0) + 1 }.max() ?? 0
                depths[name] = found
                return found
            }
            let sorted = members.sorted { "\($0.name)" < "\($1.name)" }
            let layered = Dictionary(grouping: sorted) { depth("\($0.name)") }
            return layered.keys.sorted().map { layered[$0]?.map(\.name) ?? [] }
        }
    }
#endif
