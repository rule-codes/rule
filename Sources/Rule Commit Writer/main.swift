import Byte
import File_System
import Process

let arguments = [Swift.String](Swift.CommandLine.arguments.dropFirst())
guard arguments.count == 2 else {
    print("usage: Rule Commit Writer <commit> <output>")
    Process.Exit.normal(2)
}
let text = """
    #if Command
        import Rule

        extension Rule.Application.Version {
            /// The commit of rule-codes/rule this rule was built from; empty when the build found no commit.
            static let built: Swift.String = "\(arguments[0])"
        }
    #endif

    """
let output: File.Path
do throws(Path::Path.Error) {
    output = try File.Path(arguments[1])
} catch {
    print("Rule Commit Writer: \(arguments[1]) is not a path: \(error)")
    Process.Exit.normal(1)
}
do throws(File.System.Write.Atomic.Error) {
    try File(output).write.atomic(contentsOf: Swift.Array(text.utf8).map(Byte.init(bitPattern:)))
} catch {
    print("Rule Commit Writer: cannot write \(output): \(error)")
    Process.Exit.normal(1)
}
