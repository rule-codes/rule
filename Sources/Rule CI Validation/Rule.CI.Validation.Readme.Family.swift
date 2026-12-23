#if Command
    import Rule

    import struct Swift.String

    extension Rule.CI.Validation.Readme {
        package enum Family: String, CaseIterable, CustomStringConvertible, Sendable {
            case free = "A"
            case process = "C"
            case package = "E"
            case placeholder = "F"
            case profile = "G"
            case vendored = "vendored-upstream"
        }
    }

    extension Rule.CI.Validation.Readme.Family {
        package var description: String { rawValue }

        package var isExempt: Bool { self == .vendored }

        package var meaning: String {
            switch self {
            case .free: "a README of its own shape, held only to the checks every README has"
            case .process: "the README of a repository that holds a process, not a package"
            case .package: "the README of a package"
            case .placeholder: "the README of a repository that holds nothing yet, or nothing any more"
            case .profile: "the profile page of an organization"
            case .vendored: "an exemption: the README is an upstream's own text, and no check reads it"
            }
        }

        package var choice: String {
            switch self {
            case .free:
                "Choose it only when none of the other families fits."

            case .process:
                "Choose it for shared workflows, configuration or instructions, which nobody installs."

            case .package:
                "Choose it for every repository whose Package.swift offers a product, a fork included."

            case .placeholder:
                "Choose it for a reserved name or a retired repository. Its README may be absent; one that is there "
                    + "holds a title and a status, one of: "
                    + Rule.CI.Validation.Readme.statusValues.sorted().joined(separator: ", ") + "."

            case .profile:
                "Choose it for a repository named .github, which holds profile/README.md."

            case .vendored:
                "Choose it only for a copy of other people's code whose README stays as its author wrote it."
            }
        }

        package static var help: String {
            allCases.map { "\($0): \($0.meaning). \($0.choice)" }.joined(separator: "\n")
        }
    }
#endif
