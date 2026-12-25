#if Command
    import Byte
    import Console
    import Environment
    import File_System
    import Kernel
    import Process
    import Process_Current
    import Rule

    extension Rule.Application.Version {
        static let interval: Swift.Int64 = 600

        package static func follow() {
            guard let asset = Release.asset, let path = Self.installed(), Self.held(at: path) == nil, Self.due() else {
                return
            }
            guard let commits = Release.commits(of: asset), let newest = commits.first, newest != Self.built,
                commits.dropFirst().contains(Self.built)
            else { return }
            do throws(Rule.Error) {
                try Release.install(asset, at: path)
            } catch {
                Console.Output.error("rule: built from \(Self.built.prefix(12)), behind main's release build \(newest.prefix(12)), and cannot take it: \(error)\n")
                return
            }
            Console.Output.error("rule: \(path) was built from \(Self.built.prefix(12)); it is now main's release build \(newest.prefix(12))\n")
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(executable: path, arguments: [Swift.String](Swift.CommandLine.arguments.dropFirst()))
                )
            } catch {
                Console.Output.error("rule: cannot run \(path) again: \(error)\n")
                Process.Exit.normal(1)
            }
            switch output.status {
            case .exited(let code): Process.Exit.normal(code)
            case .signaled(let signal), .stopped(let signal): Process.Exit.normal(128 + signal)
            }
        }

        package static func held(at path: Swift.String?) -> Swift.String? {
            guard Release.asset != nil else { return "the release holds no build for this platform" }
            guard Release.commit(Self.built) else { return "it was built without a commit" }
            guard Environment.read("CI") != "true" else { return "it runs in CI (CI=true)" }
            guard let path else { return "the path it was started by is not known" }
            guard !path.contains("/.build/") && !path.hasPrefix(".build/") else { return "it runs from a .build folder" }
            return nil
        }

        static func installed() -> Swift.String? {
            guard let first = Swift.CommandLine.arguments.first, !first.isEmpty else { return nil }
            if first.contains("/") { return first }
            for directory in (Environment.read("PATH") ?? "").split(separator: ":") where !directory.isEmpty {
                let path = "\(directory)/\(first)"
                if let file = Self.path(path), File.System.Stat.exists(at: file) { return path }
            }
            return nil
        }

        static func due() -> Swift.Bool {
            let base =
                Environment.read("XDG_CACHE_HOME").flatMap { $0.hasPrefix("/") ? $0 : nil }
                ?? Environment.read("HOME").map { "\($0)/.cache" }
            guard let base else { return true }
            let directory = "\(base)/rule"
            guard let folder = Self.path(directory), let stamp = Self.path("\(directory)/followed") else { return true }
            let now = Time.Instant.realtime().seconds
            do throws(Kernel.File.Stats.Error) {
                let last = try File.System.Stat.info(at: stamp, links: .unfollowed).times.modification.seconds
                if now - last < Self.interval && now >= last { return false }
            } catch {}
            do throws(File.System.Create.Directory.Error) {
                try File.System.Create.Directory.create(at: folder, intermediates: .created)
            } catch {}
            do throws(File.System.Write.Atomic.Error) {
                try File(stamp).write.atomic(contentsOf: [Byte]())
            } catch {}
            return true
        }

        static func path(_ text: Swift.String) -> File.Path? {
            do throws(Path::Path.Error) {
                return try File.Path(text)
            } catch {
                return nil
            }
        }
    }
#endif
