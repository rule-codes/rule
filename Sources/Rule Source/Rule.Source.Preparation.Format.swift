#if Command
    package import Rule
    package import Source_Profile

    extension Rule.Source.Preparation {
        package struct Format: Sendable {
            package let executable: Swift.String
            package let tool: Rule::Rule.Source.Profile.Digest
            package let xcode: Swift.String?

            package init(
                executable: Swift.String,
                tool: Rule::Rule.Source.Profile.Digest,
                xcode: Swift.String? = nil
            ) {
                self.executable = executable
                self.tool = tool
                self.xcode = xcode
            }
        }
    }
#endif
