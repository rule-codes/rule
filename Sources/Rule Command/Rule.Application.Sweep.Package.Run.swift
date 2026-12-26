#if Command
    import Cardinal
    import Command
    import Console
    import File_System
    import Git
    import Git_Client
    import JSON
    import Kernel
    import Package_Manager
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep.Package {
        struct Run {
            let command: Rule.Application.Sweep.Package
            let work: Swift.String
            let folder: Swift.String
            var scratch: Swift.String
            let end: Swift.ContinuousClock.Instant
            let plan: Rule::Rule.Composition.Plan.Part
            let heads: [Swift.String: Rule.Application.Sweep.Head]
            let graph: [Swift.String: Rule::Rule.Composition.Plan.Node]
            var tool: Rule.Application.Compose
            var results: [Sweep::Sweep.Result] = []
            var mirrors: Swift.String = ""
            var linking: [Swift.String] = []
            var measuring: Rule.Application.Sweep.Measuring? = nil
            let listing: Rule.Application.Sweep.Listing?
            var attempts: [Sweep::Sweep.Attempt] = []
            var unpassed: [Sweep::Sweep.Unpassed] = []
            var step: (began: Swift.ContinuousClock.Instant, allowed: Swift.Duration)? = nil
            let devices: [Rule::Rule.Sweep.Device]
            var platforms: [Swift.String]

            init(_ command: Rule.Application.Sweep.Package) throws(Rule::Rule.Error) {
                self.command = command
                self.end = Swift.ContinuousClock.now.advanced(by: .seconds(command.left(now: Swift.Int(Time.Instant.realtime().seconds))))
                let work = try Rule.Application.Sweep.Part.absolute(command.work)
                self.work = work
                let folder = command.scratch.isEmpty ? "\(work)/scratch" : command.scratch
                self.folder = folder
                self.scratch = folder
                let plan = Rule::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
                guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                    throw .configuration("plan.json has no group \(command.part)")
                }
                self.plan = part
                self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
                self.listing = try .init(in: work)
                var graph: [Swift.String: Rule::Rule.Composition.Plan.Node] = [:]
                for node in try Rule.Application.Sweep.graph("\(work)/graph.json") { graph[node.name] = node }
                self.graph = graph
                self.devices = Rule::Rule.Sweep.Device.named(command.platform)
                self.platforms = devices.isEmpty ? [command.platform] : devices.map(\.rawValue)
                self.tool = .init(platform: command.platform)
            }
        }
    }

    extension Rule.Application.Sweep.Package.Run {
        mutating func measure(
            _ name: Swift.String,
            root: Swift.String,
            logs: Swift.String,
            since t0: Swift.ContinuousClock.Instant
        ) async throws(Rule::Rule.Error) -> (detail: Swift.String, proof: Rule::Rule.Sweep.Proof?, seconds: Swift.Int?)? {
            try Rule.Application.Compose.make("\(root)/.swiftpm/configuration")
            try Rule.Application.Compose.write(mirrors + "\n", at: "\(root)/.swiftpm/configuration/mirrors.json")
            if let listing { try Rule.Application.Compose.write(listing.list.resolved, at: "\(root)/\(Rule.Application.Sweep.Pinned.resolved)") }
            self.scratch = try Self.clean(folder)
            let directory = File.Directory(try Rule.Application.Compose.path(root))
            let log = "\(logs)/\(name).resolve.log"
            var resolve = try await tool.swift(["package", "resolve", "--scratch-path", self.scratch], in: directory, log: log, timeout: limit(1200))
            if Self.limited(resolve.status) || Self.crashed(resolve.status), Swift.ContinuousClock.now.advanced(by: .seconds(60)) < end {
                print("the resolve of \(name) ended with \(resolve.status); once more on a clean scratch folder")
                attempts.append(.init(kind: .machine, detail: "the resolve ended with \(resolve.status)"))
                self.scratch = try Self.clean(folder)
                resolve = try await tool.swift(["package", "resolve", "--scratch-path", self.scratch], in: directory, log: log, timeout: limit(1200))
            }
            let scratch = ["--scratch-path", self.scratch]
            if resolve.status == .exited(code: 0), !File(try Rule.Application.Compose.path("\(root)/Sources")).stat.isDirectory {
                let dump = try await tool.swift(["package", "dump-package"] + scratch, in: directory, log: "\(logs)/\(name).dump.log", timeout: limit(600))
                guard dump.status == .exited(code: 0) else {
                    judge(name, step: "dump-package", run: dump, since: t0)
                    return nil
                }
                if Self.targetless(dump.text) {
                    say(name, .empty, "it declares no target", since: t0)
                    return nil
                }
            }
            guard resolve.status == .exited(code: 0) else {
                if Rule::Rule.Sweep.Outage.refused(in: resolve.text) {
                    say(name, .notrun, "its resolve needs \(Rule.Application.Compose.Reading.unreadable)", since: t0, kind: .failed)
                } else if let kind = Rule::Rule.Sweep.Outage.kind(in: resolve.text) {
                    say(name, .notrun, "the resolve needed the \(kind) and failed: \(Self.firstError(in: resolve.text) ?? "")", since: t0, kind: kind)
                } else {
                    judge(name, step: "resolve", run: resolve, since: t0)
                }
                return nil
            }
            if let mismatch = try mismatch() {
                say(name, .notrun, "a dependency did not resolve at the sweep's head: \(mismatch)", since: t0)
                return nil
            }
            guard devices.isEmpty else {
                try await build(name, in: directory, logs: logs, since: t0)
                return nil
            }
            switch command.platform {
            case "windows", Rule::Rule.Sweep.defaults:
                let traits = command.platform == "windows" ? ["--enable-all-traits"] : []
                let build = try await swiftpm(["build"] + traits + command.flags + scratch, in: directory, log: "\(logs)/\(name).build.log", seconds: 2700)
                guard build.status == .exited(code: 0) else {
                    judge(name, step: "build", run: build, since: t0)
                    return nil
                }
                let manifest = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(root)/Package.swift"))
                guard manifest.contains("testTarget") else { return ("", .undeclared, nil) }
                let xunit = "\(logs)/\(name).xunit.xml"
                let tested = heads[name]?.owner == Rule::Rule.forks ? ["--xunit-output", xunit] : traits
                let test = try await swiftpm(["test"] + tested + command.flags + scratch, in: directory, log: "\(logs)/\(name).test.log", seconds: 1500)
                var reports: [Swift.String] = []
                for file in [xunit.replacing(".xml", with: "-swift-testing.xml"), xunit] {
                    do { reports.append(try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))) } catch {}
                }
                unpassed += Rule::Rule.Sweep.Unpassed.tests(log: test.text, reports: reports)
                guard case .exited(let code) = test.status, Rule::Rule.Composition.Log.passed(exit: code, test.text) else {
                    judge(name, step: "test", run: test, since: t0)
                    return nil
                }
                return (Rule::Rule.Composition.Log.note("", test.text), .init(log: test.text), nil)

            default:
                let toolset = "\(work)/embedded-toolset.json"
                let options: JSON = .array((["-enable-experimental-feature", "Embedded"] + linking).map(JSON.string))
                let settings: JSON = .object([("schemaVersion", .string("1.0")), ("swiftCompiler", .object([("extraCLIOptions", options)]))])
                try Rule.Application.Compose.write(settings.serialize() + "\n", at: toolset)
                let dump = try await tool.swift(["package", "dump-package"] + scratch, in: directory, log: "\(logs)/\(name).dump.log", timeout: limit(600))
                guard dump.status == .exited(code: 0) else {
                    judge(name, step: "dump-package", run: dump, since: t0)
                    return nil
                }
                var json: JSON = .null
                do { json = try JSON.parse(Swift.String(dump.text.drop { $0 != "{" })) } catch {}
                let programs = Rule::Rule.Sweep.Embedded.programs(of: json)
                var targets: [Swift.String] = []
                if let target = graph[name]?.target, !target.isEmpty {
                    targets = [target]
                } else {
                    for target in Rule::Rule.Sweep.Embedded.targets(of: json) {
                        let declared = (json["targets"].array ?? []).first { Swift.String($0["name"]) == target }
                        let path = declared.map { Swift.String($0["path"]) }.flatMap { $0.isEmpty ? nil : $0 } ?? "Sources/\(target)"
                        if try Self.imports(test: "\(root)/\(path)") { continue }
                        targets.append(target)
                    }
                    guard !targets.isEmpty || !programs.isEmpty else {
                        say(
                            name,
                            .notrun,
                            "it has no library target Embedded Swift can build (each is a macro, links swift-syntax or uses a test framework, an integration or test support)",
                            since: t0
                        )
                        return nil
                    }
                }
                let embedded = ["--build-system", "native", "--toolset", toolset]
                for target in targets {
                    let build = try await swiftpm(
                        ["build"] + embedded + ["--target", target] + command.flags + scratch,
                        in: directory,
                        log: "\(logs)/\(name).build.log",
                        seconds: 2700
                    )
                    guard build.status == .exited(code: 0) else {
                        judge(name, step: "build", run: build, since: t0)
                        return nil
                    }
                }
                guard !programs.isEmpty else { return ("", .builds(because: "it declares no Embedded test program"), nil) }
                var seconds = 0
                for program in programs {
                    let build = try await swiftpm(
                        ["build"] + embedded + ["--product", program] + command.flags + scratch,
                        in: directory,
                        log: "\(logs)/\(name).build.log",
                        seconds: 2700
                    )
                    guard build.status == .exited(code: 0) else {
                        judge(name, step: "build of \(program)", run: build, since: t0)
                        return nil
                    }
                    let started = Swift.ContinuousClock.now
                    let run = try await tool.swift(
                        ["run"] + embedded + ["--skip-build"] + command.flags + scratch + [program],
                        in: directory,
                        log: "\(logs)/\(name).test.log",
                        timeout: limit(600)
                    )
                    seconds += Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
                    guard run.status == .exited(code: 0) else {
                        judge(name, step: "the Embedded test program \(program)", run: run, since: t0)
                        return nil
                    }
                }
                let detail = programs.count == 1 ? "its Embedded test program passes" : "its \(programs.count) Embedded test programs pass"
                return (detail, .tests(ran: programs.count, passed: programs.count), seconds)
            }
        }

        mutating func build(
            _ name: Swift.String,
            in directory: File.Directory,
            logs: Swift.String,
            since t0: Swift.ContinuousClock.Instant
        ) async throws(Rule::Rule.Error) {
            let packages = ["-clonedSourcePackagesDirPath", scratch]
            let listed = try await tool.run(
                [Package.Manager.launcher, "xcodebuild", "-list", "-json"] + packages,
                shown: "xcodebuild -list -json",
                in: directory,
                log: "\(logs)/\(name).list.log",
                timeout: limit(1200)
            )
            guard listed.status == .exited(code: 0) else {
                judge(name, step: "xcodebuild -list", run: listed, since: t0)
                return
            }
            guard let scheme = Rule::Rule.Sweep.Device.scheme(listed: listed.text) else {
                say(name, .notrun, "Xcode lists no scheme that builds the whole package", since: t0)
                return
            }
            let prepared = Swift.ContinuousClock.now
            print("\(name) was resolved and listed in \((prepared - t0).components.seconds) seconds")
            let every = platforms
            let earlier = attempts
            defer { platforms = every }
            for (device, began) in zip(devices, [t0] + devices.dropFirst().map { _ in nil }) {
                platforms = [device.rawValue]
                attempts = earlier
                let admitted = graph[name]?.platforms ?? []
                guard device.admits(admitted) else {
                    say(name, .offplatform, Rule::Rule.Sweep.Groups.left(out: device.rawValue, by: admitted))
                    continue
                }
                let start = began ?? Swift.ContinuousClock.now
                repeat {
                    try await build(name, scheme: scheme, for: device, packages: packages, in: directory, logs: logs, since: start)
                } while again(name)
            }
        }

        mutating func build(
            _ name: Swift.String,
            scheme: Swift.String,
            for device: Rule::Rule.Sweep.Device,
            packages: [Swift.String],
            in directory: File.Directory,
            logs: Swift.String,
            since t0: Swift.ContinuousClock.Instant
        ) async throws(Rule::Rule.Error) {
            let arguments =
                ["build", "-scheme", scheme, "-destination", "generic/platform=\(device.destination)", "-derivedDataPath", "\(scratch)/xcode"]
                + packages + ["-skipMacroValidation", "-skipPackagePluginValidation", "CODE_SIGNING_ALLOWED=NO"] + command.flags
            let build = try await tool.run(
                [Package.Manager.launcher, "xcodebuild"] + arguments,
                shown: "xcodebuild \(arguments.joined(separator: " "))",
                in: directory,
                log: "\(logs)/\(name).\(device.rawValue).build.log",
                timeout: limit(2700)
            )
            guard build.status == .exited(code: 0) else {
                judge(name, step: "the \(device.destination) build", run: build, since: t0)
                return
            }
            if let mismatch = try mismatch() {
                say(name, .notrun, "Xcode built a dependency at another commit than the sweep's head: \(mismatch)", since: t0)
                return
            }
            say(
                name,
                .green,
                "built for \(device.destination) with the scheme \(scheme)",
                since: t0,
                proof: .builds(because: "a sweep of \(device.destination) builds and runs no test")
            )
        }

        mutating func swiftpm(
            _ arguments: [Swift.String],
            in directory: File.Directory,
            log: Swift.String,
            seconds: Swift.Int
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String) {
            let first = try await tool.swift(arguments, in: directory, log: log, timeout: limit(seconds))
            let crash = Self.crashed(first.status) ? "SwiftPM crashed with \(first.status)" : first.status == .exited(code: 0) ? nil : Rule::Rule.Sweep.Outage.crash(in: first.text)
            guard let crash else { return first }
            print("\(crash); once more")
            attempts.append(.init(kind: .crashed, detail: crash))
            return try await tool.swift(arguments, in: directory, log: log, timeout: limit(seconds))
        }

        mutating func limit(_ seconds: Swift.Int) -> Swift.Duration {
            let now = Swift.ContinuousClock.now
            let allowed = Swift.max(.seconds(1), Swift.min(.seconds(seconds), end - now))
            step = (now, allowed)
            return allowed
        }

        var reachedLimit: Swift.Bool {
            guard let step else { return true }
            return Swift.ContinuousClock.now - step.began + .seconds(2) >= step.allowed
        }

        static func limited(_ status: Process.Status) -> Swift.Bool {
            status == .signaled(signal: 9) || status == .exited(code: 124) || status == .exited(code: 137)
        }

        static func last(in text: Swift.String) -> Swift.String {
            Rule::Rule.Composition.Log.plain(text).split(whereSeparator: \.isNewline).last.map { Swift.String($0.prefix(300)) } ?? ""
        }

        static func mirrors(_ repositories: [Swift.String], in fleet: Swift.String) -> JSON {
            .object([
                (
                    "object",
                    .array(
                        repositories.flatMap { repository in
                            let name = repository.split(separator: "/").last.map(Swift.String.init) ?? repository
                            return ["", ".git"].map { suffix in
                                JSON.object([
                                    ("original", .string("https://github.com/\(repository)\(suffix)")),
                                    ("mirror", .string("\(fleet)/\(name)")),
                                ])
                            }
                        }
                    )
                ),
                ("version", .number(1)),
            ])
        }

        static func targetless(_ dump: Swift.String) -> Swift.Bool {
            do throws(JSON.Error) {
                return try JSON.parse(Swift.String(dump.drop { $0 != "{" }))["targets"].array?.isEmpty == true
            } catch {
                return false
            }
        }

        static func crashed(_ status: Process.Status) -> Swift.Bool {
            switch status {
            case .signaled(signal: 4), .signaled(signal: 11), .exited(code: 132), .exited(code: 139): true
            case .exited(let code): Swift.UInt32(truncatingIfNeeded: code) >> 28 == 0xC
            default: false
            }
        }

        static func clean(
            _ folder: Swift.String,
            delete: (File.Path) throws(File.System.Delete.Error) -> Void = { path throws(File.System.Delete.Error) in try File.System.Delete.delete(at: path, contents: .deleted) }
        ) throws(Rule::Rule.Error) -> Swift.String {
            for number in 0..<100 {
                let place = number == 0 ? folder : "\(folder)-\(number)"
                let path = try Rule.Application.Compose.path(place)
                guard File.System.Stat.exists(at: path) else { return place }
                do throws(File.System.Delete.Error) { try delete(path) } catch { print("the scratch folder \(place) could not be removed: \(error)") }
                if !File.System.Stat.exists(at: path) { return place }
            }
            throw .configuration("no scratch folder at \(folder) could be removed")
        }

        mutating func judge(_ name: Swift.String, step: Swift.String, run: (status: Process.Status, text: Swift.String), since t0: Swift.ContinuousClock.Instant) {
            if Swift.ContinuousClock.now.advanced(by: .seconds(1)) >= end {
                say(name, .notrun, "the group's deadline came during \(step)", since: t0)
                return
            }
            let last = Self.last(in: run.text)
            if Self.limited(run.status) {
                if run.status != .exited(code: 124), !reachedLimit {
                    say(name, .notrun, "\(step) was killed while the package ran alone, it may have run out of memory, after: \(last)", since: t0, kind: .memory)
                } else if step == "resolve" {
                    say(name, .notrun, "resolve reached its time limit while the package ran alone, after: \(last)", since: t0, kind: .limit)
                } else {
                    say(name, .red, "\(step) reached its time limit while the package ran alone, after: \(last)", since: t0, kind: .limit)
                }
                return
            }
            if Self.crashed(run.status) {
                if ["resolve", "dump-package"].contains(step) {
                    say(name, .notrun, "SwiftPM crashed in \(step) (\(run.status))", since: t0, kind: .machine)
                } else {
                    let times = attempts.last?.kind == .crashed ? "crashed twice" : "crashed"
                    say(name, .red, "\(step) \(times) while the package ran alone (\(run.status)): \(last)", since: t0, kind: .crashed)
                }
                return
            }
            if let owner = Self.owner(in: run.text), owner != name {
                say(name, .notbuilt, "it depends on \(owner): \(Self.firstError(in: run.text) ?? "")", since: t0)
                return
            }
            let detail = Self.firstError(in: run.text) ?? "\(step) ended with \(run.status): \(last)"
            if let crash = Rule::Rule.Sweep.Outage.crash(in: run.text) {
                say(name, .red, "the compiler crashed twice: \(detail == crash ? crash : "\(detail) \(crash)")", since: t0, kind: .crashed)
                return
            }
            if let kind = Rule::Rule.Sweep.Outage.unjudged(step: step, killed: false, error: detail, log: run.text) {
                say(name, .notrun, "\(step) failed without a verdict on the package: \(detail)", since: t0, kind: kind)
                return
            }
            let tests = Rule::Rule.Sweep.Reason(log: run.text).failed
            say(name, .red, detail, since: t0, kind: .failed, tests: tests.isEmpty ? nil : tests)
        }

        func mismatch() throws(Rule::Rule.Error) -> Swift.String? {
            try Rule.Application.Sweep.Pinned.mismatch(in: "\(scratch)/checkouts", at: heads, mirrors: "\(work)/fleet")
        }

        static func firstError(in text: Swift.String) -> Swift.String? {
            let lines = Rule::Rule.Composition.Log.plain(text).replacing("\r", with: "").split(separator: "\n")
            let signs = [": error: ", "recorded an issue", "✘", "Fatal error", "Assertion failed", "Precondition failed", "exited with signal"]
            guard let line = lines.first(where: Rule::Rule.Sweep.Reason.compiler) ?? lines.first(where: { line in signs.contains { line.contains($0) } || line.hasPrefix("error: ") })
            else { return nil }
            var shown = Swift.String(line)
            for marker in ["fleet", "checkouts"] {
                for separator in ["/", "\\"] {
                    if let range = shown.firstRange(of: "\(separator)\(marker)\(separator)") {
                        shown = marker + "/" + shown[range.upperBound...]
                        return Swift.String(shown.prefix(400))
                    }
                }
            }
            return Swift.String(shown.prefix(400))
        }

        static func owner(in text: Swift.String) -> Swift.String? {
            let lines = Rule::Rule.Composition.Log.plain(text).split(separator: "\n")
            guard let line = lines.first(where: Rule::Rule.Sweep.Reason.compiler) else { return nil }
            for separator in ["/", "\\"] {
                if let range = line.firstRange(of: "\(separator)checkouts\(separator)") {
                    let name = line[range.upperBound...].prefix { $0 != "/" && $0 != "\\" }
                    return name.isEmpty ? nil : Swift.String(name)
                }
            }
            return nil
        }

        static func imports(test directory: Swift.String) throws(Rule::Rule.Error) -> Swift.Bool {
            let path = try Rule.Application.Compose.path(directory)
            guard File(path).stat.isDirectory else { return false }
            var found = false
            var files: [Swift.String] = []
            do {
                try File.Directory(path).walk.files { file in
                    if "\(file.path)".hasSuffix(".swift") { files.append("\(file.path)") }
                    return .continue
                }
            } catch {}
            for file in files where !found {
                var text = ""
                do { text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file)) } catch {}
                found = Rule::Rule.Sweep.Embedded.imports(test: text)
            }
            return found
        }
    }

    extension Rule.Application.Sweep.Package.Run {

        mutating func say(
            _ name: Swift.String,
            _ state: Sweep::Sweep.State,
            _ detail: Swift.String,
            since started: Swift.ContinuousClock.Instant? = nil,
            proof: Rule::Rule.Sweep.Proof? = nil,
            testSeconds: Swift.Int? = nil,
            kind: Sweep::Sweep.Attempt.Kind? = nil,
            tests: [Swift.String]? = nil
        ) {
            if let kind = kind ?? (state == .green ? .passed : nil) {
                attempts.append(.init(kind: kind, detail: kind == .passed ? "" : Swift.String(detail.prefix(300)), tests: tests))
            }
            let seconds = started.map { Swift.Int((Swift.ContinuousClock.now - $0).components.seconds) }
            for platform in platforms {
                let result = Sweep::Sweep.Result(
                    name: name,
                    owner: heads[name]?.owner ?? Rule.organization,
                    sha: heads[name].flatMap { Git.Object.ID(rawValue: $0.sha) },
                    state: state,
                    detail: detail,
                    part: plan.id,
                    platform: platform,
                    testing: testSeconds.map { Cardinal(UInt(clamping: $0)) },
                    seconds: seconds.map { Cardinal(UInt(clamping: $0)) },
                    measurement: measuring?.measurement(
                        of: name,
                        check: check(on: platform),
                        roots: ["\(work)/fleet/\(name)", "\(work)/fleet/\(name)/Tests"],
                        checkouts: "\(scratch)/checkouts"
                    ),
                    attempts: attempts.isEmpty ? nil : attempts
                ).proved(by: proof).naming(unpassed)
                results.append(result)
                print("\(result.state) \(name) \(devices.count > 1 ? "\(platform) " : "")\(result.detail.prefix(200))")
            }
        }

        mutating func go() async throws(Rule::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let logs = "\(work)/logs"
            let fleet = "\(work)/fleet"
            try Rule.Application.Compose.make(logs)
            try Rule.Application.Compose.make(fleet)
            let version = try await tool.swift(["--version"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/swift.txt")
            let measuring = Rule.Application.Sweep.Measuring(graph: graph, version: version.text, machine: command.image)
            self.measuring = measuring
            let toolchain = Sweep::Sweep.Toolchain(part: plan.id, swift: measuring.compiler, image: command.image)
            for folder in try folders() { try Rule.Application.Compose.write(toolchain.json.serialize() + "\n", at: "\(folder.path)/toolchain-\(plan.id).json") }
            if command.platform == "embedded" {
                let target = try await tool.swift(["-print-target-info"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/target.json")
                var info: JSON = .null
                do { info = try JSON.parse(Swift.String(target.text.drop { $0 != "{" })) } catch {}
                linking = Rule::Rule.Sweep.Embedded.linking(info: info) { path in
                    var found = false
                    do { found = File.System.Stat.exists(at: try Rule.Application.Compose.path(path)) } catch {}
                    return found
                }
            }
            let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
            var unfetched = Swift.Dictionary(failed.map { ($0.name, $0.error) }, uniquingKeysWith: { first, _ in first })
            for name in plan.members where unfetched[name] == nil {
                do throws(Rule::Rule.Error) {
                    try Rule.Application.Sweep.Form.apply(to: "\(fleet)/\(name)")
                } catch {
                    unfetched[name] = "\(error)"
                }
            }
            let fetched = plan.members.filter { unfetched[$0] == nil }
            self.mirrors = Self.mirrors(fetched.map { "\(heads[$0]?.owner ?? Rule.organization)/\($0)" }, in: fleet).serialize()
            try Rule.Application.Compose.write(mirrors + "\n", at: "\(work)/mirrors.json")
            tool.mirrors = try Rule.Application.Compose.path("\(work)/mirrors.json")
            do throws(Rule::Rule.Error) {
                try await measure(fleet: fleet, logs: logs, unfetched: unfetched)
            } catch {
                for name in plan.tested where !results.contains(where: { $0.name == name }) {
                    say(name, .notrun, "the group stopped: \(error)")
                }
                try record(since: started)
                throw error
            }
            try record(since: started)
        }

        mutating func measure(fleet: Swift.String, logs: Swift.String, unfetched: [Swift.String: Swift.String]) async throws(Rule::Rule.Error) {
            for name in plan.tested {
                let t0 = Swift.ContinuousClock.now
                attempts = []
                if t0 >= end {
                    say(name, .notrun, "the part's time ran out before this package")
                    continue
                }
                if !devices.isEmpty, try reuse(name) { continue }
                if let error = unfetched[name] {
                    attempts = Rule.Application.Sweep.unfetched(error)
                    say(name, .notrun, "its checkout could not be fetched: \(error)")
                    continue
                }
                repeat { try await once(name, fleet: fleet, logs: logs, since: t0) } while again(name)
            }
        }

        mutating func once(_ name: Swift.String, fleet: Swift.String, logs: Swift.String, since t0: Swift.ContinuousClock.Instant) async throws(Rule::Rule.Error) {
            unpassed = []
            guard var green = try await measure(name, root: "\(fleet)/\(name)", logs: logs, since: t0) else { return }
            if ["windows", Rule::Rule.Sweep.defaults].contains(command.platform),
                File.System.Stat.exists(at: try Rule.Application.Compose.path("\(fleet)/\(name)/Tests/Package.swift"))
            {
                guard let nested = try await measure(name, root: "\(fleet)/\(name)/Tests", logs: logs, since: t0) else { return }
                green.detail = [green.detail, nested.detail].filter { !$0.isEmpty }.joined(separator: "; ")
                green.proof = if let first = green.proof, let second = nested.proof { first + second } else { nil }
            }
            say(name, .green, green.detail, since: t0, proof: green.proof, testSeconds: green.seconds)
        }

        mutating func again(_ name: Swift.String) -> Swift.Bool {
            guard let last = results.last, last.name == name, last.state == .notrun,
                (1..<Rule::Rule.Sweep.Outage.most).contains(Rule::Rule.Sweep.Outage.trailing(attempts)),
                Swift.ContinuousClock.now.advanced(by: .seconds(60)) < end
            else { return false }
            print("\(name) failed by the machine or the network, not by the package; it runs again")
            results.removeLast(platforms.count)
            return true
        }

        func check(on platform: Swift.String) -> Swift.String {
            Rule.Application.Sweep.Measuring.check(.package, [platform] + command.flags)
        }

        func shard() throws(Rule::Rule.Error) -> Rule.Application.Sweep.Listing.Shard? {
            guard let measuring else { return nil }
            return try .init(in: work, id: plan.id, measuring: measuring, kinds: platforms)
        }

        mutating func reuse(_ name: Swift.String) throws(Rule::Rule.Error) -> Swift.Bool {
            guard let head = heads[name], let shard = try shard() else { return false }
            var kept: [Sweep::Sweep.Result] = []
            for platform in platforms {
                guard let result = try shard.result(of: name, owner: head.owner, platform: platform, check: check(on: platform)) else { return false }
                kept.append(result)
            }
            for (platform, result) in zip(platforms, kept) {
                try shard.keep(result, platform: platform, check: check(on: platform))
                var result = result
                result.reuse(at: try head.commit(of: name), in: plan.id)
                results.append(result)
                print("\(result.state) \(name) \(platform) \(result.detail)")
            }
            return true
        }

        func folders() throws(Rule::Rule.Error) -> [(path: Swift.String, platform: Swift.String)] {
            guard devices.count > 1 else { return [(work, command.platform)] }
            let names = command.platform.split(separator: ",").map(Swift.String.init)
            for name in names { try Rule.Application.Compose.make("\(work)/\(name)") }
            return names.map { ("\(work)/\($0)", $0) }
        }

        func record(since started: Swift.ContinuousClock.Instant) throws(Rule::Rule.Error) {
            Rule.Application.Sweep.remove(scratch)
            if let shard = try shard() {
                for result in results where result.origin == nil {
                    let platform = result.platform ?? command.platform
                    try shard.keep(result, platform: platform, check: check(on: platform))
                }
            }
            let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
            let timing = Sweep::Sweep.Timing(part: plan.id, seconds: Cardinal(UInt(clamping: seconds))).json.serialize() + "\n"
            let measured = Swift.Dictionary(grouping: results) { $0.platform }
            for folder in try folders() {
                let lines = (measured[folder.platform] ?? []).map { $0.json.serialize() + "\n" }.joined()
                for suffix in ["", "-\(plan.id)"] {
                    try Rule.Application.Compose.write(timing, at: "\(folder.path)/timing\(suffix).json")
                    try Rule.Application.Compose.write(lines, at: "\(folder.path)/results\(suffix).jsonl")
                }
            }
            var counts: [Swift.String: Swift.Int] = [:]
            for result in results { counts[result.state.rawValue, default: 0] += 1 }
            print("results: \(counts.keys.sorted().map { "\($0) \(counts[$0] ?? 0)" }.joined(separator: ", "))")
        }
    }
#endif
