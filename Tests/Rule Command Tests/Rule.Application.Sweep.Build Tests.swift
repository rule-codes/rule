import Rule
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep.Build {
    @Suite struct Test {
        @Test
        func `the build copies the product and gives it to the owner only when one is named`() {
            let build = Rule.Application.Sweep.Build(product: "census", configuration: "debug")
            let plain = build.script(package: "/s/census-server", scratch: "/s/census-server/.build", into: "/o/census", owner: nil)
            #expect(plain.contains("swift build --package-path '/s/census-server' --scratch-path '/s/census-server/.build' -c debug"))
            #expect(plain.contains("--product 'census'"))
            #expect(plain.hasSuffix("/census\" '/o/census'"))
            let owned = build.script(package: "/s/census-server", scratch: "/tmp/build", into: "/o/census", owner: "1001:118")
            #expect(owned.hasSuffix("chown -R 1001:118 '/o/census' '/s/census-server'"))
        }
    }
}
