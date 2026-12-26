#if Command && !os(Windows)
    import File_System
    import JSON
    import Rule
    import Rule_Composition
    import Sweep
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Part.Run {
        @Suite struct Test {
            static func results(of script: Swift.String, silence: Swift.Int = 900) async throws -> [Swift.String: Sweep::Sweep.Result] {
                let work = "/tmp/rule-sweep-part-\(Swift.Int.random(in: 0..<1_000_000_000))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make("\(work)/logs")
                try Rule.Application.Compose.make("\(work)/composed/logs")
                try Rule.Application.Compose.write(
                    #"{"parts":[{"id":"linux-1","tested":["alpha","beta"],"members":["alpha","beta"],"files":2}]}"#,
                    at: "\(work)/plan.json"
                )
                try Rule.Application.Compose.write(#"[{"name":"alpha","sha":""},{"name":"beta","sha":""}]"#, at: "\(work)/heads.json")
                try Rule.Application.Compose.write(
                    #"[{"name":"alpha","files":1,"deps":[]},{"name":"beta","files":1,"deps":[]}]"#,
                    at: "\(work)/graph.json"
                )
                try Rule.Application.Compose.write(
                    """
                    both=; case "$*" in *fleet/alpha*fleet/beta*) both=1 ;; esac
                    name=beta; case "$*" in *fleet/alpha*) name=alpha ;; esac
                    \(script)
                    printf '{"name":"%s","state":"red","detail":"its sources do not compile: %s"}\\n' $name $name > composed/results.jsonl
                    exit 1
                    """,
                    at: "\(work)/compose.sh"
                )
                try Rule.Application.Compose.write("#!/bin/sh\nexec /bin/sh \(work)/compose.sh \"$@\"\n", at: "\(work)/rule")
                try File.System.Metadata.Permissions.set(.executable, at: try Rule.Application.Compose.path("\(work)/rule"))
                var run = try Rule.Application.Sweep.Part.Run(.init(part: "linux-1", work: work, rule: "\(work)/rule", platform: "linux", silence: silence))
                try await run.divide(fleet: "\(work)/fleet", logs: "\(work)/logs")
                return Swift.Dictionary(uniqueKeysWithValues: run.results.map { ($0.name, $0) })
            }

            @Test
            func `a part whose build is killed is divided, and each half has a result of its own`() async throws {
                let results = try await Self.results(
                    of: #"""
                        if [ -n "$both" ]; then
                            for name in alpha beta; do printf '{"name":"%s","state":"notrun","detail":"the build was killed (round 1); it may have run out of memory"}\n' $name; done > composed/results.jsonl
                            exit 1
                        fi
                        """#
                )
                #expect(results.mapValues(\.detail) == ["alpha": "its sources do not compile: alpha", "beta": "its sources do not compile: beta"])
            }

            @Test
            func `a part whose build stalls is divided, and each half has a result of its own`() async throws {
                let results = try await Self.results(of: #"if [ -n "$both" ]; then sleep 60; fi"#, silence: 4)
                #expect(results.mapValues(\.detail) == ["alpha": "its sources do not compile: alpha", "beta": "its sources do not compile: beta"])
            }

            @Test
            func `a fork left out of the graph of its part is built after the others`() async throws {
                let results = try await Self.results(
                    of: #"""
                        if [ -n "$both" ]; then
                            printf '{"name":"alpha","state":"red","detail":"a"}\n{"name":"beta","state":"notrun","detail":"it cannot stand in one graph with the packages beside it: x"}\n' > composed/results.jsonl
                            exit 1
                        fi
                        """#
                )
                #expect(results.mapValues(\.detail) == ["alpha": "a", "beta": "its sources do not compile: beta"])
            }

            @Test
            func `a package whose every test file is for another platform has that as its reason`() throws {
                let root = "/tmp/rule-sweep-elsewhere-\(Swift.Int.random(in: 0..<1_000_000_000))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Compose.make("\(root)/Tests/Box Tests")
                try Rule.Application.Compose.write(#".testTarget(name: "Box Tests")"#, at: "\(root)/Package.swift")
                #expect(try !Rule.Application.Sweep.Part.Run.isElsewhere(root, on: "linux"))
                try Rule.Application.Compose.write("#if os(Windows)\n    import Testing\n#endif\n", at: "\(root)/Tests/Box Tests/Box Tests.swift")
                #expect(try Rule.Application.Sweep.Part.Run.isElsewhere(root, on: "linux"))
                #expect(try !Rule.Application.Sweep.Part.Run.isElsewhere(root, on: "windows"))
                try Rule.Application.Compose.write("import Testing\n", at: "\(root)/Tests/Box Tests/Lid Tests.swift")
                #expect(try !Rule.Application.Sweep.Part.Run.isElsewhere(root, on: "linux"))
            }
        }
    }
#endif
