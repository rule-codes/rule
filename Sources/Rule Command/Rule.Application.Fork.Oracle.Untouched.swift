#if Command
    import File_System
    import Product_Macro
    import Rule
    import Rule_Fork
    import Rule_Sweep

    extension Rule.Application.Fork.Oracle {
        @Memberwise
        struct Untouched: Sendable {
            let upstream: Swift.String
            let version: Swift.String
            let checkout: Swift.String
            let targets: [Swift.String]
            let folders: Swift.Set<Swift.String>
            let directory: Swift.String
            let logs: Swift.String
            var isLaid: Swift.Bool = false
            var isStopped: Swift.Bool = false
            var aside: [Swift.String]? = nil
            var wholes: [Whole] = []
        }
    }

    extension Rule.Application.Fork.Oracle.Untouched {
        typealias Oracle = Rule.Application.Fork.Oracle

        private mutating func lay() async throws(Rule::Rule.Error) {
            guard !isLaid else { return }
            let (upstream, version, directory) = (upstream, version, directory)
            let isBare = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                try Oracle.lay(upstream, at: version, to: directory).isEmpty
            }
            if isBare { try await Oracle.adopt(targets, of: checkout, into: directory) }
            isLaid = true
        }

        mutating func uncompiled() async throws(Rule::Rule.Error) -> Swift.String? {
            try await lay()
            let reason = try await Rule.Application.Fork.uncompiled(directory, log: "\(logs)/original.log")
            if reason != nil { isStopped = true }
            return reason
        }

        mutating func uncompiledTests() async -> [Swift.String]? {
            if isStopped { return nil }
            if let aside { return aside }
            do throws(Rule::Rule.Error) {
                try await lay()
                let built = try await Oracle.compile(
                    File.Directory(try Rule.Application.Compose.path(directory)),
                    at: directory,
                    roots: [directory: ""],
                    tests: folders,
                    replacements: checkout,
                    log: "\(logs)/original-build"
                )
                aside = built.aside.map(\.file)
            } catch {
                stop(error)
            }
            return aside
        }

        mutating func failing() async -> Swift.Set<Swift.String> {
            guard await uncompiledTests() != nil else { return [] }
            do throws(Rule::Rule.Error) {
                let tested = try await Oracle.Tested(
                    in: File.Directory(try Rule.Application.Compose.path(directory)),
                    report: "\(logs)/original-1.xml",
                    logs: "\(logs)/original-"
                )
                wholes = [tested.whole]
                return Swift.Set(tested.failures.map { "\($0.suite).\($0.name)" })
            } catch {
                stop(error)
                return []
            }
        }

        mutating func whole(_ number: Swift.Int) async -> Oracle.Whole? {
            guard await uncompiledTests() != nil else { return nil }
            if number <= wholes.count { return wholes[number - 1] }
            do throws(Rule::Rule.Error) {
                let whole = try await Oracle.Whole(
                    in: File.Directory(try Rule.Application.Compose.path(directory)),
                    report: "\(logs)/original-\(number).xml",
                    log: "\(logs)/original-\(number).log"
                )
                wholes.append(whole)
                return whole
            } catch {
                stop(error)
                return nil
            }
        }

        private mutating func stop(_ error: Rule::Rule.Error) {
            print("the original's tests do not run on \(Rule.Application.Compose.platformName), so the fork is judged without them: \(error)")
            isStopped = true
        }
    }
#endif
