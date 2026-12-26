#if Command
    import Compiler
    import Compiler_Symbol_Graph
    import Git
    import JSON
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Surface Tests` {
        typealias Surface = Rule.Fork.Surface
        typealias Symbol = Compiler.Symbol

        static let box = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box", signature: "structBox")

        static func value(_ declaration: Swift.String, identifier: Swift.String = "s:3BoxAAV5valueSivp", access: Swift.String = "public") -> Symbol {
            Symbol(
                identifier: identifier,
                kind: "property",
                components: ["Box", "value"],
                access: access,
                declaration: declaration,
                signature: Swift.String(declaration.filter { !$0.isWhitespace })
            )
        }

        static func graph(_ symbols: [Symbol], _ relationships: [Symbol.Relationship] = [], module: Swift.String = "Box") -> Symbol.Graph {
            Symbol.Graph(module: module, symbols: symbols, relationships: relationships)
        }

        static let sendable = Symbol.Relationship(kind: "conformsTo", source: "s:3BoxAAV", target: "s:s8SendableP", fallback: "Swift.Sendable")

        @Test(arguments: [
            #"let package = Package(name: "box", targets: [.target(name: "Box")])"#,
            #"let package = Package(name: "box", targets: [.target(name: "Box", plugins: ["P"]), .executableTarget(name: "tool")])"#,
        ])
        func `a manifest without a tool, or whose targets use a plugin, stays as it is`(manifest: Swift.String) {
            #expect(Surface.importable(manifest: manifest) == manifest)
        }

        @Test func `a manifest with an executable target ends by removing what no user can import`() {
            let manifest = #"let package = Package(name: "box", targets: [.target(name: "Box"), .executableTarget(name: "tool")])"#
            let written = Surface.importable(manifest: manifest)
            #expect(written.hasPrefix(manifest + "\n"))
            #expect(written.contains("package.targets.removeAll"))
            #expect(written.contains("flatMap(\\.dependencies)"))
        }

        @Test func `equal graphs have no gap, whatever file a symbol is in and however a fallback is spelled`() {
            let upstream = [Self.graph([Self.box, Self.value("var value: Int { get set }")], [Self.sendable])]
            let plain = Symbol.Relationship(kind: "conformsTo", source: "s:3BoxAAV", target: "s:s8SendableP")
            let fork = [Self.graph([Self.value("var value: Int { get set }")]), Self.graph([Self.box], [plain])]
            #expect(Surface.gaps(upstream: upstream, fork: fork).isEmpty)
        }

        @Test func `a symbol the fork lacks is missing, and one only the fork has is added`() {
            let extra = Symbol(identifier: "s:3Box5ExtraV", kind: "struct", components: ["Extra"], declaration: "struct Extra")
            let gaps = Surface.gaps(
                upstream: [Self.graph([Self.box, Self.value("var value: Int")])],
                fork: [Self.graph([Self.box, extra])]
            )
            #expect(
                gaps == [
                    .init(kind: .missing, module: "Box", symbol: "Box.value", upstream: "var value: Int", message: "the fork declares no property Box.value"),
                    .init(kind: .added, module: "Box", symbol: "Extra", fork: "struct Extra", message: "the upstream declares no struct Extra"),
                ]
            )
        }

        @Test func `a symbol with the same identifier and another declaration or access is different`() {
            let gaps = Surface.gaps(
                upstream: [Self.graph([Self.value("var value: Int { get set }", access: "open")])],
                fork: [Self.graph([Self.value("var value: Int { get }")])]
            )
            #expect(
                gaps == [
                    .init(
                        kind: .different,
                        module: "Box",
                        symbol: "Box.value",
                        upstream: "var value: Int { get set }",
                        fork: "var value: Int { get }",
                        message: "the access is public, upstream open; the declaration differs"
                    )
                ]
            )
        }

        @Test func `a symbol of the same name with another identifier is different, not missing and added`() {
            let gaps = Surface.gaps(
                upstream: [Self.graph([Self.value("var value: Int")])],
                fork: [Self.graph([Self.value("var value: Int", identifier: "s:5Other3BoxV5valueSivp")], module: "Other")]
            )
            #expect(gaps.map(\.kind) == [.different])
            #expect(gaps.first?.message == "the module is Other, upstream Box")
        }

        @Test func `a conformance the fork lacks is a relationship gap, and one it adds is added`() {
            let equatable = Symbol.Relationship(kind: "conformsTo", source: "s:3BoxAAV", target: "s:SQ", fallback: "Swift.Equatable")
            let gaps = Surface.gaps(upstream: [Self.graph([Self.box], [Self.sendable])], fork: [Self.graph([Self.box], [equatable])])
            #expect(gaps.map(\.kind) == [.relationship, .added])
            #expect(gaps.first?.message == "the fork lacks: Box conformsTo Swift.Sendable")
            #expect(gaps.last?.message == "the upstream lacks: Box conformsTo Swift.Equatable")
        }

        @Test func `the version that introduces a symbol is not compared; what deprecates it is`() {
            #expect(Surface.lasting("iOS introduced 16; macOS introduced 13 deprecated 14; * deprecated renamed g()") == "macOS deprecated 14; * deprecated renamed g()")
            let old = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box", availability: "macOS introduced 13")
            let deprecated = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box", availability: "* deprecated")
            let plain = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box")
            #expect(Surface.gaps(upstream: [Self.graph([old])], fork: [Self.graph([plain])]).isEmpty)
            #expect(
                Surface.gaps(upstream: [Self.graph([deprecated])], fork: [Self.graph([plain])]).map(\.message)
                    == ["its availability is nothing, upstream * deprecated"]
            )
        }

        @Test func `Void and () are one type`() {
            func call(_ signature: Swift.String) -> [Compiler.Symbol.Graph] {
                [Self.graph([Symbol(identifier: "s:3Box4callyyF", kind: "func", components: ["call(_:)"], declaration: "func call", signature: signature)])]
            }
            let written = call("funccall(_:(<s:Si>)->())throws")
            #expect(Surface.gaps(upstream: written, fork: call("funccall(_:(<s:Si>)-><s:s4Voida>)throws")).isEmpty)
            #expect(Surface.gaps(upstream: written, fork: call("funccall(_:(<s:Si>)-><s:Si>)throws")).map(\.kind) == [.different])
        }

        @Test func `a member that writes out its type's own generic parameters is the member that names the type bare`() {
            let outer = Symbol(identifier: "s:3BoxC", kind: "class", components: ["Box"], declaration: "class Box<Element, each Rest> where Element : Equatable")
            let inner = Symbol(identifier: "s:3BoxC3LidV", kind: "struct", components: ["Box", "Lid"], declaration: "struct Lid")
            func graph(_ parent: Symbol, _ signature: Swift.String) -> [Compiler.Symbol.Graph] {
                let member = Symbol(identifier: "s:3Box2eeyF", kind: "func", components: ["==(_:_:)"], declaration: "func ==", signature: signature)
                return [
                    Self.graph(
                        [outer, inner, member],
                        [
                            Symbol.Relationship(kind: "memberOf", source: member.identifier, target: parent.identifier),
                            Symbol.Relationship(kind: "memberOf", source: inner.identifier, target: outer.identifier),
                        ]
                    )
                ]
            }
            let bare = graph(outer, "func==(:<s:3BoxC>)")
            #expect(Surface.gaps(upstream: bare, fork: graph(outer, "func==(:<s:3BoxC><Element,repeateachRest>)")).isEmpty)
            #expect(Surface.gaps(upstream: bare, fork: graph(outer, "func==(:<s:3BoxC><<s:Si>,repeateachRest>)")).map(\.kind) == [.different])
            let nested = graph(inner, "func==(:<s:3BoxC3LidV>)")
            #expect(Surface.gaps(upstream: nested, fork: graph(inner, "func==(:<s:3BoxC><Element,repeateachRest><s:3BoxC3LidV>)")).isEmpty)
        }

        static func function(_ declaration: Swift.String, location: Swift.String = "file:///box/Sources/Box/Box.swift") -> Symbol {
            Symbol(
                identifier: "s:3BoxAAV5sleepyyYaF",
                kind: "method",
                components: ["Box", "sleep()"],
                declaration: declaration,
                location: location,
                signature: Swift.String(declaration.filter { !$0.isWhitespace })
            )
        }

        static let mixed = (upstream: Surface.Side(roots: ["/box"]), fork: Surface.Side(nonsending: true, roots: ["/box"]))

        @Test func `a re-exported async function is compared by its explicit mark only`() {
            let theirs = [Self.graph([Self.function("func sleep() async", location: "")])]
            let ours = [Self.graph([Self.function("func sleep() async", location: "file:///box/.build/checkouts/other/Sources/Other.swift")])]
            let marked = [Self.graph([Self.function("@concurrent func sleep() async", location: "")])]
            #expect(Surface.gaps(upstream: theirs, fork: ours, sides: Self.mixed).isEmpty)
            #expect(Surface.gaps(upstream: theirs, fork: marked, sides: Self.mixed).isEmpty)
        }

        @Test func `an async function is compared as what its mark or its package's default makes it`() {
            let plain = [Self.graph([Self.function("func sleep() async")])]
            let concurrent = [Self.graph([Self.function("@concurrent func sleep() async")])]
            let main = [Self.graph([Self.function("@MainActor func sleep() async")])]
            #expect(Surface.gaps(upstream: plain, fork: concurrent, sides: Self.mixed).isEmpty)
            #expect(Surface.gaps(upstream: plain, fork: plain, sides: Self.mixed).map(\.message) == ["the declaration differs"])
            #expect(Surface.gaps(upstream: plain, fork: concurrent, sides: (Self.mixed.fork, Self.mixed.fork)).map(\.message) == ["the declaration differs"])
            #expect(Surface.gaps(upstream: main, fork: main, sides: Self.mixed).isEmpty)
        }

        @Test func `an async member of an actor runs on it under either default, unless it is nonisolated or static`() {
            func member(_ type: Swift.String, _ declaration: Swift.String) -> [Symbol.Graph] {
                let box = Symbol(identifier: "s:3BoxAAC", kind: "class", components: ["Box"], declaration: "\(type) Box", signature: "\(type)Box")
                let sleep = Self.function(declaration)
                return [Self.graph([box, sleep], [Symbol.Relationship(kind: "memberOf", source: sleep.identifier, target: box.identifier)])]
            }
            func gaps(_ type: Swift.String, _ declaration: Swift.String) -> [Swift.String] {
                Surface.gaps(upstream: member(type, declaration), fork: member(type, declaration), sides: Self.mixed).map(\.message)
            }
            #expect(gaps("actor", "func sleep() async").isEmpty)
            #expect(gaps("class", "func sleep() async") == ["the declaration differs"])
            #expect(gaps("actor", "nonisolated func sleep() async") == ["the declaration differs"])
            #expect(gaps("actor", "static func sleep() async") == ["the declaration differs"])
        }

        @Test func `an async member of a protocol that refines Actor runs on it under either default`() {
            func type(_ identifier: Swift.String, _ kind: Swift.String, _ declaration: Swift.String) -> Symbol {
                Symbol(identifier: identifier, kind: kind, components: [identifier], declaration: declaration, signature: declaration)
            }
            func gaps(_ relation: Swift.String, of parent: Symbol, _ supertypes: [(Swift.String, Swift.String)], _ declaration: Swift.String = "func sleep() async") -> [Swift.String] {
                let sleep = Self.function(declaration)
                var relationships = [Symbol.Relationship(kind: relation, source: sleep.identifier, target: parent.identifier)]
                relationships += supertypes.map { Symbol.Relationship(kind: "conformsTo", source: $0.0, target: $0.1) }
                if parent.kind == "extension" {
                    relationships.append(Symbol.Relationship(kind: "extensionTo", source: parent.identifier, target: "s:6Engine"))
                }
                let graphs = [Self.graph([parent, sleep], relationships)]
                return Surface.gaps(upstream: graphs, fork: graphs, sides: Self.mixed).map(\.message)
            }
            let engine = type("s:6Engine", "protocol", "protocol Engine : Actor")
            let refining = type("s:3Sub", "protocol", "protocol Sub : Engine")
            let plain = type("s:5Plain", "protocol", "protocol Plain")
            let block = type("s:e:6Engine", "extension", "extension Engine")
            let actor = [("s:6Engine", "s:ScA")]
            #expect(gaps("requirementOf", of: engine, actor).isEmpty)
            #expect(gaps("memberOf", of: engine, actor).isEmpty)
            #expect(gaps("memberOf", of: block, actor).isEmpty)
            #expect(gaps("requirementOf", of: refining, [("s:3Sub", "s:6Engine")] + actor).isEmpty)
            #expect(gaps("requirementOf", of: plain, actor) == ["the declaration differs"])
            #expect(gaps("requirementOf", of: engine, actor, "nonisolated func sleep() async") == ["the declaration differs"])
            #expect(gaps("memberOf", of: engine, actor, "static func sleep() async") == ["the declaration differs"])
        }

        @Test func `a function that takes or returns an async function is not async itself`() {
            for declaration in [
                "func use(_ body: @Sendable (Int) async throws -> Int) throws",
                "func use(_ body: (Int, () async -> Int) async -> Int) -> Int",
                "func make() -> () async -> Int",
                "static func async(onQueue queue: Queue) -> Scheduler",
            ] {
                let plain = [Self.graph([Self.function(declaration)])]
                #expect(Surface.gaps(upstream: plain, fork: plain, sides: Self.mixed).isEmpty)
            }
            let both = [Self.graph([Self.function("func use(_ body: () async -> Int) async -> () -> Int")])]
            #expect(Surface.gaps(upstream: both, fork: both, sides: Self.mixed).map(\.message) == ["the declaration differs"])
        }

        @Test func `a stored var equals a property to get and set, and not one to get only`() {
            let stored = [Self.graph([Self.value("var value: Int")])]
            #expect(Surface.gaps(upstream: stored, fork: [Self.graph([Self.value("var value: Int { get set }")])]).isEmpty)
            #expect(Surface.gaps(upstream: stored, fork: [Self.graph([Self.value("var value: Int { get }")])]).count == 1)
        }

        @Test func `open on a member of an extension is public, unless the member is @objc or its class is the package's own`() {
            func member(_ access: Swift.String, _ identifier: Swift.String) -> [Symbol.Graph] {
                let parent = Symbol.Relationship(kind: "memberOf", source: identifier, target: "s:3BoxAAV")
                return [Self.graph([Self.value("var value: Int { get }", identifier: identifier, access: access)], [parent])]
            }
            func own(_ access: Swift.String) -> [Symbol.Graph] {
                [Self.graph([Self.box])] + member(access, "s:3BoxAAV5valueSivp")
            }
            let swift = "s:3BoxAAV5OtherE5valueSivp"
            let clang = "c:@CM@Other@@objc(cs)Box(py)value"
            #expect(Surface.gaps(upstream: member("open", swift), fork: member("public", swift)).isEmpty)
            #expect(Surface.gaps(upstream: member("open", clang), fork: member("public", clang)).map(\.message) == ["the access is public, upstream open"])
            #expect(Surface.gaps(upstream: own("open"), fork: own("public")).map(\.message) == ["the access is public, upstream open"])
        }

        @Test func `an extension whose member is open is public, and only an @objc member in it keeps its access`() {
            func block(_ access: Swift.String, _ member: Swift.String) -> [Symbol.Graph] {
                let block = Symbol(
                    identifier: "s:e:\(member)",
                    kind: "extension",
                    components: ["Box"],
                    access: access,
                    declaration: "extension Box",
                    signature: "extensionBox"
                )
                let value = Self.value("var value: Int { get }", identifier: member, access: access)
                let relationships = [
                    Symbol.Relationship(kind: "memberOf", source: member, target: block.identifier),
                    Symbol.Relationship(kind: "extensionTo", source: block.identifier, target: "s:3BoxAAC"),
                ]
                return [Self.graph([block, value], relationships, module: "Other")]
            }
            let swift = "s:3BoxAAC5OtherE5valueSivp"
            let clang = "c:@CM@Other@@objc(cs)Box(py)value"
            #expect(Surface.gaps(upstream: block("open", swift), fork: block("public", swift)).isEmpty)
            #expect(Surface.gaps(upstream: block("open", clang), fork: block("public", clang)).map(\.symbol) == ["Box.value"])
        }

        @Test func `an @objc member moved into an extension of its own class is the same, and one of another module's class is not`() {
            func member(_ identifier: Swift.String, _ declaration: Swift.String = "@objc var value: Int { get }") -> [Symbol.Graph] {
                [Self.graph([Self.value(declaration, identifier: identifier)])]
            }
            let body = member("c:@M@Box@objc(cs)BOXBox(py)value")
            let own = "c:@CM@Box@objc(cs)BOXBox(py)value"
            #expect(Surface.gaps(upstream: body, fork: member(own)).isEmpty)
            #expect(Surface.gaps(upstream: member(own), fork: body).isEmpty)
            #expect(Surface.gaps(upstream: body, fork: member(own, "@objc var value: Int { get set }")).map(\.message) == ["the declaration differs"])
            #expect(Surface.gaps(upstream: body, fork: member("c:@CM@Box@objc(cs)BOXBox(py)other")).count == 1)
            #expect(Surface.gaps(upstream: body, fork: member("c:@CM@Other@Box@objc(cs)BOXBox(py)value")).count == 1)
        }

        @Test func `a static let equals a static property to get only, and not one to get and set`() {
            let stored = [Self.graph([Self.value("static let value: Int")])]
            #expect(Surface.gaps(upstream: stored, fork: [Self.graph([Self.value("static var value: Int { get }")])]).isEmpty)
            #expect(Surface.gaps(upstream: stored, fork: [Self.graph([Self.value("static var value: Int { get set }")])]).count == 1)
            #expect(Surface.gaps(upstream: [Self.graph([Self.value("let value: Int")])], fork: [Self.graph([Self.value("var value: Int { get }")])]).count == 1)
        }

        @Test func `a default of #file is compared as what its package's language mode makes it`() {
            func check(_ file: Swift.String) -> [Symbol.Graph] {
                [Self.graph([Self.function("func check(file: StaticString = \(file), line: UInt = #line)")])]
            }
            let modes = (upstream: Surface.Side(roots: ["/box"]), fork: Surface.Side(concise: true, roots: ["/box"]))
            #expect(Surface.gaps(upstream: check("#file"), fork: check("#filePath"), sides: modes).isEmpty)
            #expect(Surface.gaps(upstream: check("#file"), fork: check("#file"), sides: modes).map(\.message) == ["the declaration differs"])
            #expect(Surface.gaps(upstream: check("#file"), fork: check("#fileID"), sides: modes).count == 1)
            #expect(Surface.gaps(upstream: check("#file"), fork: check("#fileID"), sides: (modes.fork, modes.fork)).isEmpty)
        }

        @Test func `a function that another module re-exports is compared where it is declared`() {
            func check(_ file: Swift.String) -> [Symbol.Graph] {
                let text = "func check(file: StaticString = \(file), line: UInt = #line)"
                return [Self.graph([Self.function(text, location: "")], module: "Again"), Self.graph([Self.function(text)])]
            }
            let modes = (upstream: Surface.Side(roots: ["/box"]), fork: Surface.Side(concise: true, roots: ["/box"]))
            #expect(Surface.gaps(upstream: check("#file"), fork: check("#filePath"), sides: modes).isEmpty)
            #expect(Surface.gaps(upstream: check("#file"), fork: check("#fileID"), sides: modes).map(\.module) == ["Box"])
        }

        @Test func `a manifest's language modes, else its tools version, say what #file is`() {
            #expect(!Surface.Side.concise(manifest: "// swift-tools-version:6.0\nlet package = Package(name: \"Box\", swiftLanguageModes: [.v5])"))
            #expect(Surface.Side.concise(manifest: "// swift-tools-version: 6.4\nlet package = Package(name: \"Box\", swiftLanguageModes: [.v6])"))
            #expect(Surface.Side.concise(manifest: "// swift-tools-version: 6.0\nlet package = Package(name: \"Box\")"))
            #expect(!Surface.Side.concise(manifest: "// swift-tools-version:5.9\nlet package = Package(name: \"Box\")"))
        }

        @Test func `a bare protocol type is the same existential as one spelled with any`() {
            func assert(_ declaration: Swift.String, _ signature: Swift.String, identifier: Swift.String = "s:3Box6assertyyF") -> Symbol {
                Symbol(identifier: identifier, kind: "func", components: ["assert()"], declaration: declaration, signature: signature)
            }
            let bare = assert("func assert(macros: [String : Macro.Type])", "funcassert(macros:[<s:SS>:<s:5Macro0A0P>.Type])")
            let spelled = assert("func assert(macros: [String : any Macro.Type])", "funcassert(macros:[<s:SS>:any<s:5Macro0A0P>.Type])")
            #expect(Surface.gaps(upstream: [Self.graph([bare])], fork: [Self.graph([spelled])]).isEmpty)
            #expect(Surface.existential("funcf(company<s:Si>)") == "funcf(company<s:Si>)")
            #expect(Surface.existential("funcf(any:<s:Si>)") == "funcf(any:<s:Si>)")
            #expect(Surface.existential("T == any Macro") == "T == Macro")
            let other = assert("func assert(macros: [String : any Macro.Type])", "funcassert(macros:[<s:SS>:any<s:5Macro0A0P>.Type])", identifier: "s:3Box6assertyyF2")
            let second = assert("func assert(macros: [String : Macro.Type], file: String)", "funcassert(macros:[<s:SS>:<s:5Macro0A0P>.Type],file:<s:SS>)", identifier: "s:3Box6assertyyF3")
            let renamed = [
                assert("func assert(macros: [String : any Macro.Type], file: String)", "funcassert(macros:[<s:SS>:any<s:5Macro0A0P>.Type],file:<s:SS>)", identifier: "s:3Box6assertyyF4"),
                other,
            ]
            let gaps = Surface.gaps(upstream: [Self.graph([bare, second])], fork: [Self.graph(renamed)])
            #expect(gaps.map(\.kind) == [.different, .different])
        }

        @Test func `an optional existential in parentheses is the optional of the bare protocol`() {
            #expect(Surface.existential("funcf(d:(any<s:1PP>)?)->(any<s:1PP>)!") == "funcf(d:<s:1PP>?)-><s:1PP>!")
            #expect(Surface.existential("funcf(d:(any P)?)") == Surface.existential("funcf(d:P?)"))
            #expect(Surface.existential("funcf(d:(any<c:objc(pl)NSP>)?)") == Surface.existential("funcf(d:<c:objc(pl)NSP>?)"))
            #expect(Surface.existential("funcf(d:(any P & Q)?)") == "funcf(d:(P & Q)?)")
            #expect(Surface.existential("funcf(d:(any P).Type)") != Surface.existential("funcf(d:any P.Type)"))
            #expect(Surface.existential("funcf(d:((<s:Si>)->())?)") == "funcf(d:((<s:Si>)->())?)")
        }

        @Test func `a type the fork marks frozen is not different: a package has no library evolution`() {
            let frozen = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "@frozen struct Box", signature: "@frozenstructBox")
            #expect(Surface.gaps(upstream: [Self.graph([Self.box])], fork: [Self.graph([frozen])]).isEmpty)
        }

        @Test func `what a declaration says of its own file's warnings is no difference`() {
            let upstream = [Self.graph([Self.value("var value: Int { get }")])]
            for mark in ["@diagnose(Deprecated, as: ignored)", #"@diagnose(Deprecated, as: ignored, "a \"let\" (async) func")"#] {
                #expect(Surface.gaps(upstream: upstream, fork: [Self.graph([Self.value("\(mark) var value: Int { get }")])]).isEmpty)
                #expect(Surface.gaps(upstream: upstream, fork: [Self.graph([Self.value("\(mark) var value: Int { get set }")])]).count == 1)
            }
        }

        @Test func `an extension is known by its type and requirements, not by its first member or its number of blocks`() {
            func side(_ blocks: [(first: Swift.String, members: [Swift.String])], _ requirements: [Swift.String] = []) -> [Symbol.Graph] {
                let members = blocks.flatMap(\.members)
                return [
                    Self.graph(
                        blocks.map { block in
                            Symbol(
                                identifier: "s:e:\(block.first)",
                                kind: "extension",
                                components: ["Sequence"],
                                declaration: "extension Sequence",
                                requirements: requirements
                            )
                        } + members.map { Symbol(identifier: $0, kind: "method", components: ["Sequence", $0], declaration: "func \($0)()") },
                        blocks.flatMap { block in
                            [Symbol.Relationship(kind: "extensionTo", source: "s:e:\(block.first)", target: "s:ST")]
                                + block.members.map { Symbol.Relationship(kind: "memberOf", source: $0, target: "s:e:\(block.first)") }
                        }
                    )
                ]
            }
            let upstream = side([(first: "hidden", members: ["least", "greatest"])])
            #expect(Surface.gaps(upstream: upstream, fork: side([(first: "least", members: ["least", "greatest"])])).isEmpty)
            #expect(Surface.gaps(upstream: upstream, fork: side([(first: "least", members: ["least"]), (first: "greatest", members: ["greatest"])])).isEmpty)
            #expect(!Surface.gaps(upstream: upstream, fork: side([(first: "hidden", members: ["least", "greatest"])], ["Element: Comparable"])).isEmpty)
            #expect(Surface.gaps(upstream: upstream, fork: side([(first: "hidden", members: ["least"])])).map(\.kind) == [.missing])
        }

        @Test func `an extension's requirement that its type declares itself is no difference`() {
            let generic = Symbol(
                identifier: "s:3BoxAAV",
                kind: "class",
                components: ["Box"],
                declaration: "class Box<Time> where Time : Strideable",
                constraints: ["Time: Strideable"]
            )
            let member = Symbol.Relationship(kind: "memberOf", source: "s:3BoxAAV5valueSivp", target: "s:3BoxAAV")
            func value(_ requirements: [Swift.String]) -> Symbol {
                Symbol(
                    identifier: "s:3BoxAAV5valueSivp",
                    kind: "property",
                    components: ["Box", "value"],
                    declaration: "var value: Int",
                    requirements: requirements
                )
            }
            let inside = [Self.graph([generic, value([])], [member])]
            let moved = [Self.graph([generic, value(["Time: Strideable"])], [member])]
            let narrowed = [Self.graph([generic, value(["Time: Strideable", "Time: Sendable"])], [member])]
            #expect(Surface.gaps(upstream: inside, fork: moved).isEmpty)
            #expect(Surface.gaps(upstream: moved, fork: inside).isEmpty)
            #expect(Surface.gaps(upstream: inside, fork: narrowed).map(\.message) == ["its extension requires Time: Sendable, upstream nothing"])
        }
    }

    extension `Rule.Fork.Surface Tests` {
        @Test func `a failed build's cause is its first compiler diagnostic, without terminal colours`() {
            let output = """
                Fetching https://github.com/rule-codes/error from cache
                error: SwiftCompile normal x86_64 /f/Sources/A/Default Reporter.swift failed with a nonzero exit code.
                /f/Sources/A/Default Reporter.swift:1:8: \u{1B}[1;31merror: \u{1B}[1;39mpublic import of 'Foundation' was not used\u{1B}[0;0m \
                [#\u{1B}]8;;https://docs.swift.org/x\u{1B}\\UnusedImportAccess\u{1B}]8;;\u{1B}\\]
                error: Build failed
                """
            #expect(
                Surface.cause(in: output)
                    == "/f/Sources/A/Default Reporter.swift:1:8: error: public import of 'Foundation' was not used [#UnusedImportAccess]"
            )
            #expect(Surface.cause(in: "error: fatalError\n") == "error: fatalError")
            #expect(Surface.cause(in: "Build complete!\n").isEmpty)
        }

        @Test func `a fork that cannot be compared still gets a line that says why`() {
            #expect(
                Surface.line(unmeasured: ".", reason: "the compiler wrote no symbol graphs of the fork")
                    == "rule codes fork surface: .: not compared: the compiler wrote no symbol graphs of the fork"
            )
        }
    }

    extension `Rule.Fork.Surface Tests` {
        static let source = """
            public struct Box {}
            extension Box {
                @_spi(Internals) public var secret: Int { 1 }
                @_spi(Installation)
                public static func install() {}
            }
            @_spi(Reporting) extension Box {
                public func report() {}
            }
            """

        static func secret(spi: Swift.Bool = true) -> Symbol {
            Symbol(
                identifier: "s:3BoxAAV6secretSivp",
                kind: "property",
                components: ["Box", "secret"],
                declaration: "var secret: Int { get }",
                location: "file:///box/Sources/Box/Box.swift",
                line: 3,
                signature: "varsecret:Int{get}",
                spi: spi
            )
        }

        @Test func `the SPI group is read from the declaration's attribute, or from the extension around it`() {
            #expect(Surface.group(at: 3, in: Self.source) == "Internals")
            #expect(Surface.group(at: 5, in: Self.source) == "Installation")
            #expect(Surface.group(at: 8, in: Self.source) == "Reporting")
            #expect(Surface.group(at: 1, in: Self.source).isEmpty)
            let groups = Surface.groups(of: [Self.graph([Self.box, Self.secret()])]) { $0 == "/box/Sources/Box/Box.swift" ? Self.source : nil }
            #expect(groups == ["s:3BoxAAV6secretSivp": "Internals"])
        }

        @Test func `an SPI declaration the fork lacks is a gap of the SPI kind, with its group; one the fork has is none`() {
            let upstream = [Self.graph([Self.box, Self.secret()])]
            let sides = (upstream: Surface.Side(groups: ["s:3BoxAAV6secretSivp": "Internals"]), fork: Surface.Side())
            #expect(
                Surface.gaps(upstream: upstream, fork: [Self.graph([Self.box])], sides: sides) == [
                    .init(
                        kind: .spi,
                        module: "Box",
                        symbol: "Box.secret",
                        upstream: "var secret: Int { get }",
                        message: "the fork declares no property Box.secret (SPI Internals)",
                        group: "Internals"
                    )
                ]
            )
            #expect(Surface.gaps(upstream: upstream, fork: upstream, sides: sides).isEmpty)
            let exposed = Surface.gaps(upstream: upstream, fork: [Self.graph([Self.box, Self.secret(spi: false)])], sides: sides)
            #expect(exposed.map(\.kind) == [.spi])
            #expect(exposed.map(\.message) == ["it is not SPI, upstream is"])
        }

        @Test func `a README item of the SPI kind lists an SPI gap`() {
            let accepted = Rule.Fork.Accepted(readme: "## What differs from upstream\n\n- spi `Box.secret`: not needed\n")
            let gap = Surface.Gap(kind: .spi, module: "Box", symbol: "Box.secret", message: "", group: "Internals")
            let review = accepted.review([gap])
            #expect(review.accepted == [gap])
            #expect(review.stale.isEmpty)
        }
    }

    extension `Rule.Fork.Surface Tests` {
        @Test func `the SPI part of a graph is the SPI symbols the side declares and their relationships`() {
            let member = Symbol.Relationship(kind: "memberOf", source: "s:3BoxAAV6secretSivp", target: "s:3BoxAAV")
            let elsewhere = Symbol(
                identifier: "s:5Other6HiddenV",
                kind: "struct",
                components: ["Hidden"],
                declaration: "struct Hidden",
                location: "file:///box/.build/checkouts/other/Sources/Other/Hidden.swift",
                spi: true
            )
            let graphs = [Self.graph([Self.box, Self.secret(), elsewhere], [member, Self.sendable])]
            let part = Surface.spi(of: graphs, on: Surface.Side(roots: ["/box"]))
            #expect(part.map(\.symbols) == [[Self.secret()]])
            #expect(part.map(\.relationships) == [[member]])
            #expect(Surface.spi(of: [Self.graph([Self.box])], on: Surface.Side(roots: ["/box"])).isEmpty)
        }
    }

    extension `Rule.Fork.Surface Tests` {
        @Test func `a gap names the version the fork matches and the tag it was compared with`() {
            let gap = Surface.Gap(kind: .missing, module: "Box", symbol: "Box.value", message: "")
            let matched = Rule.Fork.Oracle.Subject(
                repository: .init(owner: "rule-forks", name: "box"),
                revision: Git.Object.ID(rawValue: "abc0000000000000000000000000000000000000")!,
                upstream: "https://x/box",
                matches: "1.0.0"
            )
            #expect(Swift.String(gap.json(of: matched)["tag"]) == "1.0.0")
            let newer = Rule.Fork.Oracle.Subject(
                repository: .init(owner: "rule-forks", name: "box"),
                revision: Git.Object.ID(rawValue: "abc0000000000000000000000000000000000000")!,
                upstream: "https://x/box",
                matches: "1.0.0",
                tag: "1.1.0"
            )
            #expect(Swift.String(gap.json(of: newer)["matches"]) == "1.0.0")
            #expect(Swift.String(gap.json(of: newer)["tag"]) == "1.1.0")
        }
    }

    extension `Rule.Fork.Surface Tests` {
        static func imported(_ name: Swift.String) -> Symbol {
            Symbol(identifier: "c:@S@\(name)", kind: "struct", components: [name], declaration: "struct \(name)")
        }

        @Test func `C declarations that two passing modules list differently are no gap`() {
            let member = Symbol.Relationship(kind: "memberOf", source: "s:3BoxAAV", target: "c:@S@stat")
            let upstream = [Self.graph([Self.box, Self.imported("stat"), Self.imported("dirent")], [member])]
            let fork = [Self.graph([Self.box, Self.imported("sockaddr"), Self.imported("dirent")])]
            #expect(Surface.gaps(upstream: upstream, fork: fork).isEmpty)
        }

        @Test func `an initializer the compiler made for a C struct is as incidental, an extension in Swift is not`() {
            let made = Symbol(
                identifier: "s:So4statVABycfc",
                kind: "init",
                components: ["stat", "init()"],
                declaration: "init()",
                location: "file:///usr/include/stat.h"
            )
            let written = Symbol(
                identifier: "s:So4statV3BoxE4openyyF",
                kind: "method",
                components: ["stat", "open()"],
                declaration: "func open()",
                location: "file:///box/Sources/Box/Stat.swift"
            )
            let gaps = Surface.gaps(
                upstream: [Self.graph([Self.imported("stat"), made, written])],
                fork: [Self.graph([Self.imported("stat")])]
            )
            #expect(gaps.map(\.symbol) == ["stat.open()"])
        }

        @Test func `a module that passes no C declaration on any more misses them`() {
            let gaps = Surface.gaps(
                upstream: [Self.graph([Self.box, Self.imported("stat")])],
                fork: [Self.graph([Self.box])]
            )
            #expect(gaps.map(\.kind) == [.missing])
        }
    }
#endif
