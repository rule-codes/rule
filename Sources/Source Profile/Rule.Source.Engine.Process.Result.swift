extension Rule.Source.Engine.Process {
    package struct Result: Sendable {
        package let status: Swift.Int32
        package let output: Swift.String
        package let diagnostics: Swift.String

        package init(status: Swift.Int32, output: Swift.String, diagnostics: Swift.String) {
            self.status = status
            self.output = output
            self.diagnostics = diagnostics
        }
    }
}
