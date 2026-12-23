#if Command
    import Rule
    import struct Swift.String

    extension Rule.CI.Validation.Pattern {
        struct Match {
            let range: Range<String.Index>
            let groups: [String?]
        }
    }

    extension Rule.CI.Validation.Pattern.Match {
        var whole: String { groups[0] ?? "" }
    }
#endif
