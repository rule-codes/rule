#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Container {
        @Suite struct Test {
            @Test
            func `the run inside keeps the arguments less the program and the container's options`() {
                let given = ["tool/rule", "codes", "sweep", "part", "p1", "--container", "swift:6.4", "--seccomp=s.json", "--work", "work"]
                #expect(Rule.Application.Sweep.Container.inside(given, image: "swift@sha256:1") == ["codes", "sweep", "part", "p1", "--work", "work", "--image", "swift@sha256:1"])
                #expect(Rule.Application.Sweep.Container.inside(given + ["--image", "mine"], image: "swift@sha256:1").suffix(2) == ["--image", "mine"])
                #expect(Rule.Application.Sweep.Container.inside(given, image: nil).last == "work")
                #expect(Rule.Application.Sweep.Container.inside([], image: nil).isEmpty)
            }

            @Test
            func `a database's variables go into the container, which then has the host's network`() {
                let database = Rule.Application.Sweep.Container(image: "swift:6.4", environment: ["POSTGRES_HOST", "POSTGRES_DB"])
                let command = database.docker(folder: "/w", program: "/w/rule", owner: "0:0", arguments: [])
                #expect(command[3..<9] == ["--network", "host", "-e", "POSTGRES_HOST", "-e", "POSTGRES_DB"])
                let none = Rule.Application.Sweep.Container(image: "swift:6.4").docker(folder: "/w", program: "/w/rule", owner: "0:0", arguments: [])
                #expect(!none.contains("--network"))
            }

            @Test
            func `the container gets the database's variables and GITHUB_ACTIONS, each only when the sweep has it`() {
                let hosted = Rule.Application.Sweep.Container.passed { ["POSTGRES_HOST", "GITHUB_ACTIONS", "HOME"].contains($0) }
                #expect(hosted == ["POSTGRES_HOST", "GITHUB_ACTIONS"])
                #expect(Rule.Application.Sweep.Container.passed { _ in false }.isEmpty)
                let container = Rule.Application.Sweep.Container(image: "swift:6.4", environment: ["GITHUB_ACTIONS"])
                let command = container.docker(folder: "/w", program: "/w/rule", owner: "0:0", arguments: [])
                #expect(command[3..<5] == ["-e", "GITHUB_ACTIONS"])
                #expect(!command.contains("--network"))
            }

            @Test
            func `the reports' container has the seccomp profile the command was given`() {
                let reports = Rule.Application.Sweep.Reports(container: "swift:6.4", seccomp: "s.json")
                let command = reports.contained(environment: []).docker(folder: "/w", program: "/w/rule", owner: "0:0", arguments: [])
                #expect(command[3..<5] == ["--security-opt", "seccomp=s.json"])
                #expect(Rule.Application.Sweep.Container.inside(["rule", "--seccomp", "s.json", "reports"], image: nil) == ["reports"])
            }

            @Test
            func `a part's container leaves the machine a sixth of its memory, so that a build that needs more is killed and not the machine`() throws {
                let room = try #require(Rule.Application.Sweep.Container.Room(meminfo: "MemTotal:       16000002 kB\nMemFree: 1 kB\nSwapTotal:      18000000 kB\n"))
                #expect(room == .init(memory: 13_333_335, total: 31_333_335))
                let command = Rule.Application.Sweep.Container(image: "swift:6.4", room: room).docker(folder: "/w", program: "/w/rule", owner: "0:0", arguments: [])
                #expect(command[3..<7] == ["--memory", "13333335k", "--memory-swap", "31333335k"])
                #expect(Rule.Application.Sweep.Container.Room(meminfo: "MemTotal: 6 kB")?.total == 5)
                #expect(Rule.Application.Sweep.Container.Room(meminfo: "") == nil)
            }

            @Test
            func `the container mounts the folder and the program at their own paths and gives the files back`() {
                let container = Rule.Application.Sweep.Container(image: "swift:6.4", seccomp: ".github/docker/seccomp.json")
                let command = container.docker(folder: "/w", program: "/t/rule", owner: "1001:118", arguments: ["codes", "sweep"])
                #expect(command.prefix(5) == ["docker", "run", "--rm", "--security-opt", "seccomp=.github/docker/seccomp.json"])
                #expect(command.contains("/w:/w"))
                #expect(command.contains("/t/rule:/t/rule:ro"))
                #expect(command.suffix(3) == ["/t/rule", "codes", "sweep"])
                let script = command[command.count - 4]
                #expect(script.contains("install -y -qq libsqlite3-dev"))
                #expect(script.contains("chown -R 1001:118 '/w'"))
                #expect(script.hasSuffix("exit $status"))
                let inside = container.docker(folder: "/w", program: "/w/tool/rule", owner: "0:0", arguments: [])
                #expect(!inside.contains("/w/tool/rule:/w/tool/rule:ro"))
            }
        }
    }
#endif
