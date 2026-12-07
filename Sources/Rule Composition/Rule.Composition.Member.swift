public import File_System
public import Package_Manager
public import Rule_Model

extension Rule.Composition {
    /// A package of the composition: a checkout and what its manifest declares.
    public struct Member: Swift.Sendable {
        /// The package's identity: the name of the repository, which a dependency's address ends with.
        public var name: Package.Name
        public var checkout: File.Directory
        /// The names of the files and directories directly in the checkout.
        public var entries: [Swift.String]
        public var manifest: Package.Manifest.Evaluation
        /// Whether the member's tests are part of the composition. One test target that does not compile stops
        /// every test of the composition, so a member's tests can be left out while the member stays.
        public var tested: Swift.Bool = true
        /// Whether the root package turns on the traits the member declares. One graph has one set of traits for
        /// each package, so a trait of one member can break another member that uses the same package.
        public var traited: Swift.Bool = true
        /// Whether the composition builds the member's executables. One executable that does not compile stops the
        /// whole build, so a member's executables can be left out while the member stays.
        public var launched: Swift.Bool = true

        public init(
            name: Package.Name,
            checkout: File.Directory,
            entries: [Swift.String],
            manifest: Package.Manifest.Evaluation
        ) {
            self.name = name
            self.checkout = checkout
            self.entries = entries
            self.manifest = manifest
        }
    }
}

extension Rule.Composition.Member {
    /// The member a checkout is: its directory's name in lower case, its entries, and its manifest as the
    /// toolchain evaluates it. It starts `swift` and waits for it.
    ///
    /// - Throws: `.configuration` when the directory has no name; `.process` when the toolchain does not evaluate
    ///   the manifest; `.filesystem` when the directory cannot be listed.
    public init(checkout: File.Directory, manager: Package.Manager = .init()) throws(Rule.Error) {
        let root = "\(checkout.path)"
        guard let location = Package.Manifest.Dependency.Location(root) else {
            throw .configuration("\(root) has no name to give the package")
        }
        let listed: [File.Directory.Entry]
        do throws(File.Directory.Contents.Error) {
            listed = try File.Directory.Contents.list(at: checkout)
        } catch {
            throw .filesystem("cannot list \(root): \(error)")
        }
        let manifest: Package.Manifest.Evaluation
        do throws(Package.Manager.Error) {
            manifest = try manager.evaluation(at: checkout)
        } catch {
            switch error {
            case .command(_, let stderr):
                throw .process("cannot read the manifest of \(root):\n\(Swift.String(decoding: stderr, as: Swift.UTF8.self))")

            default:
                throw .process("cannot read the manifest of \(root): \(error)")
            }
        }
        self.init(
            name: .init(_unchecked: Package.Manifest.Clause.identity(ofURL: location)),
            checkout: checkout,
            entries: listed.map { Swift.String(lossy: $0.name) },
            manifest: manifest
        )
    }
}

extension Rule.Composition.Member {
    /// Whether the member has a target that is neither a test nor a macro, an executable or another special kind.
    public var hasSources: Swift.Bool {
        manifest.targets.contains { $0.kind == .regular }
    }

    /// Whether the tests of the member named `name` are part of the composition: not when `without` names it, and,
    /// when `with` names any member, only when it names this one.
    public static func tested(_ name: Package.Name, without: [Swift.String], with: [Swift.String]) -> Swift.Bool {
        !without.contains("\(name)") && (with.isEmpty || with.contains("\(name)"))
    }

    /// The test targets that the composition does not carry over: all of them when the member is not tested.
    public var omitted: [Package.Manifest.Target] {
        tested ? [] : manifest.targets.filter { $0.kind == .test }
    }

    /// The executable products the root package depends on, in the order of their names, so that a build of the
    /// composition puts each program where a build of the member alone puts it: beside the test binary, which is
    /// where a test that starts a helper program looks for it.
    ///
    /// They are the executable products the manifest declares and one for each executable target that is in none
    /// of them, named after the target: SwiftPM adds that product to a root package only, and a member is not the
    /// root.
    public var executables: [Package.Product.Name] {
        guard launched else { return [] }
        let declared = manifest.products.filter { $0.kind == .executable }
        var covered: Swift.Set<Package.Target.Name> = []
        for product in declared { covered.formUnion(product.targets) }
        let added = manifest.targets.filter { $0.kind == .executable && !covered.contains($0.name) }
        let names = declared.map { "\($0.name)" } + added.map { "\($0.name)" }
        return names.sorted().map { Package.Product.Name(_unchecked: $0) }
    }

    /// The dynamic library products the root package builds, in the order of their names, so that a build of the
    /// composition puts each library where a build of the member alone puts it: beside the test binary, where a
    /// test that loads one at run time (`DYLD_INSERT_LIBRARIES`, `dlopen`) looks for it. SwiftPM builds a
    /// dependency's product only when something depends on it. They are left out with the executables.
    public var libraries: [Package.Product.Name] {
        guard launched else { return [] }
        return manifest.products.filter { $0.kind == .library(.dynamic) }.map(\.name).sorted { "\($0)" < "\($1)" }
    }

    /// The test targets that the composition carries over as library targets.
    public var tests: [Package.Manifest.Target] {
        let omitted = Swift.Set(omitted.map(\.name))
        return manifest.targets.filter { $0.kind == .test && !omitted.contains($0.name) }
    }

    /// The macro targets that a test target depends on. A test target may import a macro's implementation and a
    /// library target may not, so each gets a twin: a library target over the same files.
    public var twins: [Package.Manifest.Target] {
        var wanted: Swift.Set<Package.Target.Name> = []
        for test in tests { wanted.formUnion(Self.local(of: test)) }
        return manifest.targets.filter { $0.kind == .macro && wanted.contains($0.name) }
    }

    /// The names a target's dependencies state without a package.
    static func local(of target: Package.Manifest.Target) -> [Package.Target.Name] {
        target.dependencies.compactMap { dependency in
            switch dependency {
            case .target(let name): name
            case .byName(let name): .init(_unchecked: name)
            case .product: nil
            }
        }
    }

    /// The names of the member's manifests: `Package.swift` and each `Package@swift-….swift`.
    public var manifests: [Swift.String] {
        entries.filter(Package.Manifest.Identity.Conflict.isRootManifest(_:)).sorted()
    }

    /// The entries of the checkout that the member's package links to: all but the manifests and what SwiftPM
    /// and Git keep beside them.
    public var linked: [Swift.String] {
        let kept: Swift.Set<Swift.String> = ["Package.resolved", ".build", ".git", ".swiftpm", Rule.Composition.testable]
        return entries.filter { !kept.contains($0) && !Package.Manifest.Identity.Conflict.isRootManifest($0) }.sorted()
    }

    /// The root package's test target for this member: what a failing test run is reported under.
    public var suite: Package.Target.Name { .init(_unchecked: "\(name) (package)") }

    /// The two products the composition adds to the member's package.
    public var products: Rule.Composition.Products { .init(member: name) }

    /// The library target that is the twin of a macro target.
    public static func twin(of macro: Package.Target.Name) -> Package.Target.Name { .init(_unchecked: "\(macro) (testable)") }

    /// The module a target compiles to, as SwiftPM derives it from the target's name.
    ///
    /// GAP(package): this is a property of `Target.Name` and belongs in rule-codes/package.
    public static func module(of target: Package.Target.Name) -> Swift.String {
        var module: [Swift.UInt8] = []
        for byte in "\(target)".utf8 {
            let letter =
                (Swift.UInt8(ascii: "a")...Swift.UInt8(ascii: "z")).contains(byte)
                || (Swift.UInt8(ascii: "A")...Swift.UInt8(ascii: "Z")).contains(byte)
            let digit = (Swift.UInt8(ascii: "0")...Swift.UInt8(ascii: "9")).contains(byte)
            let kept = letter || byte == Swift.UInt8(ascii: "_") || (digit && !module.isEmpty)
            module.append(kept ? byte : Swift.UInt8(ascii: "_"))
        }
        return Swift.String(decoding: module, as: Swift.UTF8.self)
    }
}
