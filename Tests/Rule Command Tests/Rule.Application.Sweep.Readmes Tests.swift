#if Command
    import File_System
    import JSON
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Sweep.Readmes Tests` {
        @Test(.timeLimit(.minutes(1)))
        func `a README the generator changed is committed to main and judged by the next sweep, and only a refused or a person's one is red`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-readmes-tests", key: "", suffix: "")
            let root = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-readmes-"))"
            defer { Rule.Application.Sweep.remove(root) }
            let site = "\(root)/site"
            let work = "\(root)/work"
            try Rule.Application.Compose.make("\(work)/readmes")
            var heads: [Swift.String: Swift.String] = [:]
            for name in ["changed", "green", "moved", "person"] {
                heads[name] = try await Rule.Application.Sweep.Push.Test.remote(name, site: site, scratch: "\(root)/scratch")
            }
            heads["refused"] = Swift.String(repeating: "1", count: 40)
            for name in ["changed", "moved", "refused"] {
                try Rule.Application.Compose.write("# \(name)\n\nLicence: AGPL.\n", at: "\(work)/readmes/\(name).md")
            }
            try Rule.Application.Compose.write("moved\n", at: "\(root)/scratch/moved/Fixture.txt")
            _ = try await Rule.Application.Sweep.Push.Test.git(["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qam", "moved"], at: "\(root)/scratch/moved")
            _ = try await Rule.Application.Sweep.Push.Test.git(["push", "-q", "\(site)/rule-codes/moved", "main"], at: "\(root)/scratch/moved")
            let lines = heads.sorted { $0.key < $1.key }.map { name, sha in
                let count = name == "green" ? 0 : 1
                return #"{"name":"\#(name)","owner":"rule-codes","sha":"\#(sha)","state":"\#(count == 0 ? "green" : "red")","detail":"README-GENERATED \#(count)","#
                    + #""README-GENERATED":\#(count),"README-INTERFACE-STALE":0,"README-NOTICE":0}"#
            }
            try Rule.Application.Compose.write(lines.joined(separator: "\n") + "\n", at: "\(work)/readme-1.jsonl")

            var command = Rule.Application.Sweep.Readmes(work: work, site: "file://\(site)", run: "https://run")
            try await command.run()

            let after = try Rule.Application.Sweep.lines("\(work)/readme-1.jsonl")
            #expect(after.map { Swift.String($0["name"]) } == ["changed", "green", "moved", "person", "refused"])
            #expect(after.map { Swift.String($0["state"]) } == ["notrun", "green", "notrun", "red", "red"])
            let changed = "\(site)/rule-codes/changed"
            let main = try await Rule.Application.Sweep.Push.Test.git(["rev-parse", "main"], at: changed)
            #expect(Swift.String(after[0]["detail"]).contains(main.prefix(9)))
            #expect(try await Rule.Application.Sweep.Push.Test.git(["rev-parse", "main^"], at: changed) == heads["changed"])
            #expect(try await Rule.Application.Sweep.Push.Test.git(["log", "-1", "--format=%s", "main"], at: changed) == "Write README.md again (generated)")
            let body = try await Rule.Application.Sweep.Lint.run(["git", "-C", changed, "log", "-1", "--format=%b", "main"]).out
            #expect(body.contains("https://run\n[skip ci]"))
            let files = try await Rule.Application.Sweep.Lint.run(["git", "-C", changed, "diff", "--name-only", "main^", "main"]).out
            #expect(files == "README.md\n")
            let written = try await Rule.Application.Sweep.Lint.run(["git", "-C", changed, "show", "main:README.md"]).out
            #expect(written == "# changed\n\nLicence: AGPL.\n")
            #expect(Swift.String(after[2]["detail"]).contains("main moved"))
            #expect(try await Rule.Application.Sweep.Push.Test.git(["log", "-1", "--format=%s", "main"], at: "\(site)/rule-codes/moved") == "moved")
            #expect(try await Rule.Application.Sweep.Push.Test.git(["log", "-1", "--format=%s", "main"], at: "\(site)/rule-codes/person") == "first")
            #expect(Swift.String(after[4]["detail"]).contains("the generated README was not taken"))
            #expect(Swift.Int(after[4]["README-GENERATED"]) == 1)
        }
    }
#endif
