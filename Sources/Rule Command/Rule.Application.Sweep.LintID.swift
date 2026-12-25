#if Command
    package import Command
    import Console
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        package struct LintID: Sendable, Command::Command.`Protocol` {
            package var tree: Swift.String

            package init(tree: Swift.String = "") {
                self.tree = tree
            }
        }
    }

    extension Rule.Application.Sweep.LintID {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "lint-id",
                abstract: "Print the id of rule's lint rules at a commit of rule.",
                discussion: """
                    The id is a hash over the files that decide a finding: the lint rules, the source tools with their \
                    settings and versions, and the manifest. Two commits of rule that lint alike print the same id. The \
                    <tree> file is the output of `git ls-tree -r <commit>` in a checkout of rule. The exit status is 0 \
                    when the id is printed, 2 when the file could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.tree,
                    name: .long(.literal("tree")),
                    placeholder: "file",
                    help: .init(abstract: "The output of git ls-tree -r for a commit of rule.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let listing = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(tree))
                print(Rule::Rule.Sweep.Lint.Identity.id(listing: listing))
            } catch {
                Console.Output.error("rule codes sweep lint-id: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
