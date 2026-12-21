import Async_Fanout
import File_System
import Git
import Package_Manager
import Package_Manager_Model
import Rule
import Rule_Composition

extension Rule.Application.Tag {
    struct Release: Swift.Sendable, Swift.Equatable {
        var version: Swift.String
        var organization: Swift.String
    }
}

extension Rule.Application.Tag.Release {
    init(_ version: Swift.String, organization: Swift.String = Rule.organization) throws(Rule::Rule.Error) {
        let core = version.prefix { $0 != "-" && $0 != "+" }.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = core.allSatisfy { !$0.isEmpty && $0.utf8.allSatisfy { $0 >= Swift.UInt8(ascii: "0") && $0 <= Swift.UInt8(ascii: "9") } }
        guard core.count == 3, numbers, !version.contains("\""), !version.contains("\\") else {
            throw .configuration("--version is a semantic version, such as 0.1.0, because a manifest names it; \"\(version)\" is none")
        }
        self.init(version: version, organization: organization)
    }

    var requirement: Swift.String {
        version.hasPrefix("0.") ? ".upToNextMinor(from: \"\(version)\")" : "from: \"\(version)\""
    }

    func manifest(_ text: Swift.String) -> Swift.String {
        let bytes = Swift.Array(text.utf8)
        let call = Swift.Array(".package(".utf8)
        var output: [Swift.UInt8] = []
        output.reserveCapacity(bytes.count)
        var index = 0
        while index < bytes.count {
            guard Self.has(call, in: bytes, at: index) else {
                output.append(bytes[index])
                index += 1
                continue
            }
            let end = Self.end(ofCallAt: index + call.count, in: bytes)
            output += dependency(Swift.Array(bytes[index..<end]))
            index = end
        }
        return Swift.String(decoding: output, as: Swift.UTF8.self)
    }

    private func dependency(_ call: [Swift.UInt8]) -> [Swift.UInt8] {
        let text = Swift.String(decoding: call, as: Swift.UTF8.self)
        guard !Rule::Rule.Composition.repositories(of: organization, namedIn: text).isEmpty else { return call }
        let label = Swift.Array("branch:".utf8)
        var index = 0
        while index < call.count {
            if call[index] == Swift.UInt8(ascii: "\"") {
                index = Self.end(ofStringAt: index + 1, in: call)
                continue
            }
            guard Self.has(label, in: call, at: index) else {
                index += 1
                continue
            }
            var value = index + label.count
            while value < call.count, call[value] == Swift.UInt8(ascii: " ") || call[value] == Swift.UInt8(ascii: "\n") || call[value] == Swift.UInt8(ascii: "\t") {
                value += 1
            }
            guard value < call.count, call[value] == Swift.UInt8(ascii: "\"") else { return call }
            let end = Self.end(ofStringAt: value + 1, in: call)
            return Swift.Array(call[..<index]) + Swift.Array(requirement.utf8) + Swift.Array(call[end...])
        }
        return call
    }

    private static func has(_ word: [Swift.UInt8], in bytes: [Swift.UInt8], at index: Swift.Int) -> Swift.Bool {
        index + word.count <= bytes.count && Swift.Array(bytes[index..<(index + word.count)]) == word
    }

    private static func end(ofStringAt start: Swift.Int, in bytes: [Swift.UInt8]) -> Swift.Int {
        var index = start
        while index < bytes.count {
            if bytes[index] == Swift.UInt8(ascii: "\\") {
                index += 2
                continue
            }
            if bytes[index] == Swift.UInt8(ascii: "\"") { return index + 1 }
            index += 1
        }
        return bytes.count
    }

    private static func end(ofCallAt start: Swift.Int, in bytes: [Swift.UInt8]) -> Swift.Int {
        var depth = 1
        var index = start
        while index < bytes.count {
            switch bytes[index] {
            case Swift.UInt8(ascii: "\""):
                index = end(ofStringAt: index + 1, in: bytes)
                continue

            case Swift.UInt8(ascii: "("):
                depth += 1

            case Swift.UInt8(ascii: ")"):
                depth -= 1
                if depth == 0 { return index + 1 }

            default:
                break
            }
            index += 1
        }
        return bytes.count
    }
}

extension Rule.Application.Tag.Release {
    func changed(_ entries: [Swift.String], in checkout: Swift.String) throws(Rule::Rule.Error) -> [(file: Swift.String, text: Swift.String)] {
        var changed: [(file: Swift.String, text: Swift.String)] = []
        for file in entries {
            let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(file)"))
            let versioned = manifest(text)
            if versioned != text { changed.append((file, versioned)) }
        }
        return changed
    }

    func check(
        _ rows: [Rule::Rule.Composition.Member],
        in fleet: Swift.String,
        into directory: Swift.String
    ) async throws(Rule::Rule.Error) -> [Swift.String: [Swift.String]] {
        Rule.Application.Sweep.remove(directory)
        try Rule.Application.Compose.make(directory)
        let found: [Swift.Result<[Swift.String], Rule::Rule.Error>] = await Async.Fanout().map(rows) { row in
            do throws(Rule::Rule.Error) {
                return .success(
                    try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                        try check(row, in: "\(fleet)/\(row.name)", into: "\(directory)/\(row.name)")
                    }
                )
            } catch {
                return .failure(error)
            }
        }
        var reasons: [Swift.String: [Swift.String]] = [:]
        for (row, result) in zip(rows, found) {
            switch result {
            case .success(let found): reasons["\(row.name)"] = found
            case .failure(let error): throw error
            }
        }
        return reasons
    }

    private func check(
        _ row: Rule::Rule.Composition.Member,
        in checkout: Swift.String,
        into directory: Swift.String
    ) throws(Rule::Rule.Error) -> [Swift.String] {
        try Rule.Application.Compose.make(directory)
        for file in row.manifests {
            let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(file)"))
            try Rule.Application.Compose.write(manifest(text), at: "\(directory)/\(file)")
        }
        let target = File.Directory(try Rule.Application.Compose.path(directory))
        let evaluation: Package.Manifest.Evaluation
        do throws(Package.Manager.Error) {
            evaluation = try Package.Manager().evaluation(at: target)
        } catch {
            return ["SwiftPM cannot read its manifest with the versions: \(error)"]
        }
        return Self.unversioned(evaluation, organization: organization).map {
            "its manifest names \($0) by branch or revision also after the versions were written"
        }
    }

    static func unversioned(_ evaluation: Package.Manifest.Evaluation, organization: Swift.String) -> [Swift.String] {
        var names: Swift.Set<Swift.String> = []
        for dependency in evaluation.dependencies {
            guard case .sourceControl(_, .remote(let address), let requirement) = dependency.source else { continue }
            switch requirement {
            case .branch, .revision:
                names.formUnion(Rule::Rule.Composition.repositories(of: organization, namedIn: "\"\(address)\""))

            default:
                break
            }
        }
        return names.sorted()
    }

    func push(
        _ pin: Rule.Application.Tag.Pin,
        as reference: Git.Ref.Name,
        in fleet: Swift.String,
        entries: [Swift.String]
    ) async throws(Rule::Rule.Error) -> Swift.String {
        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            guard var object = Git.Object.ID(rawValue: pin.sha) else { throw .repository("\(pin.sha) is not a commit") }
            let checkout = "\(fleet)/\(pin.name)"
            let changed = try changed(entries, in: checkout)
            for manifest in changed { try Rule.Application.Compose.write(manifest.text, at: "\(checkout)/\(manifest.file)") }
            let directory = try Rule.Application.Compose.path(checkout)
            do throws(Git.Client.Error) {
                let client = Git.Client()
                if !changed.isEmpty {
                    try client.add(changed.map(\.file), at: directory)
                    object = try client.commit(message: "Name version \(version) of each \(organization) dependency", at: directory)
                }
                try client.push(object, to: "https://github.com/\(organization)/\(pin.name)", as: reference, at: directory)
            } catch {
                throw .repository("\(error)")
            }
            return object.description
        }
    }
}
