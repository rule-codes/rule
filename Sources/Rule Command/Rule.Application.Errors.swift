package import Command
import Console
import File_System
import Process
package import Rule

extension Rule.Application {
    package struct Errors: Sendable, Command::Command.`Protocol` {
        package init() {}
    }
}

extension Rule.Application.Errors {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "errors",
            abstract: "Name every compile error of the package in the current directory in one run, its tests included.",
            discussion: """
                Builds the sources and the tests in release, with every trait on, as rule codes test does. When that \
                build fails it builds each target by itself, from low to high, so that an error in one does not hide \
                the errors of the others. It prints one line for each error with its file and line, each error once, \
                and one line for each target it could not judge because a target below it does not compile. The last \
                line has the count and the seconds, with the part that went to the dependencies. The second package \
                of tests is judged too when Tests/Package.swift is there. The build's own output goes to standard \
                error. The exit status is 1 when there is an error, else 0.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> { .init {} }

    package mutating func run() async throws(Rule::Rule.Error) {
        var isClean = true
        for directory in [".", "Tests"] {
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path("\(directory)/Package.swift")) else { continue }
            let found = try await Found(in: directory)
            found.show()
            isClean = isClean && found.isClean
        }
        if !isClean { Process.Exit.normal(1) }
    }
}
