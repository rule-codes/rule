#if Command
    import Cardinal
    import File_System
    import Rule
    import Standard_Library_Extensions
    import Testing
    import Text

    @testable import Rule_Rename

    enum `Rule.Rename Tests` {}

    extension `Rule.Rename Tests` {
        @Suite struct Test {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }

        static func site(_ needle: Swift.String, in text: Swift.String, old: Swift.String, new: Swift.String, skip: Swift.Int = 0) -> Rule.Rename.Site {
            var lineNumber = 0
            var seen = 0
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                lineNumber += 1
                var rest = Swift.Substring(line)
                var offset = 0
                while let range = rest.range(of: needle) {
                    let column = offset + rest.utf8.distance(from: rest.startIndex, to: range.lowerBound) + 1
                    if seen == skip {
                        return .init(
                            path: "a.swift",
                            line: Text.Line.Number(Swift.UInt(lineNumber)),
                            column: Text.Line.Column(_unchecked: Cardinal(Swift.UInt(column))),
                            old: old,
                            new: new
                        )
                    }
                    seen += 1
                    offset = column - 1 + needle.utf8.count
                    rest = rest[range.upperBound...]
                }
            }
            fatalError("\(needle) is not in the text")
        }

        static func rewrite(_ needle: Swift.String, in text: Swift.String, old: Swift.String, new: Swift.String, skip: Swift.Int = 0) -> Rule.Rename.Site {
            let found = site(needle, in: text, old: old, new: new, skip: skip)
            return .init(path: found.path, line: found.line, column: found.column, old: old, new: new, rewrite: true)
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
            #expect(outcome.text == "func point<Parameter: Magnitude::Magnitude.Scalar>(at: Parameter) {}\n")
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
        @Test func `a call that leaves defaulted arguments out keeps them out under the new labels`() {
            let text = "buffer.removeAll()\nlet arc = quarterCircle(center: c, radius: r)\n"
            let sites = [
                `Rule.Rename Tests`.site("removeAll", in: text, old: "removeAll(keepingCapacity:)", new: "clear(keeping:)"),
                `Rule.Rename Tests`.site(
                    "quarterCircle",
                    in: text,
                    old: "quarterCircle(center:radius:clockwise:)",
                    new: "arc(at:radius:clockwise:)"
                ),
            ]
            let outcome = Rule.Rename.apply(sites, to: text)
            #expect(outcome.text == "buffer.clear()\nlet arc = arc(at: c, radius: r)\n")
            #expect(outcome.refused.isEmpty)
        }

        @Test func `a rewrite of a call that leaves defaulted arguments out drops them from the text`() {
            let text = "let image = Image(width: w, height: h)\n"
            let site = `Rule.Rename Tests`.rewrite(
                "Image",
                in: text,
                old: "init(width:height:palette:)",
                new: "Image.init(width: Cardinal($0), height: Cardinal($1), palette: $2)"
            )
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == "let image = Image.init(width: Cardinal(w), height: Cardinal(h))\n")
            #expect(outcome.refused.isEmpty)
        }

        @Test func `a rewrite that needs a left-out argument inside an expression is refused`() {
            let text = "let image = Image(width: w)\n"
            let site = `Rule.Rename Tests`.rewrite(
                "Image",
                in: text,
                old: "init(width:depth:)",
                new: "Image.init(width: Cardinal($0), depth: Cardinal($1))"
            )
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == text)
            #expect(outcome.refused.count == 1)
        }

        @Test func `a new name that moves a label is refused, not applied by place`() {
            let text = "let m = Message(options: [], rcode: .noError)\n"
            let site = `Rule.Rename Tests`.site("Message", in: text, old: "init(options:rcode:)", new: "init(rcode:options:)")
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == text)
            #expect(outcome.refused.map(\.reason) == ["the new name moves the label `rcode:` to another place"])
        }

        @Test func `a closure's own $0 stays when a rewrite is applied`() {
            let text = "let h = Hash(blockLength: b, outputLength: l) { $0 }\n"
            let site = `Rule.Rename Tests`.rewrite(
                "Hash",
                in: text,
                old: "init(blockLength:outputLength:_:)",
                new: "Hash.init(blockLength: Cardinal(UInt($0)), outputLength: Cardinal(UInt($1)), $2)"
            )
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == "let h = Hash.init(blockLength: Cardinal(UInt(b)), outputLength: Cardinal(UInt(l)), { $0 })\n")
            #expect(outcome.refused.isEmpty)
        }

        @Test func `a property rewrite keeps the member that follows it`() {
            let text = "let n = 2.weeksOfYear.subtracting(3.days, in: c)\nlet m = Terminal.Mode.Screen.enable.dropLast()\n"
            let sites = [
                `Rule.Rename Tests`.rewrite("weeksOfYear", in: text, old: "weeksOfYear", new: "component(.weekOfYear)"),
                `Rule.Rename Tests`.rewrite("enable", in: text, old: "enable", new: "ECMA.`48`.Screen.alternateBufferEnter"),
            ]
            let outcome = Rule.Rename.apply(sites, to: text)
            #expect(
                outcome.text
                    == "let n = 2.component(.weekOfYear).subtracting(3.days, in: c)\nlet m = ECMA.`48`.Screen.alternateBufferEnter.dropLast()\n"
            )
            #expect(outcome.refused.isEmpty)
        }

        @Test func `a type rewrite to a backticked path keeps the call and the member after it`() {
            let text = "let a = Punycode.decode(\"a-\")\nlet b = Name(raw)\nlinked.removeFront()\n"
            let sites = [
                `Rule.Rename Tests`.rewrite("Punycode", in: text, old: "Punycode", new: "IETF.RFC.`3492`"),
                `Rule.Rename Tests`.rewrite("Name", in: text, old: "Name", new: "IETF.RFC.`1035`.Domain"),
                `Rule.Rename Tests`.rewrite("removeFront", in: text, old: "removeFront", new: "remove(from: .front)"),
            ]
            let outcome = Rule.Rename.apply(sites, to: text)
            #expect(
                outcome.text
                    == "let a = IETF.RFC.`3492`.decode(\"a-\")\nlet b = IETF.RFC.`1035`.Domain(raw)\nlinked.remove(from: .front)\n"
            )
            #expect(outcome.refused.isEmpty)
        }

        @Test func `a use of a deprecated callAsFunction, placed at its parenthesis, is renamed`() {
            let text = "let a = x.serialize(pretty: true)\nlet b = y.serialize(pretty: false)\nlet c = z.drop(n)\n"
            let sites = [
                `Rule.Rename Tests`.rewrite(
                    "(",
                    in: text,
                    old: "callAsFunction(pretty:)",
                    new: "callAsFunction($0 ? .indented : .compact)"
                ),
                `Rule.Rename Tests`.rewrite("(", in: text, old: "callAsFunction(pretty:)", new: "bytes($0)", skip: 1),
                `Rule.Rename Tests`.site("(", in: text, old: "callAsFunction(_:)", new: "apply(count:)", skip: 2),
            ]
            let outcome = Rule.Rename.apply(sites, to: text)
            #expect(
                outcome.text
                    == "let a = x.serialize(true ? .indented : .compact)\nlet b = y.serialize.bytes(false)\nlet c = z.drop.apply(count: n)\n"
            )
            #expect(outcome.refused.isEmpty)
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

        @Test func `a renamed type keeps its generic arguments`() {
            let text = "func a() -> some SQL.QueryExpression<Int> {}\n"
            let site = `Rule.Rename Tests`.site("QueryExpression", in: text, old: "QueryExpression", new: "SQL.Query.Expression")
            #expect(Rule.Rename.apply([site], to: text).text == "func a() -> some SQL.Query.Expression<Int> {}\n")
        }

        @Test func `a path that would drop a qualifier's generic arguments is refused`() {
            let text = "let a: Outer<Int>.Entry\n"
            let site = `Rule.Rename Tests`.site("Entry", in: text, old: "Entry", new: "Table.Entry")
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == text)
            #expect(outcome.refused.count == 1)
        }

        @Test func `a module selector is never lost`() {
            let text = "let a: Package::Target.Name\n"
            let atModule = `Rule.Rename Tests`.site("Package", in: text, old: "Target", new: "Package.Target")
            #expect(Rule.Rename.apply([atModule], to: text).text == "let a: Package::Package.Target.Name\n")
            let atName = `Rule.Rename Tests`.site("Name", in: text, old: "Name", new: "Census.Name")
            let outcome = Rule.Rename.apply([atName], to: text)
            #expect(outcome.text == text)
            #expect(outcome.refused.count == 1)
        }

        @Test func `a type path is not written as a module`() {
            let text = "let a: ModelContextProtocol::MCP.Tool\n"
            let site = `Rule.Rename Tests`.site(
                "ModelContextProtocol",
                in: text,
                old: "ModelContextProtocol",
                new: "LinuxFoundation.ModelContextProtocol"
            )
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == text)
            #expect(outcome.refused.count == 1)
        }

        @Test func `a type hoisted to the top level loses its qualifier`() {
            let text = "let a: Hash.Entry<Int>\nlet b = Hash.Entry.self\n"
            let sites = [0, 1].map { `Rule.Rename Tests`.site("Entry", in: text, old: "Entry", new: "__DictionaryEntry", skip: $0) }
            #expect(Rule.Rename.apply(sites, to: text).text == "let a: __DictionaryEntry<Int>\nlet b = __DictionaryEntry.self\n")
        }

        @Test func `an initializer rewritten on its argument is refused`() {
            let text = "let a: Bounded = .init(x)\n"
            let site = `Rule.Rename Tests`.rewrite("init", in: text, old: "init(_:)", new: "$0.bounded()")
            let outcome = Rule.Rename.apply([site], to: text)
            #expect(outcome.text == text)
            #expect(outcome.refused.count == 1)
        }

        @Test func `a module line is owned by the package that declares the module`() throws {
            let map = try Rule.Rename.Map(parsing: "module: HTML_Rendering_Core => HTML_Render\n")
            let manifest = #"let t = [Target.target(name: "HTML Rendering Core")]"#
            #expect(map.owned(by: manifest) == ["HTML_Rendering_Core"])
            #expect(map.owned(by: #"let t = [Target.target(name: "Other")]"#).isEmpty)
        }

        @Test func `a map line of an unknown kind is refused and the rest is read`() throws {
            let map = try Rule.Rename.Map(parsing: "target: A => B\nproduct: C => D\n")
            #expect(map.products == ["C": "D"])
            #expect(map.refused == ["line 1: the kind is `product`, `module` or `trait`, not `target`"])
        }

        @Test func `a map line that is not a rename is an error`() {
            #expect(throws: Rule.Error.self) { try Rule.Rename.Map(parsing: "product Pair => Pair\n") }
        }

        @Test func `an import the map does not name stays, also when its module is imported twice`() throws {
            let map = try Rule.Rename.Map(parsing: "module: B => C\n")
            #expect(map.source("import A\nimport B\npublic import A\n") == "import A\nimport C\npublic import A\n")
            #expect(map.source("import B\npublic import C\n") == "public import C\n")
        }

        @Test func `a text with nothing to rename stays as it is`() throws {
            let map = try Rule.Rename.Map(parsing: "module: Old_Module => New_Module\n")
            let source = "import Foundation\nimport Foundation\nlet a = [1, 1]\n"
            #expect(map.source(source) == source)
        }
    }

    extension `Rule.Rename Tests`.Test.Unit {
        @Test func `a forwarder no build warns at is deleted, and one a build warns at is kept`() {
            let text = """
                public struct Ring {
                    public func pop(from: Int) -> Int { from }

                    /// The old name.
                    @available(*, deprecated, renamed: "pop(from:)")
                    public func popBack(_ x: Int) -> Int { pop(from: x) }

                    @available(*, deprecated, message: "rewrite: pop(from: 0)")
                    public var front: Int { pop(from: 0) }

                    @available(*, deprecated, message: "use the typed form")
                    public func old() {}
                }

                extension Ring {
                    @available(*, deprecated, renamed: "Ring")
                    public typealias Cyclic = Ring
                }

                """
            let output = "/w/a.swift:8:32: warning: 'popBack' is deprecated: renamed to 'pop(from:)' [#DeprecatedDeclaration]\n"
            let used = Swift.Set(Rule.Rename.Site.all(in: output).map(Rule.Rename.Forwarder.Key.init))
            let retirement = Rule.Rename.retire(text, keeping: used)
            #expect(retirement.deleted.map(\.name) == ["front", "Cyclic"])
            #expect(retirement.kept.map(\.name) == ["popBack"])
            #expect(!retirement.empty)
            #expect(
                retirement.text == """
                    public struct Ring {
                        public func pop(from: Int) -> Int { from }

                        /// The old name.
                        @available(*, deprecated, renamed: "pop(from:)")
                        public func popBack(_ x: Int) -> Int { pop(from: x) }

                        @available(*, deprecated, message: "use the typed form")
                        public func old() {}
                    }

                    """
            )
        }

        @Test func `a file left with only imports is empty`() {
            let text = "import Ring\n\n@available(*, deprecated, renamed: \"Ring\")\npublic typealias Cyclic = Ring\n"
            let retirement = Rule.Rename.retire(text, keeping: [])
            #expect(retirement.deleted.map(\.name) == ["Cyclic"])
            #expect(retirement.empty)
        }

        @Test func `an extension that states a conformance stays when its forwarders go`() {
            let text = "extension Ring: Sendable {\n    @available(*, deprecated, renamed: \"pop(from:)\")\n    func popBack() {}\n}\n"
            let retirement = Rule.Rename.retire(text, keeping: [])
            #expect(retirement.text == "extension Ring: Sendable {\n}\n")
        }
    }
#endif
