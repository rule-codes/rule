#if Command
    internal import File_System
    package import JSON
    package import Rule
    package import Source_Profile

    extension Rule.Source.Preparation.Tool {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("origin", Rule.Source.Preparation.Tool.Origin.coder),
                JSON.Member("digest", Rule::Rule.Source.Profile.Digest.coder)
            )

            package init() {}
        }
    }
#endif
