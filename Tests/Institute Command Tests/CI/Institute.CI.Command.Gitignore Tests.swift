import Institute_CI_Model
import Institute_Command
public import Institute_Model
import Testing

@testable import Institute_CI_Canon

// This suite owns the generator's argument grammar and rendering seam.
enum `Institute.CI.Command.Gitignore Tests` {}

extension `Institute.CI.Command.Gitignore Tests` {
    @Suite
    struct Test {
        static let terminator = Institute.CI.Canon.Gitignore.terminator
        static let canon =
            "# CANONICAL\n/*\n!/Sources/\n"
            + Institute.CI.Canon.Gitignore.Capability.block
            + "\(terminator)\n"

        @Suite
        struct Unit {
            @Test func `render command parses exact policy inputs`() throws {
                #expect(
                    try Institute.CI.Command.Gitignore.parse([
                        "render-gitignore", "--canon", "canon.txt", "--target", ".gitignore",
                    ]) == .render(canon: "canon.txt", target: ".gitignore")
                )
            }

            @Test func `renderer emits only complete canonical bytes`() throws {
                let rendered = try Institute.CI.Command.Gitignore.render(
                    canon: `Institute.CI.Command.Gitignore Tests`.Test.canon,
                    target: "# tail\n"
                )
                #expect(rendered == `Institute.CI.Command.Gitignore Tests`.Test.canon)
                #expect(!rendered.contains("# tail"))
            }
        }

        @Suite
        struct `Edge Case` {
            @Test func `malformed command refuses before evaluation`() {
                #expect(
                    throws: Institute.CI.Command.Gitignore.Error
                        .missingRequiredArgument("--canon")
                ) {
                    _ = try Institute.CI.Command.Gitignore.parse([
                        "render-gitignore", "--target", ".gitignore",
                    ])
                }
            }
        }
    }
}
