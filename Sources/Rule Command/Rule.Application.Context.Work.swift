#if Command
    package import Git
    package import Git_Client
    package import Rule

    extension Rule.Application.Context {
        package struct Work: Sendable, Equatable {
            package let targets: [Swift.String]
            package let kinds: [Rule::Rule.Source.Kind]
            package let line: Swift.String
        }
    }

    extension Rule.Application.Context.Work {
        package init(
            targets: [Swift.String],
            kinds: [Swift.String],
            place: Rule.Application.Context.Place,
            among known: [Swift.String],
            git: Git.Client = .init()
        ) throws(Rule::Rule.Error) {
            var stated: [Rule::Rule.Source.Kind] = []
            for kind in kinds {
                guard let known = Rule::Rule.Source.Kind(rawValue: kind) else {
                    let names = Rule::Rule.Source.Kind.allCases.map(\.rawValue).joined(separator: ", ")
                    throw .configuration("--kind \(kind) is no kind of file; it is one of \(names)")
                }
                stated.append(known)
            }
            guard targets.isEmpty, kinds.isEmpty, place.paths.isEmpty else {
                self.init(
                    targets: targets,
                    kinds: stated,
                    paths: place.paths.map(place.inside),
                    from: "as stated"
                )
                return
            }
            var why = "no Swift file differs from where the branch left origin/main"
            var elsewhere: Swift.Set<Swift.String> = []
            var others: Swift.String { elsewhere.sorted().joined(separator: ", ") }
            do throws(Rule::Rule.Error) {
                let changed = try Rule.Application.Lint.Comparison(at: place.root, git: git).files
                let own = changed.filter { path in
                    let package = place.package(changed: path)
                    if let package, package != place.folder { elsewhere.insert(package.isEmpty ? "." : package) }
                    return package == place.folder
                }
                guard own.isEmpty else {
                    let files = own.count == 1 ? "the 1 Swift file that differs" : "the \(own.count) Swift files that differ"
                    let source = "read from \(files) from where the branch left origin/main"
                    self.init(
                        targets: [],
                        kinds: [],
                        paths: own,
                        from: elsewhere.isEmpty ? source : "\(source) (others changed in the packages \(others))"
                    )
                    return
                }
            } catch {
                why = "the changed files are not known (\(error))"
            }
            if !elsewhere.isEmpty { why = "the only changed Swift files are in other packages: \(others)" }
            self.init(
                targets: [],
                kinds: [],
                line: "Work: nothing stated, and \(why), so this is for every kind of file. State the work with the paths you will write, "
                    + "--target <name> or --kind manifest|source|test."
                    + (known.isEmpty ? "" : " Targets: \(known.joined(separator: ", ")).")
            )
        }

        private init(targets: [Swift.String], kinds: [Rule::Rule.Source.Kind], paths: [Swift.String], from source: Swift.String) {
            let read = paths.map(Self.read)
            let targets = Swift.Set(targets + read.compactMap(\.target)).sorted()
            let known = Swift.Set(kinds + read.compactMap(\.kind))
            let kinds = Rule::Rule.Source.Kind.allCases.filter(known.contains)
            self.init(
                targets: targets,
                kinds: kinds,
                line: "Work, \(source): "
                    + (targets.isEmpty ? "no target" : "target \(targets.joined(separator: ", "))") + "; "
                    + (kinds.isEmpty ? "every kind of file" : "kind \(kinds.map(\.rawValue).joined(separator: ", "))") + "."
            )
        }

        static func read(_ path: Swift.String) -> (target: Swift.String?, kind: Rule::Rule.Source.Kind?) {
            let parts = path.split(separator: "/")
            let name = parts.last ?? ""
            guard let holder = parts.firstIndex(where: Rule.Application.Context.Place.holds) else {
                guard name.hasSuffix(".swift") else { return (nil, nil) }
                if name == "Package.swift" || name.hasPrefix("Package@swift") { return (nil, .manifest) }
                return (nil, parts.dropLast().contains { $0.hasSuffix("Tests") } ? .test : .source)
            }
            return (holder + 2 < parts.count ? Swift.String(parts[holder + 1]) : nil, parts[holder] == "Tests" ? .test : .source)
        }
    }
#endif
