extension Rule.Source.Repair.Evidence {
    // swift-linter:disable:next raw concept
    // REASON: the file as the engine named it, the subject's root, / and the artifact's path, compared by that prefix and written to the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
    public typealias Edit = Lint.Rule.Repair.Edit<Swift.String, Swift.String>
}
