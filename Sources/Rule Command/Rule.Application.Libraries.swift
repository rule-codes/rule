package import Command
import Console
import Process
package import Rule
import Rule_Composition

extension Rule.Application {
    package struct Libraries: Sendable, Command::Command.`Protocol` {
        package var manifests: [Swift.String]

        package init(manifests: [Swift.String] = []) {
            self.manifests = manifests
        }
    }
}

extension Rule.Application.Libraries {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "libraries",
            abstract: "Install the apt packages that the manifests' system libraries need on a Linux runner.",
            discussion: """
                Each .linkedLibrary("name") of a manifest is mapped to its apt development package, and each \
                .apt(["package"]) provider that the map knows is kept. A package that is missing is installed; the \
                packages the graph needs are printed on standard output, space separated. A library with no mapping \
                and a provider the map does not know give a warning. It does nothing where there is no apt-get.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Positional<Self, Swift.String>.Many(
                \.manifests,
                name: "manifests",
                placeholder: "Package.swift",
                arity: .atLeast(0),
                help: .init(abstract: "The manifests of the package graph, the dependencies' included.")
            )
        }
    }

    package static func package(of library: Swift.String) -> Swift.String? {
        switch library {
        case "uuid": "uuid-dev"
        case "uring": "liburing-dev"
        case "z": "zlib1g-dev"
        case "ssl", "crypto": "libssl-dev"
        case "curl": "libcurl4-openssl-dev"
        case "sqlite3": "libsqlite3-dev"
        case "xml2": "libxml2-dev"
        case "c", "dl", "m", "pthread", "rt", "util", "resolv": ""
        default: nil
        }
    }

    package static let known: Set<Swift.String> = [
        "uuid-dev", "liburing-dev", "zlib1g-dev", "libssl-dev", "libcurl4-openssl-dev", "libsqlite3-dev", "libxml2-dev",
    ]

    package struct Need: Sendable, Equatable {
        package var packages: [Swift.String] = []
        package var unmapped: [Swift.String] = []
        package var unknown: [Swift.String] = []

        package init(packages: [Swift.String] = [], unmapped: [Swift.String] = [], unknown: [Swift.String] = []) {
            self.packages = packages
            self.unmapped = unmapped
            self.unknown = unknown
        }
    }

    static func spans(in text: Swift.String, from opening: Swift.String, to closing: Swift.Character) -> [Swift.String] {
        var spans: [Swift.String] = []
        var rest = Swift.Substring(text)
        while let range = rest.firstRange(of: opening) {
            rest = rest[range.upperBound...]
            guard let end = rest.firstIndex(of: closing) else { break }
            spans.append(Swift.String(rest[rest.startIndex..<end]))
            rest = rest[end...]
        }
        return spans
    }

    static func quoted(_ list: Swift.String) -> [Swift.String] {
        list.split(separator: "\"", omittingEmptySubsequences: false).enumerated().compactMap { index, part in
            index % 2 == 1 ? Swift.String(part) : nil
        }
    }

    package static func need(manifests: [Swift.String]) -> Need {
        var packages: Set<Swift.String> = []
        var unmapped: Set<Swift.String> = []
        var unknown: Set<Swift.String> = []
        for text in manifests {
            for library in spans(in: text, from: ".linkedLibrary(\"", to: "\"") {
                guard let package = package(of: library) else {
                    unmapped.insert(library)
                    continue
                }
                if !package.isEmpty { packages.insert(package) }
            }
            for list in spans(in: text, from: ".apt([", to: "]") {
                for name in quoted(list) where !name.isEmpty {
                    if known.contains(name) { packages.insert(name) } else { unknown.insert(name) }
                }
            }
        }
        return Need(packages: packages.sorted(), unmapped: unmapped.sorted(), unknown: unknown.sorted())
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule::Rule.Error) {
            guard await Self.hasApt() else {
                Console.Output.error("no apt-get (non-Debian runner): skipping system-dependency derivation\n")
                Process.Exit.normal(0)
            }
            var texts: [Swift.String] = []
            for manifest in manifests {
                texts.append(try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(manifest)))
            }
            let need = Self.need(manifests: texts)
            for library in need.unmapped {
                Console.Output.error("::warning::No apt mapping for linked library '\(library)'. If its header is needed at compile time, add it to Rule.Application.Libraries.package(of:).\n")
            }
            for name in need.unknown {
                Console.Output.error("::warning::Apt provider '\(name)' is not in Rule.Application.Libraries.known. If it is needed at compile time, add it.\n")
            }
            var missing: [Swift.String] = []
            for name in need.packages where try await Self.run(["dpkg", "-s", name]) != 0 { missing.append(name) }
            if !missing.isEmpty {
                Console.Output.error("Installing system dev-packages: \(missing.joined(separator: " "))\n")
                var updated = false
                for attempt in 1...3 where !updated {
                    updated = try await Self.run(["apt-get", "update", "-qq"]) == 0
                    if !updated, attempt < 3 { _ = try await Self.run(["sleep", "20"]) }
                }
                guard updated else { throw .process("apt-get update failed three times") }
                guard try await Self.run(["apt-get", "install", "-qq", "-y"] + missing) == 0 else {
                    throw .process("apt-get install failed for \(missing.joined(separator: " "))")
                }
            }
            print(need.packages.joined(separator: " "))
            code = 0
        } catch {
            Console.Output.error("rule codes libraries: \(error)\n")
            code = 1
        }
        Process.Exit.normal(code)
    }

    static func hasApt() async -> Swift.Bool {
        do throws(Rule::Rule.Error) { return try await run(["sh", "-c", "command -v apt-get"]) == 0 } catch { return false }
    }

    static func run(_ program: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.Int32 {
        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            do throws(Process.Error) {
                let output = try Process.Spawn.run(.init(executable: "/bin/sh", arguments: ["-c", "exec \"$@\" >&2", "sh"] + program))
                if case .exited(let value) = output.status { return value }
                return 1
            } catch {
                throw .process("cannot run \(program.prefix(2).joined(separator: " ")): \(error)")
            }
        }
    }
}
