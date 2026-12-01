import File_System
public import Institute_Model
import Package_Manager

extension Institute {
    /// One package over many checkouts, so that one `swift build` builds all of them and one `swift test` runs all
    /// of their tests.
    ///
    /// SwiftPM builds and runs the test targets of the root package only, and it gives every target of a package
    /// that package's name, which decides what `package` and `@retroactive` mean. So each member stays a package of
    /// its own: a directory named after it that holds links to the checkout's files and the checkout's manifest
    /// with an addition at its end. The addition names the other members by path, turns every test target into a
    /// library target, and adds two products: the member's sources and its tests. The root package depends on
    /// every member by path and holds one target over all the sources and one test target for each member, named
    /// after it, so that a failing test run names its package.
    public struct Composition: Swift.Sendable {
        /// The members, in the order of their names.
        public let members: [Member]
        public let traits: Traits

        /// - Throws: `.configuration` when two members have one name, or two members declare a target of one name
        ///   that is not a test target: SwiftPM allows one module of a name in a graph.
        public init(_ members: [Member], traits: Traits = .declared) throws(Institute.Error) {
            let ordered = members.sorted { "\($0.name)" < "\($1.name)" }
            var owners: [Target.Name: Package.Name] = [:]
            var conflicts: [Swift.String] = []
            for (index, member) in ordered.enumerated() {
                if index > 0, ordered[index - 1].name == member.name {
                    conflicts.append(
                        "two checkouts are named \(member.name): \(ordered[index - 1].checkout.path) and \(member.checkout.path)"
                    )
                    continue
                }
                for target in member.manifest.targets where target.kind != .test {
                    if let owner = owners[target.name] {
                        conflicts.append("\(owner) and \(member.name) both declare the target \"\(target.name)\"")
                    } else {
                        owners[target.name] = member.name
                    }
                }
            }
            guard conflicts.isEmpty else {
                throw .configuration(conflicts.joined(separator: "\n"))
            }
            self.members = ordered
            self.traits = traits
        }
    }
}

extension Institute.Composition {
    /// A line of every file the composition writes. A directory whose `Package.swift` lacks it is not a
    /// composition, and is not written over.
    public static let mark = "// Written by `rule codes compose`. Do not edit: the next run writes it again."

    /// The directory of the composition that holds one package for each member.
    public static let packages = "packages"

    /// The directory of a member's package that holds the links to the macro targets its tests import.
    public static let testable = ".compose"

    /// The name of the root package's target that depends on every member's sources.
    public static let sources = "Composed Sources"
}
