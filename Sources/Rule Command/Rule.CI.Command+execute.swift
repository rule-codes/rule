import Byte
import Console
import File_System
import Process
public import Rule_CI_Model
public import Rule_Model

import struct Swift.String

extension Rule.CI.Command {
    public static func execute(_ arguments: [Swift.String]) async {
        do throws(Error) {
            try await run(arguments)
        } catch {
            Console.Output.error("rule codes ci: \(error.message)")
            terminate(2)
        }
    }

    private static func run(_ arguments: [Swift.String]) async throws(Error) {
        if let first = arguments.first, let verb = Verb(rawValue: first) {
            await run(verb, Array(arguments.dropFirst()))
            return
        }
        let action: Gitignore.Action
        do throws(Gitignore.Error) {
            action = try Gitignore.parse(arguments)
        } catch {
            throw .command(error)
        }
        switch action {
        case .render(let canon, let target):
            guard let canon = text(atPath: canon) else { throw .unreadable(canon) }
            let existing = target.flatMap(text(atPath:))
            let rendered: Swift.String
            do throws(Gitignore.Error) {
                rendered = try Gitignore.render(canon: canon, target: existing)
            } catch {
                throw .command(error)
            }
            print(rendered, terminator: "")
        }
    }

    public static func terminate(_ status: Swift.Int32) -> Never {
        Process.Exit.normal(status)
    }

    static func value(_ flag: Swift.String, in arguments: [Swift.String]) -> Swift.String {
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count
        else { return "" }
        return arguments[index + 1]
    }

    static func refuse(_ message: Swift.String) -> Never {
        Console.Output.error("rule codes ci: \(message)")
        terminate(1)
    }

    static func run(_ verb: Verb, _ rest: [Swift.String]) async {
        switch verb {
        case .packageCommand: package(rest)
        case .source: await source(rest)
        }
    }

    /// The verbs beside the `.gitignore` generator. Each maps arguments
    /// onto an owner and prints its result; the decisions are the owners',
    /// and the exit status is the verdict.
    enum Verb: Swift.String {
        case packageCommand = "package"
        case source
    }

    /// The bytes of the file at `path`, or `nil` when the path is
    /// invalid, missing, or unreadable.
    static func contents(atPath path: Swift.String) -> [Byte]? {
        let filePath: File.Path
        do { filePath = try File.Path(path) } catch { return nil }
        do throws(Either<File.System.Read.Full.Error, Never>) {
            return try File(filePath).read.full { view in
                var storage = [Byte]()
                storage.reserveCapacity(view.count)
                for index in view.indices {
                    storage.append(view[index])
                }
                return storage
            }
        } catch {
            return nil
        }
    }

    /// The UTF-8 text of the file at `path`, or `nil` when unreadable.
    static func text(atPath path: Swift.String) -> Swift.String? {
        contents(atPath: path).map { Swift.String(decoding: $0, as: Swift.UTF8.self) }
    }
}
