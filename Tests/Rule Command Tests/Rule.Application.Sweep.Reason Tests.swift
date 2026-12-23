#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Reason {
        @Suite struct Test {
            @Test
            func `a folder gives its results files by name, and a folder that does not exist gives none`() throws {
                let root = "/tmp/rule-reason-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Allocations.create(root)
                for name in ["results-2.jsonl", "results-1.jsonl", "timing-1.json", "plan.json"] {
                    try Rule.Application.Rename.write("", to: Rule.Application.Compose.path("\(root)/\(name)"))
                }
                let files = try Rule.Application.Sweep.Reason.files(["a.jsonl", "\(root)/", "\(root)/missing/"])
                #expect(files == ["a.jsonl", "\(root)/results-1.jsonl", "\(root)/results-2.jsonl"])
            }
        }
    }
#endif
