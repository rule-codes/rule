public import File_System
public import Package_Manager
public import Rule

extension Rule.Composition {
    public struct Member: Swift.Sendable {
        public var name: Package.Name
        public var checkout: File.Directory
        public var entries: [Swift.String]
        public var manifest: Package.Manifest.Evaluation
        public var tested: Swift.Bool = true
        public var traited: Swift.Bool = true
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
    public var hasSources: Swift.Bool {
        manifest.targets.contains { $0.kind == .regular }
    }

    public static func tested(_ name: Package.Name, without: [Swift.String], with: [Swift.String]) -> Swift.Bool {
        !without.contains("\(name)") && (with.isEmpty || with.contains("\(name)"))
    }

    public var omitted: [Package.Manifest.Target] {
        tested ? [] : manifest.targets.filter { $0.kind == .test }
    }

    public var executables: [Package.Product.Name] {
        guard launched else { return [] }
        let declared = manifest.products.filter { $0.kind == .executable }
        var covered: Swift.Set<Package.Target.Name> = []
        for product in declared { covered.formUnion(product.targets) }
        let added = manifest.targets.filter { $0.kind == .executable && !covered.contains($0.name) }
        let names = declared.map { "\($0.name)" } + added.map { "\($0.name)" }
        return names.sorted().map { Package.Product.Name(_unchecked: $0) }
    }

    public var libraries: [Package.Product.Name] {
        guard launched else { return [] }
        return manifest.products.filter { $0.kind == .library(.dynamic) }.map(\.name).sorted { "\($0)" < "\($1)" }
    }

    public var tests: [Package.Manifest.Target] {
        let omitted = Swift.Set(omitted.map(\.name))
        return manifest.targets.filter { $0.kind == .test && !omitted.contains($0.name) }
    }

    public var twins: [Package.Manifest.Target] {
        var wanted: Swift.Set<Package.Target.Name> = []
        for test in tests { wanted.formUnion(Self.local(of: test)) }
        return manifest.targets.filter { $0.kind == .macro && wanted.contains($0.name) }
    }

    static func local(of target: Package.Manifest.Target) -> [Package.Target.Name] {
        target.dependencies.compactMap { dependency in
            switch dependency {
            case .target(let name): name
            case .byName(let name): .init(_unchecked: name)
            case .product: nil
            }
        }
    }

    public var manifests: [Swift.String] {
        entries.filter(Package.Manifest.Identity.Conflict.isRootManifest(_:)).sorted()
    }

    public var linked: [Swift.String] {
        let kept: Swift.Set<Swift.String> = ["Package.resolved", ".build", ".git", ".swiftpm", Rule.Composition.testable]
        return entries.filter { !kept.contains($0) && !Package.Manifest.Identity.Conflict.isRootManifest($0) }.sorted()
    }

    public var suite: Package.Target.Name { .init(_unchecked: "\(name) (package)") }

    public var products: Rule.Composition.Products { .init(member: name) }

    public static func twin(of macro: Package.Target.Name) -> Package.Target.Name { .init(_unchecked: "\(macro) (testable)") }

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
