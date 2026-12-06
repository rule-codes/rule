import Command
import Rule_Model
import Testing

import struct Swift.String

@testable import Rule_Command

@Test
func `a counted suite is release-only and calls a counter's measure`() {
    let counted = """
        #if (os(macOS) || os(Linux)) && !DEBUG
            @Suite(.serialized)
            struct Performance {
                static func count(_ body: () -> Void) -> UInt {
                    Linux.Memory.Allocation.Count.measure(body).calls.rawValue
                }
            }
        #endif
        """
    #expect(Rule.Application.Allocations.isCountedSuite(counted))
    #expect(Rule.Application.Allocations.suite(in: counted) == "Performance")

    let counter = """
        #if canImport(Darwin)
            let measured = Darwin.Memory.Allocation.Count.measure {}
        #endif
        """
    #expect(!Rule.Application.Allocations.isCountedSuite(counter))
    #expect(!Rule.Application.Allocations.isCountedSuite("import Testing\n"))
}

@Test
func `only passed tests are counted from swift-testing's output`() {
    let output = """
        Test "a digest makes no allocation" passed after 0.001 seconds.
        Test "hex makes one allocation" failed after 0.001 seconds.
        Suite Performance passed after 0.005 seconds.
        Test run with 2 tests in 1 suite passed after 0.005 seconds.
        """
    #expect(Rule.Application.Allocations.passed(in: output) == 1)
}

@Test
func `allocations takes --check`() throws {
    let command = try Command.parse(Rule.Application.Allocations.self, from: ["--check"], initial: .init())
    #expect(command.check)
    #expect(!command.lines)
}
