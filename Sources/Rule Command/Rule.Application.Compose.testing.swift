#if Command
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition

    extension Rule.Application.Compose {
        static func testing() async throws(Rule::Rule.Error) -> Version.Tools? {
            #if os(macOS)
                func ask(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String? {
                    let output = try await blocking { () throws(Rule::Rule.Error) -> Process.Output in
                        do throws(Process.Error) {
                            return try Process.Spawn.run(
                                .init(executable: "/usr/bin/xcrun", arguments: arguments, stdout: .pipe, stderr: .pipe)
                            )
                        } catch {
                            throw .process("cannot run xcrun \(arguments.joined(separator: " ")): \(error)")
                        }
                    }
                    guard output.status == .exited(code: 0) else { return nil }
                    return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
                }
                guard let answer = try await ask(["--sdk", "macosx", "--show-sdk-platform-path"]) else { return nil }
                let platform = Swift.String(answer.drop(while: \.isWhitespace).prefix { !$0.isNewline })
                var lowest: Version.Tools?
                for framework in ["XCTest", "Testing"] {
                    let binary = "\(platform)/Developer/Library/Frameworks/\(framework).framework/\(framework)"
                    guard let shown = try await ask(["vtool", "-show-build", binary]),
                        let found = Rule::Rule.Composition.minimum(inBuildCommands: shown)
                    else { continue }
                    lowest = max(lowest ?? found, found)
                }
                return lowest
            #else
                return nil
            #endif
        }
    }
#endif
