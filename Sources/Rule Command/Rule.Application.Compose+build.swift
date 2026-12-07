import File_System
import Package_Manager
import Process
import Rule_Composition
public import Rule_Model

extension Rule.Application.Compose {
    /// What a build of the composition found: the composition that built, when one did, and a verdict for each
    /// member that did not build or was left out.
    struct Build {
        var composition: Rule_Model::Rule.Composition?
        var verdicts: [Verdict] = []
        /// The members left out, with the members that depend on them.
        var removed: Swift.Set<Swift.String> = []
        /// The members whose tests are left out because they do not compile.
        var untested: Swift.Set<Swift.String> = []
        /// The runs of the build tool.
        var runs = 0
        /// Whether every member that has no verdict built, though the composition as a whole did not.
        var finished = false

        struct Verdict {
            var member: Package.Name
            var state: Rule_Model::Rule.Composition.Result.State
            var detail: Swift.String
        }

        /// One verdict for a member; a later one for the same member is not kept.
        mutating func say(
            _ member: Package.Name,
            _ state: Rule_Model::Rule.Composition.Result.State,
            _ detail: Swift.String
        ) {
            guard !verdicts.contains(where: { $0.member == member }) else { return }
            verdicts.append(.init(member: member, state: state, detail: detail))
        }

        /// The compiler's errors of one build: a member whose tests do not compile stays without its tests; a member
        /// whose sources do not compile leaves, with every member that depends on it.
        mutating func absorb(
            _ failures: [Rule_Model::Rule.Composition.Failure],
            among members: [Rule_Model::Rule.Composition.Member]
        ) {
            var leaving: [Package.Name] = []
            // `xcodebuild` does not compile a target whose module a failed one is: its error is that the module
            // cannot be found. Such a member is red only when no member it depends on failed.
            let unresolved = "Unable to resolve module dependency"
            let first = failures.filter { !$0.message.contains(unresolved) }
            let then = failures.filter { $0.message.contains(unresolved) }
            for failure in first + then {
                guard let member = members.first(where: { $0.name == failure.member }) else { continue }
                if failure.message.contains(unresolved),
                    leaving.contains(where: { leaving in
                        Rule_Model::Rule.Composition.dependents(of: [leaving], among: members).contains(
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

        /// A member leaves, with every member that depends on it, which is not built.
        mutating func remove(
            _ name: Package.Name,
            among members: [Rule_Model::Rule.Composition.Member],
            because reason: Swift.String
        ) {
            removed.insert("\(name)")
            for dependent in Rule_Model::Rule.Composition.dependents(of: [name], among: members) {
                removed.insert("\(dependent)")
                say(dependent, .notbuilt, reason)
            }
        }

        /// The members still in, with their tests where they compile.
        func kept(
            _ members: [Rule_Model::Rule.Composition.Member]
        ) -> [Rule_Model::Rule.Composition
            .Member]
        {
            members.filter { !removed.contains("\($0.name)") }.map { member in
                var member = member
                if untested.contains("\(member.name)") { member.tested = false }
                return member
            }
        }
    }

    /// Writes the composition and builds it, and leaves the composition that built on disk.
    ///
    /// With `--xcodebuild` (macOS) it is one `xcodebuild build-for-testing`, which goes on with every target that
    /// does not depend on a failed one: each member whose files have an error is red, and each that depends on one
    /// whose sources fail is not built. That build is in its own derived data, `.xcodebuild` in the composition, and
    /// lays out its products as Xcode does (a dynamic library is a framework), so `swift test` cannot use it.
    ///
    /// Otherwise it is `swift build`, which ends at its first failing target. The whole composition is built first;
    /// when that fails, the members its errors name are taken out with those that depend on them, and the rest is
    /// built again, at most `--rounds` times. When three rounds have not built, every member left is built alone,
    /// layer by layer, by its products, so that each failure is named and a member is tried only when every member
    /// it depends on built.
    func building(
        _ members: [Rule_Model::Rule.Composition.Member],
        in directory: File.Directory,
        logs: Swift.String
    ) async throws(Rule_Model::Rule.Error) -> Build {
        var build = Build()
        let rounds = Swift.max(self.rounds ?? 16, 1)
        var layered = false
        for round in 1...rounds {
            let kept = build.kept(members)
            let composition = try Rule_Model::Rule.Composition(
                kept,
                traits: defaults ? .defaults : .declared,
                deprecations: lenient ? .warnings : .stated
            )
            for departure in composition.departures {
                build.removed.insert("\(departure.member)")
                build.say(departure.member, departure.state, departure.detail)
            }
            try await Self.blocking { () throws(Rule_Model::Rule.Error) in
                try composition.write(into: directory)
            }
            let resolution = try await swift(
                ["package", "resolve"],
                in: directory,
                log: "\(logs)/resolve-\(round).log"
            )
            guard resolution.status == .exited(code: 0) else {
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
            try await Self.blocking { () throws(Rule_Model::Rule.Error) in
                try Self.refuse(fetched: directory, naming: composition.members)
            }
            let whole =
                try await xcodebuild
                ? self.xcode(in: directory, log: "\(logs)/build-\(round).log")
                : swift(
                    ["build", "--build-tests"] + configurationArguments,
                    in: directory,
                    log: "\(logs)/build-\(round).log"
                )
            build.runs += 1
            print(
                "round \(round): \(composition.members.count) packages, the build ended with \(whole.status)"
            )
            if whole.status == .exited(code: 0) {
                build.composition = composition
                return build
            }
            let failures = composition.failures(in: whole.text, root: "\(directory.path)")
            guard !failures.isEmpty else {
                let reason: Swift.String
                if whole.status == .signaled(signal: 9) {
                    reason = "the build was killed (round \(round)); it may have run out of memory"
                } else {
                    reason =
                        "the build failed without an error in a repository's files: \(Self.first(error: whole.text) ?? "\(whole.status)")"
                }
                for member in composition.members { build.say(member.name, .notrun, reason) }
                return build
            }
            build.absorb(failures, among: composition.members)
            if xcodebuild {
                // Every target that does not depend on a failed one was built. A command that failed without an
                // error in a member's file (a link, a copy) names its target's project, the member's package.
                for (project, command) in Self.failedCommands(in: whole.text) {
                    guard let member = composition.members.first(where: { "\($0.manifest.name)" == project }),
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
            // The next round builds the rest without what this one named, which costs only what is left to compile.
            // Building every member alone names every failure at once, but it plans the build once for each product:
            // hours in a part of a few hundred packages, past a hosted job's time limit. So it runs only when three
            // rounds have not built.
            guard !layered, round >= 3 else { continue }
            layered = true
            try await alone(composition, into: &build, in: directory, logs: logs)
        }
        for member in build.kept(members) {
            build.say(member.name, .notrun, "the build did not succeed in \(rounds) rounds")
        }
        return build
    }

    /// Builds every member of the composition that is still in alone, by its products, layer by layer, and takes
    /// out each that fails with the members that depend on it. A member whose products are built already costs
    /// one planning of the build for each product.
    private func alone(
        _ composition: Rule_Model::Rule.Composition,
        into build: inout Build,
        in directory: File.Directory,
        logs: Swift.String
    ) async throws(Rule_Model::Rule.Error) {
        let members = composition.members
        for layer in Rule_Model::Rule.Composition.layers(of: members) {
            for name in layer where !build.removed.contains("\(name)") {
                guard let member = members.first(where: { $0.name == name }) else { continue }
                // The tests' product holds the member's sources too, so one run builds both; the sources' product
                // is built alone only when the tests are out or fail without naming a file.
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
                        ["build", "--product", "\(product.name)"] + configurationArguments,
                        in: directory,
                        log: "\(logs)/alone-\(name)-\(index).log"
                    )
                    build.runs += 1
                    guard run.status != .exited(code: 0) else { continue }
                    let failures = composition.failures(in: run.text, root: "\(directory.path)")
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

    /// `xcodebuild build-for-testing` of the composition's scheme, which is the composition's directory's name.
    private func xcode(
        in directory: File.Directory,
        log: Swift.String
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
        let name = Swift.String("\(directory.path)".split(separator: "/").last ?? "")
        // SwiftPM names the scheme of a package's every target `<name>-Package`, or `<name>` when it has one.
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
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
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

    /// The commands that `xcodebuild` lists as failed, each with the project of its target: one for each project,
    /// the first.
    static func failedCommands(
        in text: Swift.String
    ) -> [(
        project: Swift.String, command: Swift.String
    )] {
        var found: [(project: Swift.String, command: Swift.String)] = []
        var listing = false
        for line in Rule_Model::Rule.Composition.Log.plain(text).split(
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

    /// The first line of a tool's output that says `error:`, without colour.
    static func first(error text: Swift.String) -> Swift.String? {
        Rule_Model::Rule.Composition.Log.plain(text).split(separator: "\n").first {
            $0.contains("error:")
        }.map(Swift.String.init)
    }
}
