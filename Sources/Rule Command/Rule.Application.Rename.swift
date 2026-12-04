import Byte
public import Command
import Console
import Either
import File_System
import Git
public import Rule_Model
import Rule_Rename
import Process

extension Rule.Application {
    /// `rule codes rename` — a lower package's renames, applied to the checkouts of the packages that use it.
    /// `Rule.Rename` says what is renamed and what is refused.
    public struct Rename: Sendable, Command::Command.`Protocol` {
        public var directories: [Swift.String]
        public var logs: [Swift.String]
        public var map: Swift.String?

        public init(directories: [Swift.String] = [], logs: [Swift.String] = [], map: Swift.String? = nil) {
            self.directories = directories
            self.logs = logs
            self.map = map
        }
    }
}

extension Rule.Application.Rename {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "rename",
            abstract: "Apply a lower package's renames to the checkouts that use it.",
            discussion: """
                Each argument is a checkout's directory; only the Swift files Git tracks in it are written. \
                --log names a file with a build's output (repeat it): every warning "'<old>' is deprecated: \
                renamed to '<new>'" and every error "'<old>' has been renamed to '<new>'" whose file is in one of \
                the directories is applied at its line and column, so build the users against the lower package \
                with its old names kept as forwarders marked @available(*, deprecated, renamed:). A call is \
                relabelled when it writes one argument for each label of the new name; any other site is refused, \
                printed and left as it is. A forwarder whose arguments change is marked \
                @available(*, deprecated, message: "rewrite: <text>"): each use, from its name to the end of its \
                call, becomes the text, with $0, $1 and so on replaced by the arguments as the use writes them. --map names a file of renames no forwarder carries, one a line: \
                "product: <old> => <new>" renames a product dependency in each Package.swift (a removed product \
                maps to the one that replaces it), "module: <old> => <new>" renames a module where a source \
                imports it, selects with it (Old::Name) or qualifies with it. "trait: <package> <old> => <new>" renames a trait \
                in each dependency on the package of that identity. It writes the files and builds \
                nothing. The exit status is 0 when every site was applied, 1 when one was refused, 2 when a file \
                could not be read or written.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option<Self, Swift.String>.Many(
                \.logs,
                name: .long(.literal("log")),
                placeholder: "file",
                help: .init(abstract: "A file with a build's output, whose renamed warnings are applied. Repeat it.")
            )
            Command::Command.Option(
                \.map,
                name: .long(.literal("map")),
                placeholder: "file",
                help: .init(abstract: "A file of product and module renames, one `<kind>: <old> => <new>` a line.")
            )
            Command::Command.Positional<Self, Swift.String>.Many(
                \.directories,
                name: "directories",
                placeholder: "directory",
                arity: .atLeast(1),
                help: .init(abstract: "A checkout of a package that uses the renamed one.")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule_Model::Rule.Error) {
            code = try outcome()
        } catch {
            Console.Output.error("rule codes rename: \(error)\n")
            code = 2
        }
        Process.Exit.normal(code)
    }

    private func outcome() throws(Rule_Model::Rule.Error) -> Swift.Int32 {
        var sites: [Swift.String: [Rule_Model::Rule.Rename.Site]] = [:]
        for log in logs {
            for site in Rule_Model::Rule.Rename.Site.all(in: try Self.text(at: try Self.resolved(log))) {
                guard let path = try? Self.resolved(site.path) else { continue }
                sites["\(path)", default: []].append(site)
            }
        }
        let map = try map.map { name throws(Rule_Model::Rule.Error) in
            try Rule_Model::Rule.Rename.Map(parsing: try Self.text(at: try Self.resolved(name)))
        }
        var applied = 0
        var refused = 0
        var written = 0
        for directory in directories {
            let root = try Self.resolved(directory)
            for relative in try Self.tracked(in: root) {
                let path = "\(root)/\(relative)"
                let own = sites[path] ?? []
                guard !own.isEmpty || map != nil else { continue }
                let before = try Self.text(at: try Self.path(path))
                let outcome = Rule_Model::Rule.Rename.apply(own, to: before)
                var after = outcome.text
                if let map {
                    after = relative == "Package.swift" || relative.hasSuffix("/Package.swift") ? map.manifest(after) : map.source(after)
                }
                for site in outcome.applied { print("renamed \(path):\(site.line):\(site.column): \(site.old) -> \(site.new)") }
                for refusal in outcome.refused {
                    print("refused \(path):\(refusal.site.line):\(refusal.site.column): \(refusal.site.old) -> \(refusal.site.new): \(refusal.reason)")
                }
                applied += outcome.applied.count
                refused += outcome.refused.count
                guard after != before else { continue }
                try Self.write(after, to: try Self.path(path))
                written += 1
            }
        }
        print("rule codes rename: \(applied) sites renamed, \(refused) refused, \(written) files written")
        return refused == 0 ? 0 : 1
    }

    /// The Swift files Git tracks in a checkout, relative to it.
    private static func tracked(in root: File.Path) throws(Rule_Model::Rule.Error) -> [Swift.String] {
        do throws(Git.Client.Error) {
            return try Git.Client().paths(at: root).filter { $0.hasSuffix(".swift") }
        } catch {
            throw .repository("cannot list the files of \(root): \(error)")
        }
    }

    private static func resolved(_ name: Swift.String) throws(Rule_Model::Rule.Error) -> File.Path {
        let path = try Self.path(name)
        do throws(File.System.Canonical.Error) {
            return try File.System.Canonical.resolve(path)
        } catch {
            throw .filesystem("cannot resolve \(name): \(error)")
        }
    }

    private static func path(_ name: Swift.String) throws(Rule_Model::Rule.Error) -> File.Path {
        do throws(File.Path.Error) {
            return try File.Path(name)
        } catch {
            throw .filesystem("\(name) is not a path: \(error)")
        }
    }

    private static func text(at path: File.Path) throws(Rule_Model::Rule.Error) -> Swift.String {
        do throws(Either<File.System.Read.Full.Error, Never>) {
            return try File(path).read.full { view in
                var storage: [Swift.UInt8] = []
                storage.reserveCapacity(view.count)
                for index in view.indices { storage.append(Swift.UInt8(bitPattern: view[index])) }
                return Swift.String(decoding: storage, as: Swift.UTF8.self)
            }
        } catch {
            throw .filesystem("cannot read \(path): \(error)")
        }
    }

    private static func write(_ text: Swift.String, to path: File.Path) throws(Rule_Model::Rule.Error) {
        do throws(File.System.Write.Atomic.Error) {
            try File(path).write.atomic(contentsOf: Swift.Array(text.utf8).map(Byte.init(bitPattern:)))
        } catch {
            throw .filesystem("cannot write \(path): \(error)")
        }
    }
}
