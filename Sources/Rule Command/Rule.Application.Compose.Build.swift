#if Command
    import File_System
    import Package_Manager
    import Package_Manager_Model
    import Process
    package import Rule
    import Rule_Composition
    import Sweep

    extension Rule.Application.Compose {
        struct Build {
            var composition: Rule::Rule.Composition?
            var verdicts: [Verdict] = []
            var removed: Swift.Set<Swift.String> = []
            var untested: Swift.Set<Swift.String> = []
            var runs = 0
            var weights: [Rule::Rule.Composition.Weight] = []
            var counted: Swift.Set<Swift.String> = []
            var finished = false
            var crashes: [Swift.String: Swift.String] = [:]
        }

        func building(
            _ members: [Rule::Rule.Composition.Member],
            in directory: File.Directory,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) -> Build {
            var build = Build()
            let rounds = Swift.max(self.rounds ?? 16, 1)
            var layered = false
            if weighed { _ = await weights(in: directory, into: &build) }
            for round in 1...rounds {
                let kept = build.kept(members)
                guard !kept.isEmpty else { return build }
                let composition = try Rule::Rule.Composition(
                    kept,
                    traits: defaults ? .defaults : .declared,
                    deprecations: lenient ? .warnings : .stated,
                    testing: try await Self.testing()
                )
                for departure in composition.departures {
                    build.removed.insert("\(departure.member)")
                    build.say(departure.member, departure.state, departure.detail)
                }
                try await Self.blocking { () throws(Rule::Rule.Error) in
                    try composition.write(into: directory)
                }
                let resolution = try await swift(
                    ["package", "resolve"],
                    in: directory,
                    log: "\(logs)/resolve-\(round).log"
                )
                guard resolution.status == .exited(code: 0) else {
                    if build.refuse(in: resolution.text, among: composition.members) { continue }
                    if build.part(in: resolution.text, among: composition.members) { continue }
                    let first = Self.first(error: resolution.text)
                    for member in composition.members {
                        build.say(
                            member.name,
                            .notrun,
                            "the package did not resolve: \(first ?? "\(resolution.status)")"
                        )
                    }
                    return build
                }
                let manifests = try await Self.blocking { () throws(Rule::Rule.Error) in
                    try Self.refuse(fetched: directory, naming: composition.members)
                    return try Self.manifests(fetched: directory)
                }
                let addresses = composition.members.flatMap(\.addresses).map { "\"\($0)\"" }
                if build.part(beside: manifests + addresses, among: composition.members) { continue }
                let whole =
                    try await xcodebuild
                    ? self.xcode(in: directory, log: "\(logs)/build-\(round).log")
                    : swift(
                        ["build", "--build-tests"] + configurationArguments + jobsArguments + weighing(in: directory),
                        in: directory,
                        log: "\(logs)/build-\(round).log"
                    )
                build.runs += 1
                if weighed { build.weigh(await weights(in: directory, into: &build)) }
                print(
                    "round \(round): \(composition.members.count) packages, the build ended with \(whole.status)"
                )
                if whole.status == .exited(code: 0) {
                    build.composition = composition
                    if !defaults && !xcodebuild { try await every(composition, into: &build, in: directory, logs: logs) }
                    return build
                }
                let failures = composition.failures(in: whole.text, root: "\(directory.path)")
                guard !failures.isEmpty else {
                    if build.refuse(in: whole.text, among: composition.members) { continue }
                    if build.part(in: whole.text, among: composition.members) { continue }
                    let reason: Swift.String =
                        if whole.status == .signaled(signal: 9) {
                            "the build was killed (round \(round)); it may have run out of memory"
                        } else {
                            "the build failed without an error in a repository's files: \(Self.first(error: whole.text) ?? "\(whole.status)")"
                        }
                    for member in composition.members { build.say(member.name, .notrun, reason) }
                    return build
                }
                if build.crashed(first: failures) {
                    print("the compiler crashed; the build runs once more")
                    continue
                }
                build.absorb(failures, among: composition.members)
                if xcodebuild {
                    let projects = Dictionary(
                        composition.members.map { ("\($0.manifest.name)", $0) },
                        uniquingKeysWith: { first, _ in first }
                    )
                    for (project, command) in Self.failedCommands(in: whole.text) {
                        guard let member = projects[project],
                            !build.removed.contains("\(member.name)"), !build.untested.contains("\(member.name)")
                        else { continue }
                        build.say(member.name, .red, "a build command fails: \(command)")
                        build.remove(
                            member.name,
                            among: composition.members,
                            because: "it depends on \(member.name), whose build fails"
                        )
                    }
                    build.finished = true
                    return build
                }
                guard !layered, round >= 3 else { continue }
                layered = true
                try await alone(composition, into: &build, in: directory, logs: logs)
            }
            for member in build.kept(members) {
                build.say(member.name, .notrun, "the build did not succeed in \(rounds) rounds")
            }
            return build
        }

        private func every(
            _ composition: Rule::Rule.Composition,
            into build: inout Build,
            in directory: File.Directory,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) {
            for member in composition.members where member.forked && member.traited && !member.optional.isEmpty {
                let package = File.Directory(try Self.path("\(directory.path)/\(Rule::Rule.Composition.packages)/\(member.name)"))
                for product in member.manifest.products {
                    guard case .library = product.kind else { continue }
                    let run = try await swift(
                        ["build", "--enable-all-traits", "--product", "\(product.name)", "--scratch-path", "\(directory.path)/every-trait/\(member.name)"]
                            + configurationArguments + jobsArguments,
                        in: package,
                        log: "\(logs)/every-trait-\(member.name).log"
                    )
                    build.runs += 1
                    guard run.status != .exited(code: 0) else { continue }
                    let error = Self.first(error: run.text) ?? "\(run.status)"
                    build.say(member.name, .red, "its product \(product.name) does not build with every trait on: \(error)")
                    break
                }
            }
        }

        private func alone(
            _ composition: Rule::Rule.Composition,
            into build: inout Build,
            in directory: File.Directory,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) {
            let members = composition.members
            let named = Dictionary(members.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            for layer in Rule::Rule.Composition.layers(of: members) {
                for name in layer where !build.removed.contains("\(name)") {
                    guard let member = named[name] else { continue }
                    var products: [(name: Package.Product.Name, tests: Swift.Bool)] = []
                    if !member.tests.isEmpty && !build.untested.contains("\(name)") {
                        products.append((member.products.tests, true))
                    } else if member.hasSources {
                        products.append((member.products.sources, false))
                    }
                    products += (member.executables + member.libraries).map { ($0, false) }
                    var index = 0
                    while index < products.count, !build.removed.contains("\(name)") {
                        let product = products[index]
                        index += 1
                        let run = try await swift(
                            ["build", "--product", "\(product.name)"] + configurationArguments + jobsArguments + weighing(in: directory),
                            in: directory,
                            log: "\(logs)/alone-\(name)-\(index).log"
                        )
                        build.runs += 1
                        if weighed { build.weigh(await weights(in: directory, into: &build)) }
                        guard run.status != .exited(code: 0) else { continue }
                        let failures = composition.failures(in: run.text, root: "\(directory.path)")
                        if build.crashed(first: failures) {
                            index -= 1
                            continue
                        }
                        let error = Self.first(error: run.text) ?? "\(run.status)"
                        if !failures.isEmpty {
                            build.absorb(failures, among: members)
                            if build.untested.contains("\(name)") && member.hasSources
                                && !build.removed.contains("\(name)")
                            {
                                products.insert((member.products.sources, false), at: index)
                            }
                        } else if product.tests && member.hasSources {
                            build.untested.insert("\(name)")
                            build.say(name, .red, "its tests do not build: \(error)")
                            products.insert((member.products.sources, false), at: index)
                        } else {
                            build.say(name, .red, "its product \(product.name) does not build: \(error)")
                            build.remove(
                                name,
                                among: members,
                                because: "it depends on \(name), whose product \(product.name) does not build"
                            )
                        }
                    }
                }
                print("layer of \(layer.count) built alone; \(build.removed.count) packages left out so far")
            }
        }

        private func weighing(in directory: File.Directory) -> [Swift.String] {
            weighed ? ["-Xswiftc", "-stats-output-dir", "-Xswiftc", Self.statistics(in: directory)] : []
        }

        private static func statistics(in directory: File.Directory) -> Swift.String { "\(directory.path)/statistics" }

        private func weights(in directory: File.Directory, into build: inout Build) async -> [Rule::Rule.Composition.Weight] {
            Self.measured(in: Self.statistics(in: directory), counted: &build.counted)
        }

        static func measured(in folder: Swift.String, counted: inout Swift.Set<Swift.String>) -> [Rule::Rule.Composition.Weight] {
            var texts: [Swift.String] = []
            do {
                try Self.make(folder)
                for name in try Rule.Application.Sweep.Graph.entries(of: folder) where name.hasSuffix(".json") && !counted.contains(name) {
                    do {
                        texts.append(try Rule::Rule.Composition.text(at: try Self.path("\(folder)/\(name)")))
                        counted.insert(name)
                    } catch {
                        print("the weights of \(name) are left out: \(error)")
                    }
                }
            } catch {
                print("the weights of this round are left out: \(error)")
            }
            return Rule::Rule.Composition.Weight.all(in: texts)
        }

        private func xcode(
            in directory: File.Directory,
            log: Swift.String
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String) {
            let name = Swift.String("\(directory.path)".split(separator: "/").last ?? "")
            var result = try await xcode(scheme: "\(name)-Package", in: directory, log: log)
            if result.text.contains("does not contain a scheme named") {
                result = try await xcode(scheme: name, in: directory, log: log)
            }
            return result
        }

        private func xcode(
            scheme: Swift.String,
            in directory: File.Directory,
            log: Swift.String
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String) {
            let arguments = [
                "-scheme", scheme,
                "-destination", "platform=macOS",
                "-configuration", configuration == "release" ? "Release" : "Debug",
                "-derivedDataPath", "\(directory.path)/.xcodebuild",
                "-skipMacroValidation", "-skipPackagePluginValidation",
                "build-for-testing",
            ]
            return try await run(
                ["/usr/bin/xcodebuild"] + arguments,
                shown: "xcodebuild \(arguments.joined(separator: " "))",
                in: directory,
                log: log
            )
        }

        static func failedCommands(
            in text: Swift.String
        ) -> [(
            project: Swift.String, command: Swift.String
        )] {
            var found: [(project: Swift.String, command: Swift.String)] = []
            var listing = false
            for line in Rule::Rule.Composition.Log.plain(text).split(
                separator: "\n",
                omittingEmptySubsequences: false
            ) {
                if line.hasPrefix("The following build commands failed:") {
                    listing = true
                    continue
                }
                guard listing else { continue }
                guard line.hasPrefix("\t") else { break }
                guard let range = line.ranges(of: " from project '").last, line.hasSuffix("')") else {
                    continue
                }
                let project = Swift.String(line[range.upperBound..<line.index(line.endIndex, offsetBy: -2)])
                guard !found.contains(where: { $0.project == project }) else { continue }
                found.append((project, Swift.String(line.drop { $0 == "\t" || $0 == " " })))
            }
            return found
        }

        static let refused = "its manifest is refused"

        static let apart = "it cannot stand in one graph with the packages beside it"

        static func manifests(fetched directory: File.Directory) throws(Rule::Rule.Error) -> [Swift.String] {
            let root = "\(directory.path)/.build/checkouts"
            guard File(try path(root)).stat.isDirectory else { return [] }
            var texts: [Swift.String] = []
            for name in try Rule.Application.Sweep.Graph.entries(of: root) {
                let file = try path("\(root)/\(name)/Package.swift")
                if File(file).stat.isFile { texts.append(try Rule::Rule.Composition.text(at: file)) }
            }
            return texts
        }

        static func first(error text: Swift.String) -> Swift.String? {
            Rule::Rule.Composition.Log.plain(text).split(separator: "\n").first {
                $0.contains("error:")
            }.map(Swift.String.init)
        }
    }

    extension Rule.Application.Compose.Build {
        mutating func say(
            _ member: Package.Name,
            _ state: Rule::Rule.Composition.Result.State,
            _ detail: Swift.String
        ) {
            guard !verdicts.contains(where: { $0.member == member }) else { return }
            verdicts.append(.init(member: member, state: state, detail: detail))
        }

        mutating func refuse(in text: Swift.String, among members: [Rule::Rule.Composition.Member]) -> Swift.Bool {
            var refused = false
            for line in Rule::Rule.Composition.Log.plain(text).split(separator: "\n") {
                guard let mark = line.firstRange(of: "error: '") else { continue }
                let rest = line[mark.upperBound...]
                guard let quote = rest.firstRange(of: "': ") else { continue }
                let named = rest[..<quote.lowerBound].lowercased()
                guard let member = members.first(where: { "\($0.name)".lowercased() == named }), !removed.contains("\(member.name)") else {
                    continue
                }
                say(member.name, .notrun, "\(Rule.Application.Compose.refused): \(rest[quote.upperBound...])")
                remove(member.name, among: members, because: "it depends on \(member.name), whose manifest is refused")
                refused = true
            }
            return refused
        }

        mutating func part(in text: Swift.String, among members: [Rule::Rule.Composition.Member]) -> Swift.Bool {
            let errors = Rule::Rule.Composition.Log.plain(text).split(separator: "\n").filter { $0.contains("error: ") }
            return part(members, because: errors.first.map(Swift.String.init) ?? "") { name in errors.contains { $0.lowercased().contains("'\(name)'") } }
        }

        mutating func part(beside manifests: [Swift.String], among members: [Rule::Rule.Composition.Member]) -> Swift.Bool {
            let named = manifests.flatMap { Sweep::Sweep.Manifests.repositories(namedIn: $0) }.map { $0.lowercased() }
            let outside = named.filter { address in !Rule.organizations.contains { address.hasPrefix("\($0)/") } }
            let originals = Swift.Set(outside.compactMap { $0.split(separator: "/").last.map(Swift.String.init) })
            return part(members, because: "another package takes the original of the same name", where: originals.contains)
        }

        private mutating func part(
            _ members: [Rule::Rule.Composition.Member],
            because reason: Swift.String,
            where isApart: (Swift.String) -> Swift.Bool
        ) -> Swift.Bool {
            let tested = members.filter(\.tested)
            var leaving = tested.filter { $0.forked && isApart("\($0.name)".lowercased()) }
            if leaving.count == tested.count { leaving = Swift.Array(leaving.dropFirst()) }
            for member in leaving {
                say(member.name, .notrun, "\(Rule.Application.Compose.apart): \(reason)")
                remove(member.name, among: members, because: "it depends on \(member.name), which is built apart")
            }
            return !leaving.isEmpty
        }

        mutating func crashed(first failures: [Rule::Rule.Composition.Failure]) -> Swift.Bool {
            let new = failures.filter { $0.isCrash && crashes["\($0.member)"] == nil }
            for failure in new { crashes["\(failure.member)"] = failure.message }
            return !new.isEmpty
        }

        mutating func weigh(_ newer: [Rule::Rule.Composition.Weight]) {
            let modules = Swift.Set(newer.map(\.module))
            weights = (weights.filter { !modules.contains($0.module) } + newer).sorted { $0.module < $1.module }
        }

        mutating func absorb(
            _ failures: [Rule::Rule.Composition.Failure],
            among members: [Rule::Rule.Composition.Member]
        ) {
            var leaving: [Package.Name] = []
            func unresolved(_ failure: Rule::Rule.Composition.Failure) -> Swift.Bool {
                failure.message.lowercased().contains("unable to resolve module dependency")
            }
            let first = failures.filter { !unresolved($0) }
            let then = failures.filter(unresolved)
            let named = Dictionary(members.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            for failure in first + then {
                guard let member = named[failure.member] else { continue }
                if unresolved(failure),
                    leaving.contains(where: { leaving in
                        Rule::Rule.Composition.dependents(of: [leaving], among: members).contains(
                            member.name
                        )
                    })
                {
                    continue
                }
                if failure.inTests && member.tested && !untested.contains("\(member.name)") {
                    untested.insert("\(member.name)")
                    say(member.name, .red, "its tests do not compile: \(failure.message)")
                } else {
                    say(member.name, .red, "its sources do not compile: \(failure.message)")
                    leaving.append(member.name)
                }
            }
            for name in leaving {
                remove(name, among: members, because: "it depends on \(name), whose sources do not compile")
            }
        }

        mutating func remove(
            _ name: Package.Name,
            among members: [Rule::Rule.Composition.Member],
            because reason: Swift.String
        ) {
            removed.insert("\(name)")
            for dependent in Rule::Rule.Composition.dependents(of: [name], among: members) {
                removed.insert("\(dependent)")
                say(dependent, .notbuilt, reason)
            }
        }

        func kept(
            _ members: [Rule::Rule.Composition.Member]
        ) -> [Rule::Rule.Composition
            .Member]
        {
            members.filter { !removed.contains("\($0.name)") }.map { member in
                var member = member
                if untested.contains("\(member.name)") { member.tested = false }
                return member
            }
        }
    }
#endif
