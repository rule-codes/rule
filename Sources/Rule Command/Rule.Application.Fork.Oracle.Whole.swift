#if Command
    import File_System
    import Process
    import Product_Macro
    import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork.Oracle {
        @Memberwise
        struct Whole: Sendable {
            let status: Process.Status
            let text: Swift.String
            let reports: [Swift.String]
            var hang: Rule::Rule.Fork.Oracle.Hang? = nil
            var hung: [Swift.String] = []
        }
    }

    extension Rule.Application.Fork.Oracle.Whole {
        var spread: Swift.Set<Swift.String> { Rule::Rule.Composition.Log.unmeasured(in: text) }

        init(
            in directory: File.Directory,
            report: Swift.String,
            log: Swift.String,
            filters: [Swift.String] = [],
            silence: Swift.Int,
            timeout: Swift.Int = 3600
        ) async throws(Rule::Rule.Error) {
            let first = try await Self.run(
                ["--parallel"] + filters,
                in: directory,
                report: report,
                log: log,
                silence: silence,
                timeout: timeout
            )
            let testing = first.hang.map { $0.tests.filter { $0.hasSuffix(")") } } ?? []
            guard filters.isEmpty, !testing.isEmpty else {
                self = first
                return
            }
            print("rule codes fork oracle: the Swift Testing half hung, so it runs once more one test at a time")
            let name = report.hasSuffix(".xml") ? Swift.String(report.dropLast(4)) : report
            let serial = try await Self.run(
                ["--disable-xctest", "--no-parallel"],
                in: directory,
                report: "\(name)-serial.xml",
                log: "\(log)-serial",
                silence: silence,
                timeout: timeout
            )
            self.init(
                status: serial.status,
                text: first.text + serial.text,
                reports: first.reports + serial.reports,
                hang: serial.hang,
                hung: testing
            )
        }

        private static func run(
            _ arguments: [Swift.String],
            in directory: File.Directory,
            report: Swift.String,
            log: Swift.String,
            silence: Swift.Int,
            timeout: Swift.Int
        ) async throws(Rule::Rule.Error) -> Self {
            let log = try Self.absolute(log)
            let report = try Self.absolute(report)
            let events = "\(log).events"
            let running = Rule.Application.Compose.running(of: log)
            for stale in [events, running, report, report.replacing(".xml", with: "-swift-testing.xml")] {
                Rule.Application.Sweep.remove(stale)
            }
            let run = try await Rule.Application.Compose().swift(
                ["test", "--skip-build", "--xunit-output", report, "--event-stream-version", "0", "--event-stream-output-path", events]
                    + arguments,
                in: directory,
                log: log,
                timeout: .seconds(timeout),
                silence: .seconds(silence),
                watching: events
            )
            let limit = run.text.split(separator: "\n").last { line in
                line.hasPrefix(Rule.Application.Compose.silent) || line.hasPrefix(Rule.Application.Compose.expired)
            }
            var hang: Rule::Rule.Fork.Oracle.Hang?
            if let limit {
                let found = Rule::Rule.Fork.Oracle.Hang(
                    limit: Swift.String(limit.dropFirst("rule: ".count)),
                    events: Rule.Application.Fork.Surface.text(events) ?? "",
                    running: Rule.Application.Fork.Surface.text(running) ?? "",
                    log: run.text
                )
                print("rule codes fork oracle: \(found.message)")
                hang = found
            }
            let reports = Self.reports(at: report).filter { hang == nil || $0.contains("</testsuites>") }
            return .init(status: run.status, text: run.text, reports: reports, hang: hang)
        }

        private static func absolute(_ file: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            let slash = file.lastIndex(of: "/")
            let folder = try Rule.Application.Sweep.Part.absolute(slash.map { Swift.String(file[..<$0]) } ?? ".")
            return "\(folder)/\(slash.map { Swift.String(file[file.index(after: $0)...]) } ?? file)"
        }

        static func reports(at report: Swift.String) -> [Swift.String] {
            [report, report.replacing(".xml", with: "-swift-testing.xml")].compactMap(Rule.Application.Fork.Surface.text)
        }
    }
#endif
