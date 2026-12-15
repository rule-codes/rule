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

    @Test
    func `the state is red when a function never ran, green when all did, excepted with nothing declared`() throws {
        let export = Rule.Coverage.Export(try JSON.parse(Self.export))
        let functions = export.functions(root: "/p", libraries: Self.libraries)
        #expect(Rule.Coverage.State(functions: functions, declared: 2) == .red)
        #expect(Rule.Coverage.State(functions: functions.filter { $0.count > 0 }, declared: 2) == .green)
        #expect(Rule.Coverage.State(functions: [], declared: 0) == .excepted)
        #expect(Rule.Coverage.State(functions: nil, declared: 0) == .excepted)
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

    @Test
    func `the names swift demangle prints are read`() {
        let names = Rule.Coverage.Export.demangled("$s3Kit4usedSiyF ---> used()\n$s3Kit5PlainV7doubledSivg ---> Plain.doubled.getter\n")
        #expect(names == ["$s3Kit4usedSiyF": "used()", "$s3Kit5PlainV7doubledSivg": "Plain.doubled.getter"])
    }
}
