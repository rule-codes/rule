#if Command
    import Rule
    import Testing

    extension Rule.Module {
        @Suite struct Test {
            @Test(arguments: [
                ("Time", "Time"),
                ("Lens Macro (testable)", "Lens_Macro__testable_"),
                ("3D Systems", "_D_Systems"),
                ("3D Systems STL", "_D_Systems_STL"),
                ("12 a-b.c d", "_2_a_b_c_d"),
                ("9-7x", "__7x"),
                ("_D_Systems", "_D_Systems"),
            ])
            func `the module of a target is the name SwiftPM gives it`(target: Swift.String, module: Swift.String) {
                #expect(Rule.Module.name(of: target) == module)
            }
        }
    }
#endif
