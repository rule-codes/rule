package import Rule

extension Rule.Source.Preparation {
    package struct Installation: Sendable {
        package let executable: Swift.String
        package let tool: Tool

        package init(executable: Swift.String, tool: Tool) {
            self.executable = executable
            self.tool = tool
        }
    }
}
