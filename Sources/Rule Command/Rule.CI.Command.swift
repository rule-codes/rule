#if Command
    package import Command
    import File_System
    import Package_Manager
    import Package_Manager_Model
    package import Rule
    import Rule_CI_Validation
    import Rule_Repository_Policy

    import struct Swift.String

    extension Rule.CI {
        package struct Command: Sendable, Command::Command.`Protocol` {
            package var arguments: [Swift.String]

            package init(arguments: [Swift.String] = []) { self.arguments = arguments }
        }
    }

    extension Rule.CI.Command {

        package static var configuration: Command::Command.Configuration {
            .init(
                name: "ci",
                abstract: "Operate the reabsorbed Rule.CI domain.",
                discussion: Source.usage
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.arguments,
                    name: "arguments",
                    placeholder: "ci-arguments",
                    arity: .atLeast(0),
                    help: .init(abstract: "Arguments forwarded to the CI family grammar.")
                )
            }
        }

        package mutating func run() async throws(Rule.Error) {
            await Rule.CI.Command.execute(arguments)
        }
    }

    extension Rule.CI.Command {
        static func package(_ arguments: [Swift.String]) async {
            guard let operation = arguments.first else {
                refuse("package requires validate")
            }
            let rest = Array(arguments.dropFirst())
            switch operation {
            case "validate": await packageValidate(rest)

            default: refuse("package requires validate")
            }
        }

        private static func packageValidate(_ arguments: [Swift.String]) async {
            let root = value("--root", in: arguments)
            guard let repository = Rule::Rule.Repository.Slug(value("--repository", in: arguments)), !root.isEmpty else {
                refuse("package validate requires --repository and --root")
            }
            let stated = value("--class", in: arguments)
            if Rule.Kind.library(stated) {
                refuse("package validate takes no --class \(stated): census computes or states a library's class")
            }

            let manifest: Rule.Repository.Policy.Manifest
            do throws(Rule.Repository.Policy.Manifest.Error) {
                manifest = try Rule.Repository.Policy.Manifest.read(at: root)
            } catch {
                refuse("package validate could not read root")
            }
            var refused = false
            for finding in Rule.Repository.Policy.Branch.findings(
                in: manifest.dependencies,
                organizations: [Rule.organization]
            ) {
                refused = true
                print(
                    "\(repository)\tBRANCH-PIN-001\t\(finding.document): `\(finding.url.text)` "
                        + "pinned to branch \"\(finding.branch)\"; Rule dependencies use main"
                )
            }

            let identityFindings: [Package.Manifest.Identity.Conflict.Finding]
            do throws(Package.Manifest.Identity.Conflict.Error) {
                identityFindings = try manifest.findings(identityOf: repository)
            } catch {
                refuse("package validate could not read Package.resolved: \(error)")
            }
            for finding in identityFindings {
                switch finding.disposition {
                case .fatal:
                    refused = true
                    print("\(repository)\tIDENTITY-CONFLICT\t\(identityMessage(finding))")

                case .stalePin:
                    print("\(repository)\tIDENTITY-CONFLICT-STALE-PIN\t\(identityMessage(finding))")
                }
            }

            let directory: File.Directory
            do throws(File.Path.Error) {
                directory = try File.Directory(validating: root)
            } catch {
                refuse("package validate could not evaluate manifest: \(error)")
            }
            let evaluation: Package.Manifest.Evaluation
            do throws(Package.Manager.Error) {
                evaluation = try Package.Manager().evaluation(at: directory)
            } catch {
                refuse("package validate could not evaluate manifest: \(error)")
            }
            for finding in Rule.Repository.Policy.Support.findings(in: evaluation) {
                print(
                    "\(repository)\tTEST-SUPPORT-INTEGRITY\t\(finding.target) depends on "
                        + "non-support target \(finding.dependency)"
                )
            }

            do throws(Rule.Repository.Policy.Symlink.Error) {
                for finding in try Rule.Repository.Policy.Symlink.findings(at: root) {
                    print("\(repository)\tBROKEN-SYMLINK\t\(finding.path)")
                }
            } catch {
                refuse("package validate could not evaluate symbolic links: \(error)")
            }

            let row: Rule.Inventory.Row?
            do throws(Rule.Error) {
                row = try await Rule.Inventory.obtain(value("--inventory", in: arguments))["\(repository)"]
            } catch {
                refuse("package validate could not read rule.codes' inventory: \(error)", status: status(of: error))
            }
            if let row, let message = Rule.Repository.Policy.Baseline.finding(in: row) {
                refused = true
                print("\(repository)\tFORK-BASELINE\t\(message)")
            }

            do throws(Rule.CI.Validation.Defect) {
                let tracked = try Rule.CI.Validation.Index.paths(in: root)
                let kind = row?.kind ?? stated
                for finding in Rule.Repository.Policy.Index.findings(in: tracked, repository: repository, class: kind) {
                    if finding.refuses { refused = true }
                    print("\(repository)\t\(finding.code)\t\(finding.message)")
                }
            } catch {
                refuse("package validate could not read the tracked paths: \(error)")
            }
            if readmeFindings(repository: repository, root: root, family: row?.readme) { refused = true }

            if refused { terminate(1) }
        }

        private static func readmeFindings(
            repository: Rule::Rule.Repository.Slug,
            root: Swift.String,
            family: Swift.String?
        ) -> Swift.Bool {
            do throws(Rule.CI.Validation.Defect) {
                let subject = Rule.CI.Validation.Subject(repository: repository, root: root)
                let findings = try Rule.CI.Validation.Readme(family: family).findings(in: subject)
                for finding in findings { print(finding.tsv) }
                return !findings.isEmpty
            } catch {
                refuse("could not read the README: \(error)")
            }
        }

        private static func identityMessage(
            _ finding: Package.Manifest.Identity.Conflict.Finding
        ) -> Swift.String {
            let locations = Dictionary(grouping: finding.entries, by: \.location)
                .sorted { $0.key < $1.key }
                .map { location, entries in
                    let documents = entries.map(\.document).sorted().joined(separator: ", ")
                    return "\(location) [\(documents)]"
                }
                .joined(separator: "; ")
            return "identity '\(finding.identity)' has distinct canonical locations: \(locations)"
        }
    }
#endif
