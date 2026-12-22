import Console
import Process
package import Rule

extension Rule.Application.Sweep {
    package struct Container: Sendable {
        package var image: Swift.String
        package var seccomp: Swift.String
        package var packages: [Swift.String]
        package var naming: Swift.Bool
        package var environment: [Swift.String]

        package init(
            image: Swift.String,
            seccomp: Swift.String = "",
            packages: [Swift.String] = ["libsqlite3-dev"],
            naming: Swift.Bool = true,
            environment: [Swift.String] = []
        ) {
            self.image = image
            self.seccomp = seccomp
            self.packages = packages
            self.naming = naming
            self.environment = environment
        }
    }
}

extension Rule.Application.Sweep.Container {
    package static let options = ["--container", "--seccomp"]

    package static let database = ["POSTGRES_HOST", "POSTGRES_PORT", "POSTGRES_USER", "POSTGRES_PASSWORD", "POSTGRES_DB"]

    package static let reports = ["libsqlite3-dev", "uuid-dev", "libssl-dev", "zlib1g-dev", "libcurl4-openssl-dev", "git"]

    package func run(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.Int32 {
        _ = try await Rule.Application.Sweep.Build.spawn(["docker", "pull", "-q", image])
        let inspected = try await Rule.Application.Sweep.Lint.run(["docker", "image", "inspect", "--format", "{{index .RepoDigests 0}}", image])
        let digest = inspected.code == 0 ? Rule.Application.Sweep.Build.word(inspected.out) : ""
        let folder = try Rule.Application.Conformances.absolute(".")
        let program = try Rule.Application.Conformances.absolute("/proc/self/exe")
        let owner = try await Rule.Application.Sweep.Build.owner()
        return try await Rule.Application.Sweep.Build.spawn(
            docker(folder: folder, program: program, owner: owner, arguments: Self.inside(arguments, image: naming ? (digest.isEmpty ? image : digest) : nil))
        )
    }

    package static func inside(_ arguments: [Swift.String], image: Swift.String?) -> [Swift.String] {
        var kept: [Swift.String] = []
        guard !arguments.isEmpty else { return [] }
        var index = arguments.index(after: arguments.startIndex)
        var named = false
        while index < arguments.endIndex {
            let argument = arguments[index]
            index = arguments.index(after: index)
            if options.contains(argument) {
                if index < arguments.endIndex { index = arguments.index(after: index) }
                continue
            }
            if options.contains(where: { argument.hasPrefix("\($0)=") }) { continue }
            if argument == "--image" || argument.hasPrefix("--image=") { named = true }
            kept.append(argument)
        }
        guard let image, !named else { return kept }
        return kept + ["--image", image]
    }

    package func docker(folder: Swift.String, program: Swift.String, owner: Swift.String, arguments: [Swift.String]) -> [Swift.String] {
        var command = ["docker", "run", "--rm"]
        if !seccomp.isEmpty { command += ["--security-opt", "seccomp=\(seccomp)"] }
        if !environment.isEmpty { command += ["--network", "host"] + environment.flatMap { ["-e", $0] } }
        command += ["-v", "\(folder):\(folder)", "-w", folder]
        if !program.hasPrefix("\(folder)/") { command += ["-v", "\(program):\(program):ro"] }
        let script = [
            "apt-get update -qq && apt-get install -y -qq \(packages.joined(separator: " ")) > /dev/null",
            "git config --global --add safe.directory '*'",
            "status=0; \"$0\" \"$@\" || status=$?",
            "chown -R \(owner) '\(folder)'",
            "exit $status",
        ]
        return command + [image, "bash", "-ec", script.joined(separator: "\n"), program] + arguments
    }
}
