#if Command
    import File_System
    import Package_Manager_Model
    import Rule
    import Testing

    @testable import Rule_Composition

    enum `Rule.Composition.Case Tests` {}

    extension `Rule.Composition.Case Tests` {
        @Suite struct Test {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }

        static let framework = "XCTest"
        static let root = "\(framework)Case"

        static let base = """
            class LensBase: \(root) {
                func testShared() {}
            }

            #if os(Linux)
            final class LinuxTests: \(framework).\(root) {
                func testOnLinux() async throws {}
            }
            #elseif canImport(Darwin)
            final class DarwinTests: \(root) {
                func testOnDarwin() {}
            }
            #endif
            """

        static let lens = """
            final class LensTests: LensBase, @unchecked Sendable {
                func testGet() throws {}
                func testSet() async {}
                #if DEBUG
                func testDebug() {}
                #endif
                func testWith(_ value: Int) {}
                func testValue() -> Int { 0 }
                private func testPrivate() {}
                static func testStatic() {}
                func helper() {}
            }

            extension LensTests {
                func testExtended() {}
            }

            private final class HiddenTests: \(root) {
                func testHidden() {}
            }

            final class GenericTests<Value>: \(root) {
                func testGeneric() {}
            }

            final class EmptyTests: \(root) {}

            struct NotATest {
                func testNothing() {}
            }
            """
    }

    extension `Rule.Composition.Case Tests`.Test.Unit {
        @Test func `a case is a class that inherits from XCTestCase, with its own, its extensions' and its superclass's tests`() {
            let cases = Rule.Composition.Case.cases(in: [`Rule.Composition.Case Tests`.lens, `Rule.Composition.Case Tests`.base])
            #expect(cases.map(\.name) == ["DarwinTests", "LensBase", "LensTests", "LinuxTests"])
            let lens = cases.first { $0.name == "LensTests" }
            #expect(
                lens?.tests == [
                    .init(name: "testDebug", conditions: ["(DEBUG)"]),
                    .init(name: "testExtended"),
                    .init(name: "testGet"),
                    .init(name: "testSet", isAsync: true),
                    .init(name: "testShared"),
                ]
            )
        }

        @Test func `a case within #if clauses carries each clause's condition and the negation of those before it`() {
            let cases = Rule.Composition.Case.cases(in: [`Rule.Composition.Case Tests`.base])
            #expect(cases.first { $0.name == "LinuxTests" } == .init(name: "LinuxTests", conditions: ["(os(Linux))"], tests: [.init(name: "testOnLinux", isAsync: true)]))
            #expect(cases.first { $0.name == "DarwinTests" }?.conditions == ["!(os(Linux))", "(canImport(Darwin))"])
        }

        @Test func `the suite declares a case of each name that runs the member's test, within the same clauses`() {
            let cases = Rule.Composition.Case.cases(in: [`Rule.Composition.Case Tests`.lens, `Rule.Composition.Case Tests`.base])
            let suite = Rule.Composition.suite(of: "optics", cases: [(module: "Lens_Tests", cases: cases)])
            #expect(suite.hasPrefix("\(Rule.Composition.mark)\n"))
            #expect(suite.contains("#if !canImport(ObjectiveC) && canImport(XCTest)\nimport XCTest\n@testable import Lens_Tests\n"))
            #expect(suite.contains("final class LensTests: XCTest::XCTestCase {\n"))
            #expect(suite.contains("    override class func setUp() { Lens_Tests::LensTests.setUp() }\n"))
            #expect(suite.contains("    override class func tearDown() { Lens_Tests::LensTests.tearDown() }\n"))
            #expect(
                suite.contains(
                    "    static nonisolated(unsafe) let testSet: (Lens_Tests::LensTests) -> () throws -> Swift.Void = XCTest::asyncTest(Lens_Tests::LensTests.testSet)\n"
                )
            )
            #expect(
                suite.contains(
                    "    #if (DEBUG)\n    func testDebug() throws { try __composed(Lens_Tests::LensTests.self, \"testDebug\", __LensTests.testDebug) }\n    #endif\n"
                )
            )
            #expect(suite.contains("#if (os(Linux))\n@MainActor\nprivate enum __LinuxTests {\n"))
            #expect(suite.hasSuffix("#endif\n"))
        }
    }

    extension `Rule.Composition.Case Tests`.Test.`Edge Case` {
        @Test func `a member with no XCTest case has a suite that declares nothing`() {
            let suite = Rule.Composition.suite(of: "optics", cases: [(module: "Lens_Tests", cases: [])])
            #expect(suite == "\(Rule.Composition.mark)\n// The tests of optics are in the products this target depends on.\n")
        }

        @Test func `a case of one name in two test modules takes its module's name`() {
            let found = [Rule.Composition.Case(name: "SharedTests", tests: [.init(name: "testOne")])]
            let suite = Rule.Composition.suite(of: "optics", cases: [(module: "A_Tests", cases: found), (module: "B_Tests", cases: found)])
            #expect(suite.contains("final class A_Tests_SharedTests: XCTest::XCTestCase {\n"))
            #expect(suite.contains("final class B_Tests_SharedTests: XCTest::XCTestCase {\n"))
            let own = [Rule.Composition.Case(name: "LensTests", tests: [])]
            let forwarded = Rule.Composition.forwarded([(module: "A_Tests", cases: found + own), (module: "B_Tests", cases: found)])
            #expect(forwarded.map(\.name) == ["A_Tests_SharedTests", "LensTests", "B_Tests_SharedTests"])
            #expect(forwarded.map(\.module) == ["A_Tests", "A_Tests", "B_Tests"])
        }

        @Test func `a class that inherits from itself through another is no case`() {
            let cases = Rule.Composition.Case.cases(in: ["class A: B { func testA() {} }\nclass B: A { func testB() {} }"])
            #expect(cases.isEmpty)
        }
    }

    extension `Rule.Composition.Case Tests`.Test.Integration {
        @Test func `the files a test target excludes declare no case`() throws {
            let root = try `Rule.Composition Tests`.Test.Integration.root()
            defer { try? root.delete.recursive() }
            let tests = File.Path("\(root.path)/prisms/Tests/Shared Tests")
            try File.Directory(File.Path("\(tests)/Apple")).create.recursive()
            try File(File.Path("\(tests)/PrismTests.swift")).write.atomic("final class PrismTests: \(`Rule.Composition.Case Tests`.root) { func testPrism() {} }\n")
            try File(File.Path("\(tests)/Apple/LensTests.swift")).write.atomic("final class LensTests: \(`Rule.Composition.Case Tests`.root) { func testLens() {} }\n")
            var prisms = `Rule.Composition Tests`.prisms()
            prisms.checkout = File.Directory(File.Path("\(root.path)/prisms"))
            prisms.manifest = .init(
                name: "prisms",
                toolsVersion: prisms.manifest.toolsVersion,
                targets: [.init(name: "Shared Tests", kind: .test, exclude: ["Apple"])]
            )
            let found = try Rule.Composition([prisms]).cases(of: prisms)
            #expect(found.flatMap(\.cases).map(\.name) == ["PrismTests"])
        }

        @Test func `the composition's test target for a member runs the XCTest cases of its test target's files`() throws {
            let root = try `Rule.Composition Tests`.Test.Integration.root()
            defer { try? root.delete.recursive() }
            let tests = File.Path("\(root.path)/prisms/Tests/Shared Tests")
            try File.Directory(tests).create.recursive()
            try File(File.Path("\(tests)/PrismTests.swift")).write.atomic("final class PrismTests: \(`Rule.Composition.Case Tests`.root) { func testPrism() {} }\n")
            var prisms = `Rule.Composition Tests`.prisms()
            prisms.checkout = File.Directory(File.Path("\(root.path)/prisms"))
            let composition = try Rule.Composition([prisms])
            try composition.write(into: File.Directory(File.Path("\(root.path)/fleet")))
            let suite = try Rule.Composition.text(at: File.Path("\(root.path)/fleet/Tests/prisms/prisms.swift"))
            #expect(suite == Rule.Composition.suite(of: "prisms", cases: try composition.cases(of: prisms)))
            #expect(suite.contains("@testable import Shared_Tests\n"))
            #expect(suite.contains("    func testPrism() throws { try __composed(Shared_Tests::PrismTests.self, \"testPrism\", __PrismTests.testPrism) }\n"))
        }
    }
#endif
