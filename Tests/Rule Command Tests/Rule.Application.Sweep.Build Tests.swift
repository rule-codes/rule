#if Command
    import File_System
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Build {
        @Suite struct Test {
            @Test
            func `the build copies the product and gives it to the owner only when one is named`() {
                let build = Rule.Application.Sweep.Build(product: "census", configuration: "debug")
                let plain = build.script(package: "/s/census-server", scratch: "/s/census-server/.build", into: "/o/census", owner: nil)
                #expect(plain.contains("swift build --package-path '/s/census-server' --scratch-path '/s/census-server/.build' -c debug --enable-all-traits"))
                #expect(plain.contains("--product 'census'"))
                #expect(plain.hasSuffix("/census\" '/o/census'"))
                let owned = build.script(package: "/s/census-server", scratch: "/tmp/build", into: "/o/census", owner: "1001:118")
                #expect(owned.hasSuffix("chown -R 1001:118 '/o/census' '/s/census-server'"))
            }

            @Test(.timeLimit(.minutes(1)))
            func `the destination makes the folder and leaves the file to the copy`() throws {
                let root = "/tmp/rule-sweep-build-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
                defer { Rule.Application.Sweep.remove(root) }
                let (folder, file) = try Rule.Application.Sweep.Build.destination("\(root)/out/rule")
                #expect(folder.hasSuffix("/out"))
                #expect(file == "\(folder)/rule")
                #expect(File(try Rule.Application.Compose.path(folder)).stat.isDirectory)
                #expect(!File(try Rule.Application.Compose.path(file)).stat.isDirectory)
            }
        }
    }
#endif
