#if Command
    internal import File_System
    package import JSON
    internal import Product_Macro
    package import Rule
    package import Source_Profile

    extension Rule.Source.Preparation {
        @Memberwise
        package struct Tool: Sendable {
            package let origin: Origin
            package let digest: Rule::Rule.Source.Profile.Digest
        }
    }

    extension Rule.Source.Preparation.Tool {
    }

    extension Rule.Source.Preparation.Tool: JSON.Coded {
        package static var coder: Coder { Coder() }
    }
#endif
