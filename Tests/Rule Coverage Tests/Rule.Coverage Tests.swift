#if Command
    import Git
    import JSON
    import Rule
    import Rule_Coverage
    import Testing

    @Suite
    struct `Rule.Coverage Tests` {
        static let export = """
            {"data":[{"files":[
              {"filename":"/p/Sources/Kit/Kit.swift","summary":{"lines":{"count":10,"covered":7}}},
              {"filename":"/p/Tests/Kit Tests/T.swift","summary":{"lines":{"count":4,"covered":4}}}
            ],"functions":[
              {"name":"$s3Kit4usedSiyF","count":3,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[9,27,9,32,3,0,0,0]]},
              {"name":"Kit.swift:$s3Kit6unusedSiyF","count":0,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[10,29,10,34,0,0,0,0]]},
              {"name":"$s3Kit4usedSiyF","count":1,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[9,27,9,32,1,0,0,0]]},
              {"name":"$s8KitTests1tyyF","count":1,"filenames":["/p/Tests/Kit Tests/T.swift"],"regions":[[3,16,3,71,1,0,0,0]]}
            ]}],"type":"llvm.coverage.json.export","version":"2.0.1"}
            """

        static let libraries: [Rule.Coverage.Export.Library] = [(target: "Kit", directory: "/p/Sources/Kit")]

        @Test
        func `only functions of the library targets are read, once each with the highest count`() throws {
            let export = Rule.Coverage.Export(try JSON.parse(Self.export))
            let functions = export.functions(root: "/p", libraries: Self.libraries)
            #expect(functions.map(\.mangled) == ["$s3Kit4usedSiyF", "$s3Kit6unusedSiyF"])
            #expect(functions.map(\.count) == [3, 0])
            #expect(functions.map(\.line) == [9, 10])
            #expect(functions.allSatisfy { $0.file == "Sources/Kit/Kit.swift" && $0.target == "Kit" })
            let lines = export.lines(root: "/p", libraries: Self.libraries)
            #expect(lines["Kit"]?.count == 10)
            #expect(lines["Kit"]?.covered == 7)
        }

        static let deinitExport = """
            {"data":[{"files":[],"functions":[
              {"name":"$s3Kit1ACfd","count":1,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[4,20,7,6,1,0,0,0]]},
              {"name":"$s3Kit1ACfD","count":0,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[4,20,7,6,0,0,0,0]]},
              {"name":"$s3Kit1BCfD","count":0,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[9,5,9,9,0,0,0,0]]}
            ]}],"type":"llvm.coverage.json.export","version":"2.0.1"}
            """

        @Test
        func `a deinit with a record of its own for deallocating is one function`() throws {
            let export = Rule.Coverage.Export(try JSON.parse(Self.deinitExport))
            let functions = export.functions(root: "/p", libraries: Self.libraries)
            #expect(functions.map(\.mangled) == ["$s3Kit1ACfd", "$s3Kit1BCfD"])
            #expect(functions.map(\.count) == [1, 0])
        }

        @Test
        func `the state is red when a function never ran, green when all did, empty with nothing declared`() throws {
            let export = Rule.Coverage.Export(try JSON.parse(Self.export))
            let functions = export.functions(root: "/p", libraries: Self.libraries)
            #expect(Rule.Coverage.State(functions: functions, declared: 2) == .red)
            #expect(Rule.Coverage.State(functions: functions.filter { $0.count > 0 }, declared: 2) == .green)
            #expect(Rule.Coverage.State(functions: [], declared: 0) == .empty)
            #expect(Rule.Coverage.State(functions: nil, declared: 0) == .empty)
            #expect(Rule.Coverage.State(functions: nil, declared: 3) == .red)
        }

        @Test
        func `a package that declares functions and has none measured is not green`() {
            #expect(Rule.Coverage.State(functions: [], declared: 3) != .green)
            #expect(Rule.Coverage.State(functions: [], declared: ["Kit": 3]) != .green)
        }

        static let traitExport = """
            {"data":[{"files":[],"functions":[
              {"name":"$s5Other4usedSiyF","count":2,"filenames":["/p/Sources/Other/Other.swift"],"regions":[[3,1,3,9,2,0,0,0]]}
            ]}],"type":"llvm.coverage.json.export","version":"2.0.1"}
            """

        @Test
        func `a fixture whose one library function is under a trait does not read green`() throws {
            let libraries: [Rule.Coverage.Export.Library] = [
                (target: "Kit", directory: "/p/Sources/Kit"), (target: "Other", directory: "/p/Sources/Other"),
            ]
            let functions = Rule.Coverage.Export(try JSON.parse(Self.traitExport)).functions(root: "/p", libraries: libraries)
            #expect(functions.map(\.target) == ["Other"])
            #expect(Rule.Coverage.State(functions: functions, declared: ["Kit": 1, "Other": 1]) == .red)
            #expect(Rule.Coverage.State(functions: functions, declared: ["Kit": 0, "Other": 1]) == .green)
            let built = functions + [.init(target: "Kit", mangled: "$s3Kit6linkedSiyF", file: "Sources/Kit/Kit.swift", line: 2, count: 0)]
            #expect(Rule.Coverage.State(functions: built, declared: ["Kit": 1, "Other": 1]) == .red)
        }

        @Test
        func `a fixture whose dependency does not compile reads notbuilt`() {
            let output = """
                Building for debugging...
                /p/.build/checkouts/broken/Sources/Broken/Broken.swift:3:9: error: cannot find 'missing' in scope
                /elsewhere/local/Sources/Local/Local.swift:1:1: \u{1B}[1;31merror: \u{1B}[1;39mexpected declaration\u{1B}[0;0m
                /p/Sources/Kit/Kit.swift:4:2: error: no such module 'Broken'
                error: fatalError
                """
            let broken = Rule.Coverage.State.broken(output, root: "/p")
            #expect(broken == ["broken", "local"])
            #expect(Rule.Coverage.State(functions: nil, declared: ["Kit": 1], broken: broken) == .notbuilt)
            #expect(Rule.Coverage.State.broken("/p/Sources/Kit/Kit.swift:4:2: error: x", root: "/p").isEmpty)
            #expect(Rule.Coverage.State(functions: nil, declared: ["Kit": 1]) == .red)
            #expect(Rule.Coverage.State.notbuilt.spelled == "notbuilt")
        }

        static func export(used: Swift.Int, read: Swift.Int) -> Swift.String {
            """
            {"data":[{"files":[{"filename":"/p/Sources/Kit/Kit.swift","summary":{"lines":{"count":2,"covered":1}},
              "segments":[[1,1,\(used),true,true,false],[1,9,0,false,false,false],[2,1,\(read),true,true,false],[2,9,0,false,false,false]]}],
              "functions":[
              {"name":"$s3Kit4usedSiyF","count":\(used),"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[1,1,1,9,\(used),0,0,0]]},
              {"name":"$s3Kit4readSiyF","count":\(read),"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[2,1,2,9,\(read),0,0,0]]}
            ]}],"type":"llvm.coverage.json.export","version":"2.0.1"}
            """
        }

        @Test
        func `a function and a line that either package's tests ran have run`() throws {
            let export = Rule.Coverage.Export([try JSON.parse(Self.export(used: 1, read: 0)), try JSON.parse(Self.export(used: 0, read: 2))])
            let functions = export.functions(root: "/p", libraries: Self.libraries)
            #expect(functions.map(\.count) == [1, 2])
            let lines = export.lines(root: "/p", libraries: Self.libraries)
            #expect(lines["Kit"]?.count == 2)
            #expect(lines["Kit"]?.covered == 2)
        }

        static let generatedExport = """
            {"data":[{"files":[
              {"filename":"/p/Sources/Kit/Kit.swift","summary":{"lines":{"count":1,"covered":1}}},
              {"filename":"/p/Sources/Kit/Generated/Zones.swift","summary":{"lines":{"count":9,"covered":0}}}
            ],"functions":[
              {"name":"$s3Kit4usedSiyF","count":1,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[1,1,1,9,1,0,0,0]]},
              {"name":"$s3Kit5zonesSiyF","count":0,"filenames":["/p/Sources/Kit/Generated/Zones.swift"],"regions":[[1,1,9,9,0,0,0,0]]}
            ]}],"type":"llvm.coverage.json.export","version":"2.0.1"}
            """

        @Test
        func `a function under a folder named Generated is read and is not judged`() throws {
            let export = Rule.Coverage.Export(try JSON.parse(Self.generatedExport))
            let functions = export.functions(root: "/p", libraries: Self.libraries)
            #expect(functions.map(\.generated) == [true, false])
            #expect(Rule.Coverage.State(functions: functions.filter { !$0.generated }, declared: ["Kit": 1]) == .green)
            #expect(export.lines(root: "/p", libraries: Self.libraries)["Kit"]?.count == 1)
            #expect(!Rule.Coverage.Function.generated("Sources/Kit/Generated"))
        }

        @Test
        func `the names swift demangle prints are read`() {
            let names = Rule.Coverage.Export.demangled("$s3Kit4usedSiyF ---> used()\n$s3Kit5PlainV7doubledSivg ---> Plain.doubled.getter\n")
            #expect(names == ["$s3Kit4usedSiyF": "used()", "$s3Kit5PlainV7doubledSivg": "Plain.doubled.getter"])
        }
    }

    extension `Rule.Coverage Tests` {
        static let trapping = """
            func checked(_ value: Int) -> Int {
                precondition(value >= 0, "negative \\(value)")
                assert(value > 0 && value < 9, value > 4 ? "high" : "low")
                return value
            }
            var unrendered: Never {
                fatalError("no body")
            }
            func die() -> Never { preconditionFailure("dies") }
            func fallback(_ value: String?) -> String { value ?? String(repeating: "x", count: 1) }
            """

        static func position(of text: Swift.String) throws -> (line: Swift.Int, column: Swift.Int) {
            let lines = Self.trapping.split(separator: "\n", omittingEmptySubsequences: false)
            let line = try #require(lines.firstIndex { $0.contains(text) })
            let range = try #require(lines[line].firstRange(of: text))
            return (line + 1, lines[line][..<range.lowerBound].utf8.count + 1)
        }

        @Test(arguments: ["\"negative", "value > 4 ?", "\"no body\"", "{ preconditionFailure", "\"dies\""])
        func `a trap's message and a function that returns Never are not judged`(text: Swift.String) throws {
            let position = try Self.position(of: text)
            #expect(Rule.Coverage.Unrecordable(source: Self.trapping).exception(line: position.line, column: position.column) != nil)
        }

        @Test(arguments: ["value >= 0", "value > 0 &&", "value < 9", "String(repeating", "return value"])
        func `a trap's condition and every other autoclosure stay judged`(text: Swift.String) throws {
            let position = try Self.position(of: text)
            #expect(Rule.Coverage.Unrecordable(source: Self.trapping).exception(line: position.line, column: position.column) == nil)
        }

        @Test(arguments: ["value < 9", "String(repeating"])
        func `the closure the compiler makes for the right-hand side of an operator is no function`(text: Swift.String) throws {
            let position = try Self.position(of: text)
            let made = Rule.Coverage.Function(
                target: "Kit",
                mangled: "$sMade",
                name: "implicit closure #1 in fallback(_:)",
                file: "Kit.swift",
                line: position.line,
                column: position.column,
                count: 0
            )
            #expect(Rule.Coverage.Unrecordable(source: Self.trapping).exception(of: made) == .operand)
        }

        @Test(arguments: [
            ("closure #1 in fallback(_:)", "String(repeating"), ("closure #1 in implicit closure #1 in fallback(_:)", "String(repeating"),
            ("implicit closure #1 in checked(_:)", "value >= 0"),
        ])
        func `a closure a person wrote, and every other autoclosure, is a function`(name: Swift.String, text: Swift.String) throws {
            let position = try Self.position(of: text)
            let written = Rule.Coverage.Function(
                target: "Kit",
                mangled: "$sWritten",
                name: name,
                file: "Kit.swift",
                line: position.line,
                column: position.column,
                count: 0
            )
            #expect(Rule.Coverage.Unrecordable(source: Self.trapping).exception(of: written) == nil)
        }

        @Test
        func `a function no test can record does not turn the state red, and another one does`() {
            var dying = Rule.Coverage.Function(target: "Kit", mangled: "$sDie", file: "Kit.swift", line: 1, count: 0)
            dying.exception = .returnsNever
            let unrun = Rule.Coverage.Function(target: "Kit", mangled: "$sUnrun", file: "Kit.swift", line: 2, count: 0)
            #expect(Rule.Coverage.State(functions: [dying], declared: ["Kit": 1]) == .green)
            #expect(Rule.Coverage.State(functions: [dying, unrun], declared: ["Kit": 1]) == .red)
        }
    }

    extension `Rule.Coverage Tests` {
        static let stretches = """
            {"data":[{"files":[],"functions":[
              {"name":"$sOne","count":4,"filenames":["/p/Sources/Kit/Kit.swift"],
               "regions":[[1,1,9,2,4,0,0,0],[2,1,6,2,0,0,0,0],[3,1,4,2,0,0,0,0],[7,1,7,9,0,0,0,3]]},
              {"name":"$sOne","count":0,"filenames":["/p/Sources/Kit/Kit.swift"],"regions":[[1,1,9,2,0,0,0,0]]},
              {"name":"$sTwo","count":0,"filenames":["/p/Tests/Kit Tests/T.swift"],"regions":[[1,1,2,2,0,0,0,0]]}
            ]}],"type":"llvm.coverage.json.export","version":"2.0.1"}
            """

        @Test
        func `the stretches of the libraries are read once each, with the highest count, and gaps are left out`() throws {
            let regions = Rule.Coverage.Export(try JSON.parse(Self.stretches)).regions(root: "/p", libraries: Self.libraries)
            #expect(regions.map(\.start.line) == [1, 2, 3])
            #expect(regions.map(\.count) == [4, 0, 0])
            #expect(Rule.Coverage.Region.outermost(regions.filter { $0.count == 0 }).map(\.start.line) == [2])
        }

        @Test
        func `the innermost stretch says whether a place ran`() throws {
            let regions = Rule.Coverage.Export(try JSON.parse(Self.stretches)).regions(root: "/p", libraries: Self.libraries)
            #expect(Rule.Coverage.Region.ran(.init(line: 1, column: 5), in: regions))
            #expect(!Rule.Coverage.Region.ran(.init(line: 5, column: 5), in: regions))
            #expect(Rule.Coverage.Region.ran(.init(line: 8, column: 1), in: regions))
            #expect(!Rule.Coverage.Region.ran(.init(line: 12, column: 1), in: regions))
        }

        @Test
        func `the text of a stretch is on one line`() {
            let source = "func run() {\n    guard ready else {\n        return nil\n    }\n}\n"
            let region = Rule.Coverage.Region(file: "Kit.swift", start: .init(line: 2, column: 22), end: .init(line: 4, column: 6), count: 0)
            #expect(region.text(in: source) == "{ return nil }")
            #expect(region.text(in: "short").isEmpty)
        }
    }

    extension `Rule.Coverage Tests` {
        static let signatures = """
            Demangling for $sSlice
            kind=Global
              kind=ImplicitClosure
                kind=Function
                  kind=Module, text="Kit"
                  kind=Identifier, text="f"
                  kind=Type
                    kind=FunctionType
                      kind=ArgumentTuple
                        kind=Type
                          kind=Structure
                            kind=Module, text="Swift"
                            kind=Identifier, text="String"
                      kind=ReturnType
                        kind=Type
                          kind=Structure
                            kind=Module, text="Swift"
                            kind=Identifier, text="Substring"
                kind=Number, index=0
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="UnboundedRange_"
                    kind=ReturnType
                      kind=Type
                        kind=Tuple
            $sSlice ---> x
            Demangling for $sOtherClosure
            kind=Global
              kind=ImplicitClosure
                kind=Function
                  kind=Module, text="Kit"
                  kind=Identifier, text="f"
                  kind=Type
                    kind=FunctionType
                      kind=ArgumentTuple
                        kind=Type
                          kind=Structure
                            kind=Module, text="Swift"
                            kind=Identifier, text="String"
                      kind=ReturnType
                        kind=Type
                          kind=Structure
                            kind=Module, text="Swift"
                            kind=Identifier, text="Substring"
                kind=Number, index=0
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Structure
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
                    kind=ReturnType
                      kind=Type
                        kind=Tuple
            $sOtherClosure ---> x
            Demangling for $sDies
            kind=Global
              kind=Function
                kind=Module, text="Kit"
                kind=Identifier, text="f"
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Tuple
                    kind=ReturnType
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Never"
            $sDies ---> x
            Demangling for $sTaken
            kind=Global
              kind=Function
                kind=Module, text="Kit"
                kind=Identifier, text="f"
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Never"
                    kind=ReturnType
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
            $sTaken ---> x
            Demangling for $sClosure
            kind=Global
              kind=ExplicitClosure
                kind=Function
                  kind=Module, text="Kit"
                  kind=Identifier, text="f"
                  kind=Type
                    kind=FunctionType
                      kind=ArgumentTuple
                        kind=Type
                          kind=Enum
                            kind=Module, text="Swift"
                            kind=Identifier, text="Int"
                      kind=ReturnType
                        kind=Type
                          kind=Enum
                            kind=Module, text="Swift"
                            kind=Identifier, text="Int"
                kind=Number, index=0
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Never"
                    kind=ReturnType
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
            $sClosure ---> x
            Demangling for $sInDies
            kind=Global
              kind=ExplicitClosure
                kind=Function
                  kind=Module, text="Kit"
                  kind=Identifier, text="f"
                  kind=Type
                    kind=FunctionType
                      kind=ArgumentTuple
                        kind=Type
                          kind=Tuple
                      kind=ReturnType
                        kind=Type
                          kind=Enum
                            kind=Module, text="Swift"
                            kind=Identifier, text="Never"
                kind=Number, index=0
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Tuple
                    kind=ReturnType
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
            $sInDies ---> x
            Demangling for $sInTaken
            kind=Global
              kind=ExplicitClosure
                kind=Function
                  kind=Module, text="Kit"
                  kind=Identifier, text="f"
                  kind=Type
                    kind=FunctionType
                      kind=ArgumentTuple
                        kind=Type
                          kind=Enum
                            kind=Module, text="Swift"
                            kind=Identifier, text="Never"
                      kind=ReturnType
                        kind=Type
                          kind=Enum
                            kind=Module, text="Swift"
                            kind=Identifier, text="Int"
                kind=Number, index=0
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Tuple
                    kind=ReturnType
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
            $sInTaken ---> x
            Demangling for $sProperty
            kind=Global
              kind=Getter
                kind=Variable
                  kind=Type
                    kind=Enum
                      kind=Module, text="Swift"
                      kind=Identifier, text="Never"
            $sProperty ---> x
            Demangling for $sOrdinary
            kind=Global
              kind=Function
                kind=Module, text="Kit"
                kind=Identifier, text="f"
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
                    kind=ReturnType
                      kind=Type
                        kind=Enum
                          kind=Module, text="Swift"
                          kind=Identifier, text="Int"
            $sOrdinary ---> x
            Demangling for $sReturnsClosure
            kind=Global
              kind=Function
                kind=Module, text="Kit"
                kind=Identifier, text="f"
                kind=Type
                  kind=FunctionType
                    kind=ArgumentTuple
                      kind=Type
                        kind=Tuple
                    kind=ReturnType
                      kind=Type
                        kind=FunctionType
                          kind=ArgumentTuple
                            kind=Type
                              kind=Enum
                                kind=Module, text="Swift"
                                kind=Identifier, text="Never"
                          kind=ReturnType
                            kind=Type
                              kind=Enum
                                kind=Module, text="Swift"
                                kind=Identifier, text="Int"
            $sReturnsClosure ---> x
            """

        @Test(arguments: ["$sDies", "$sProperty", "$sInDies"])
        func `what returns Never, and what is written inside it, is an exception`(symbol: Swift.String) {
            #expect(Rule.Coverage.Demangling.exceptions(Self.signatures)[symbol] == .returnsNever)
        }

        @Test(arguments: ["$sTaken", "$sClosure", "$sInTaken"])
        func `what has a Never parameter, and what is written inside it, is an exception`(symbol: Swift.String) {
            #expect(Rule.Coverage.Demangling.exceptions(Self.signatures)[symbol] == .takesNever)
        }

        @Test
        func `the closure of an unbounded slice is an exception, another implicit closure is judged`() {
            let found = Rule.Coverage.Demangling.exceptions(Self.signatures)
            #expect(found["$sSlice"] == .unboundedSlice)
            #expect(found["$sOtherClosure"] == nil)
        }

        @Test(arguments: ["$sOrdinary", "$sReturnsClosure"])
        func `an ordinary function beside them is still judged`(symbol: Swift.String) {
            #expect(Rule.Coverage.Demangling.exceptions(Self.signatures)[symbol] == nil)
        }

        @Test
        func `a trap's message is an exception of its own`() throws {
            let position = try Self.position(of: "\"negative")
            let source = Rule.Coverage.Unrecordable(source: Self.trapping)
            #expect(source.exception(line: position.line, column: position.column) == .trapMessage)
        }
    }
#endif
