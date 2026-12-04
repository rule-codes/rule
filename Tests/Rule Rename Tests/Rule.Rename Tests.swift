import Rule_Model
import Standard_Library_Extensions
import Testing

@testable import Rule_Rename

enum `Rule.Rename Tests` {}

extension `Rule.Rename Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }

    /// A site at the first place `needle` is written in `text`, as the compiler places it.
    static func site(_ needle: Swift.String, in text: Swift.String, old: Swift.String, new: Swift.String, skip: Swift.Int = 0) -> Rule.Rename.Site {
        var lineNumber = 0
        var seen = 0
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            lineNumber += 1
            var rest = Swift.Substring(line)
            var offset = 0
            while let range = rest.range(of: needle) {
                let column = offset + rest.utf8.distance(from: rest.startIndex, to: range.lowerBound) + 1
                if seen == skip { return .init(path: "a.swift", line: lineNumber, column: column, old: old, new: new) }
                seen += 1
                offset = column - 1 + needle.utf8.count
                rest = rest[range.upperBound...]
            }
        }
        fatalError("\(needle) is not in the text")
    }
}

extension `Rule.Rename Tests`.Test.Unit {
    @Test func `a build's output gives one site for each place, without colours`() {
        let output = """
            \u{1B}[1m/w/queue/Sources/Q.swift:3:75: \u{1B}[0m\u{1B}[0;1;35mwarning: \u{1B}[0m\u{1B}[1m'popBack' is deprecated: renamed to 'pop(from:)' [#DeprecatedDeclaration]
            /w/queue/Sources/Q.swift:3:75: warning: 'popBack' is deprecated: renamed to 'pop(from:)' [#DeprecatedDeclaration]
            /w/queue/Sources/Q.swift:3:75: note: use 'pop(from:)' instead
            /w/deque/Sources/D.swift:9:4: error: 'Cyclic' has been renamed to 'Ring.Static'
            /w/deque/Sources/D.swift:9:4: warning: 'Other' is deprecated: use something else
            """
        #expect(
            Rule.Rename.Site.all(in: output) == [
                .init(path: "/w/queue/Sources/Q.swift", line: 3, column: 75, old: "popBack", new: "pop(from:)"),
                .init(path: "/w/deque/Sources/D.swift", line: 9, column: 4, old: "Cyclic", new: "Ring.Static"),
            ]
        )
    }

    @Test func `a deprecated use reported as an error, or as replaced by a path, is a site`() {
        let output = """
            /w/queue/Sources/Q.swift:18:15: error: 'pushBack' is deprecated: replaced by 'push.back(_:)' [#DeprecatedDeclaration]
            /w/queue/Sources/Q.swift:26:15: error: 'withUnique(consuming:_:)' is deprecated: renamed to 'modify(consuming:_:)' [#DeprecatedDeclaration]
            /w/queue/Sources/Q.swift:30:9: error: 'removeFront()' is deprecated: rewrite: remove(from: .front) [#DeprecatedDeclaration]
            """
        #expect(
            Rule.Rename.Site.all(in: output) == [
                .init(path: "/w/queue/Sources/Q.swift", line: 18, column: 15, old: "pushBack", new: "push.back(_:)"),
                .init(path: "/w/queue/Sources/Q.swift", line: 26, column: 15, old: "withUnique(consuming:_:)", new: "modify(consuming:_:)"),
                .init(path: "/w/queue/Sources/Q.swift", line: 30, column: 9, old: "removeFront()", new: "remove(from: .front)", rewrite: true),
            ]
        )
        let text = "store.pushBack(element)\n"
        let outcome = Rule.Rename.apply(
            [`Rule.Rename Tests`.site("pushBack", in: text, old: "pushBack", new: "push.back(_:)")],
            to: text
        )
        #expect(outcome.text == "store.push.back(element)\n")
        #expect(outcome.refused.isEmpty)
    }

    @Test func `a rewrite of a type moves its generic arguments`() {
        let text = "extension Q where S.Element == Node<Element, 1> { let node = Lower.Node<E, 2>(value) }\n"
        let sites = [0, 1].map { skip in
            let found = `Rule.Rename Tests`.site("Node", in: text, old: "Node", new: "Buffer<$0>.Node<$1>", skip: skip)
            return Rule.Rename.Site(path: found.path, line: found.line, column: found.column, old: found.old, new: found.new, rewrite: true)
        }
        let outcome = Rule.Rename.apply(sites, to: text)
        #expect(outcome.text == "extension Q where S.Element == Buffer<Element>.Node<1> { let node = Buffer<E>.Node<2>(value) }\n")
        #expect(outcome.refused.isEmpty)
    }

    @Test func `a trait is renamed in the dependency on its package only`() throws {
        let map = try Rule.Rename.Map(parsing: "trait: buffer Shared => Sharing\n")
        let manifest = """
            let package = Package(name: "queue", dependencies: [
                .package(url: "https://github.com/rule-codes/buffer", branch: "main", traits: ["Ring", "Shared"]),
                .package(url: "https://github.com/rule-codes/memory.git", branch: "main", traits: ["Shared"]),
            ])
            """
        #expect(
            map.manifest(manifest) == """
                let package = Package(name: "queue", dependencies: [
                    .package(url: "https://github.com/rule-codes/buffer", branch: "main", traits: ["Ring", "Sharing"]),
                    .package(url: "https://github.com/rule-codes/memory.git", branch: "main", traits: ["Shared"]),
                ])
                """
        )
    }

    @Test func `a trait given with a condition is renamed too`() throws {
        let map = try Rule.Rename.Map(parsing: "trait: buffer Shared => Sharing\n")
        let manifest = """
            let package = Package(name: "binary", dependencies: [
                .package(url: "https://github.com/rule-codes/buffer", branch: "main", traits: [
                    .trait(name: "Linear", condition: .when(traits: ["Parser"])),
                    .trait(name: "Shared", condition: .when(traits: ["Shared"])),
                ]),
            ])
            """
        #expect(
            map.manifest(manifest) == """
                let package = Package(name: "binary", dependencies: [
                    .package(url: "https://github.com/rule-codes/buffer", branch: "main", traits: [
                        .trait(name: "Linear", condition: .when(traits: ["Parser"])),
                        .trait(name: "Sharing", condition: .when(traits: ["Shared"])),
                    ]),
                ])
                """
        )
    }

    @Test func `a rewrite at an initializer written as the type's name takes its arguments`() {
        let text = "let point = Tagged<Grid, Int>(raw) + Tagged(other)\n"
        let sites = [0, 1].map { skip in
            let found = `Rule.Rename Tests`.site("Tagged", in: text, old: "init(_:)", new: "Tagged.quantized($0)", skip: skip)
            return Rule.Rename.Site(path: found.path, line: found.line, column: found.column, old: found.old, new: found.new, rewrite: true)
        }
        let outcome = Rule.Rename.apply(sites, to: text)
        #expect(outcome.text == "let point = Tagged<Grid, Int>.quantized(raw) + Tagged.quantized(other)\n")
        #expect(outcome.refused.isEmpty)
    }

    @Test func `a name written with its module is renamed over the module too`() {
        let text = "func point<Parameter: Magnitude::Scalar>(at: Parameter) {}\n"
        let site = `Rule.Rename Tests`.site("Magnitude", in: text, old: "Scalar", new: "Magnitude.Scalar")
        let outcome = Rule.Rename.apply([site], to: text)
        #expect(outcome.text == "func point<Parameter: Magnitude.Scalar>(at: Parameter) {}\n")
        #expect(outcome.refused.isEmpty)
    }

    @Test func `a method is renamed and its call relabelled`() {
        let text = "let x = ring.popBack(3) + ring.firstVacant()\n"
        let sites = [
            `Rule.Rename Tests`.site("popBack", in: text, old: "popBack(_:)", new: "pop(from:)"),
            `Rule.Rename Tests`.site("firstVacant", in: text, old: "firstVacant()", new: "vacancy()"),
        ]
        let outcome = Rule.Rename.apply(sites, to: text)
        #expect(outcome.text == "let x = ring.pop(from: 3) + ring.vacancy()\n")
        #expect(outcome.refused.isEmpty)
    }

    @Test func `a label is dropped where the new name has an underscore`() {
        let text = "buffer.append(assumingUnique: element)\n"
        let site = `Rule.Rename Tests`.site("append", in: text, old: "append(assumingUnique:)", new: "add(_:)")
        #expect(Rule.Rename.apply([site], to: text).text == "buffer.add(element)\n")
    }

    @Test func `a reference written with its labels takes the new ones`() {
        let text = "let f = ring.popBack(_:)\n"
        let site = `Rule.Rename Tests`.site("popBack", in: text, old: "popBack(_:)", new: "pop(from:)")
        #expect(Rule.Rename.apply([site], to: text).text == "let f = ring.pop(from:)\n")
    }

    @Test func `a type is renamed to a nested path`() {
        let text = "let field: Type.Record.Field = .init()\nlet other: Record.Field = .init()\n"
        let site = `Rule.Rename Tests`.site("Field", in: text, old: "Field", new: "Algebra.Shape.Field")
        let outcome = Rule.Rename.apply([site], to: text)
        #expect(outcome.text == "let field: Algebra.Shape.Field = .init()\nlet other: Record.Field = .init()\n")
    }

    @Test func `a trailing closure counts as an argument`() {
        let text = "shared.withUnique { $0.append(1) }\n"
        let site = `Rule.Rename Tests`.site("withUnique", in: text, old: "withUnique(_:)", new: "modify(_:)")
        #expect(Rule.Rename.apply([site], to: text).text == "shared.modify { $0.append(1) }\n")
    }

    @Test func `an initializer is relabelled at the type's name`() {
        let text = "let p = Properties(fields, requiresMemberwise: true)\n"
        let site = `Rule.Rename Tests`.site("Properties", in: text, old: "init(_:requiresMemberwise:)", new: "init(_:memberwise:)")
        #expect(Rule.Rename.apply([site], to: text).text == "let p = Properties(fields, memberwise: true)\n")
    }

    @Test func `a rewrite replaces the use and keeps its arguments`() {
        let output = """
            /w/q/Q.swift:1:8: warning: 'removeFront()' is deprecated: rewrite: remove(from: .front) [#DeprecatedDeclaration]
            /w/q/Q.swift:2:8: warning: 'insertBack' is deprecated: rewrite: insert($0, at: .back)
            /w/q/Q.swift:3:8: warning: 'peekFront' is deprecated: rewrite: peek(at: .front, $0)
            /w/q/Q.swift:4:8: warning: 'occupiedSlots' is deprecated: rewrite: occupied
            """
        let text = "linked.removeFront()\nlinked.insertBack(make(1, 2))\nlinked.peekFront { $0.value }\nbuffer.occupiedSlots\n"
        let sites = Rule.Rename.Site.all(in: output)
        #expect(sites.count == 4)
        let outcome = Rule.Rename.apply(sites, to: text)
        #expect(outcome.refused.isEmpty)
        #expect(
            outcome.text
                == "linked.remove(from: .front)\nlinked.insert(make(1, 2), at: .back)\nlinked.peek(at: .front, { $0.value })\nbuffer.occupied\n"
        )
    }

    @Test func `a product is renamed and a copy it makes is removed`() throws {
        let map = try Rule.Rename.Map(
            parsing: """
                # pair: the two products that only re-exported Pair
                product: Pair Foundation Integration => Pair
                product: Buffer Shared => Buffer Sharing
                """
        )
        let manifest = """
            .target(
                name: "Deque",
                dependencies: [
                    .product(name: "Pair", package: "pair"),
                    .product(name: "Pair Foundation Integration", package: "pair"),
                    .product(name: "Buffer Shared", package: "buffer"),
                ]
            )
            """
        #expect(
            map.manifest(manifest) == """
                .target(
                    name: "Deque",
                    dependencies: [
                        .product(name: "Pair", package: "pair"),
                        .product(name: "Buffer Sharing", package: "buffer"),
                    ]
                )
                """
        )
    }

    @Test func `a module is renamed where it is imported, selected or qualifies a name`() throws {
        let map = try Rule.Rename.Map(parsing: "module: Buffer_Shared => Buffer_Sharing\nmodule: Type_Algebra => Algebra_Shape\n")
        let source = """
            public import Buffer_Shared
            import Buffer_Sharing
            import Type_Algebra
            let a: Buffer_Shared::Buffer.Shared<Int>
            let b = Buffer_Shared.Buffer.Shared<Int>.self
            let c = x.Type_Algebra
            """
        #expect(
            map.source(source) == """
                public import Buffer_Sharing
                import Algebra_Shape
                let a: Buffer_Sharing::Buffer.Shared<Int>
                let b = Buffer_Sharing.Buffer.Shared<Int>.self
                let c = x.Type_Algebra
                """
        )
    }
}

extension `Rule.Rename Tests`.Test.`Edge Case` {
    @Test func `a call that leaves a defaulted argument out is refused`() {
        let text = "buffer.removeAll()\n"
        let site = `Rule.Rename Tests`.site("removeAll", in: text, old: "removeAll(keepingCapacity:)", new: "clear(keeping:)")
        let outcome = Rule.Rename.apply([site], to: text)
        #expect(outcome.text == text)
        #expect(outcome.refused.count == 1)
    }

    @Test func `a place that holds another token is refused`() {
        let text = "let x = ring.pop(from: 3)\n"
        let site = `Rule.Rename Tests`.site("pop", in: text, old: "popBack(_:)", new: "pop(from:)")
        let outcome = Rule.Rename.apply([site], to: text)
        #expect(outcome.text == text)
        #expect(outcome.refused.map(\.reason) == ["the token there is `pop`, not `popBack`"])
    }

    @Test func `a rewrite that names an argument the call does not write is refused`() {
        let output = "/w/q/Q.swift:1:8: warning: 'insertBack' is deprecated: rewrite: insert($0, at: $1)\n"
        let text = "linked.insertBack(1)\n"
        let outcome = Rule.Rename.apply(Rule.Rename.Site.all(in: output), to: text)
        #expect(outcome.text == text)
        #expect(outcome.refused.count == 1)
    }

    @Test func `a map line that is not a rename is an error`() {
        #expect(throws: Rule.Error.self) { try Rule.Rename.Map(parsing: "product Pair => Pair\n") }
    }

    @Test func `a text with nothing to rename stays as it is`() throws {
        let map = try Rule.Rename.Map(parsing: "module: Old_Module => New_Module\n")
        let source = "import Foundation\nimport Foundation\nlet a = [1, 1]\n"
        #expect(map.source(source) == source)
    }
}
