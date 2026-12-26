#if Command
    internal import Rule

    extension Rule.Fork.Input {
        package enum Program {}
    }

    extension Rule.Fork.Input.Program {
        package static let name = "Same"

        package static let support = "Rule.Same.swift"

        package static func manifest(
            of package: Swift.String,
            named identity: Swift.String,
            products: [Swift.String],
            traits: [Swift.String]? = nil
        ) -> Swift.String {
            let asked = traits.map { ", traits: [\($0.map(\.debugDescription).joined(separator: ", "))]" } ?? ""
            let (tools, mode) = traits == nil ? ("5.9", "") : ("6.1", ",\n    swiftLanguageModes: [.v5]")
            let taken = products.map { ".product(name: \($0.debugDescription), package: \(identity.debugDescription))" }.joined(separator: ", ")
            return """
                // swift-tools-version: \(tools)

                import PackageDescription

                let package = Package(
                    name: "same",
                    platforms: [.macOS("27.0")],
                    dependencies: [.package(path: \(package.debugDescription)\(asked))],
                    targets: [.executableTarget(name: "\(name)", dependencies: [\(taken)], path: "Sources")]\(mode)
                )

                """
        }

        package static func names(_ kind: Swift.String, in output: Swift.String) -> [Swift.String] {
            output.split(separator: "\n").filter { $0.hasPrefix("\(kind)\t") }.map { Swift.String($0.dropFirst(kind.count + 1)) }
        }

        package static let source = #"""
            import Dispatch
            import Foundation

            struct Random: RandomNumberGenerator {
                var state: UInt64

                init(seed: UInt64) { state = seed }

                mutating func next() -> UInt64 {
                    state &+= 0x9E37_79B9_7F4A_7C15
                    var mixed = state
                    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
                    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
                    return mixed ^ (mixed >> 31)
                }

                mutating func number(_ range: ClosedRange<Int>) -> Int {
                    range.lowerBound + Int(next() % UInt64(range.upperBound - range.lowerBound + 1))
                }

                mutating func chance(_ percent: Int) -> Bool { number(1...100) <= percent }

                mutating func pick<Choices: RandomAccessCollection>(_ choices: Choices) -> Choices.Element {
                    choices[choices.index(choices.startIndex, offsetBy: number(0...(choices.count - 1)))]
                }
            }

            struct Refusal: Error {
                let given: [String]
                let error: any Error
            }

            struct Same<Input> {
                let make: (inout Random) -> Input
                let show: (Input) -> String
                var causes: [(name: String, without: (Input) -> Input)] = []
                let operations: [(name: String, run: (Input) throws -> String)]

                func input(_ number: Int, seed: UInt64) -> Input {
                    var random = Random(seed: seed &* 0x2545_F491_4F6C_DD1D &+ UInt64(number))
                    random = Random(seed: random.next())
                    return make(&random)
                }

                func run(_ arguments: [String] = CommandLine.arguments) {
                    // A stop is an answer here. A core limit of 1 makes the kernel start no crash reporter
                    // for it, which on a hosted runner costs more than all the rest of the run.
                    #if canImport(Glibc)
                        var core = rlimit(rlim_cur: 1, rlim_max: 1)
                        _ = setrlimit(__rlimit_resource_t(RLIMIT_CORE.rawValue), &core)
                    #elseif canImport(Darwin)
                        // macOS starts its reporter for a process that such a signal ends, whatever the core limit is.
                        // An exit with the code that a shell gives the signal starts none.
                        for stop in [SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV, SIGTRAP] { signal(stop) { _exit(128 + $0) } }
                    #endif
                    func value(_ name: String) -> String? {
                        arguments.firstIndex(of: "--\(name)").flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil }
                    }
                    func number(_ name: String) -> Int { value(name).flatMap { Int($0) } ?? 0 }
                    let seed = value("seed").flatMap { UInt64($0) } ?? 1
                    if arguments.contains("--names") {
                        for operation in operations { print("operation\t\(operation.name)") }
                        for cause in causes { print("cause\t\(cause.name)") }
                    } else if let operation = value("measure") {
                        let inputs = (value("cases") ?? "").split(separator: ",").compactMap { Int($0) }.map { input($0, seed: seed) }
                        guard let measured = operations.first(where: { $0.name == operation }) else { return }
                        for input in inputs { _ = try? measured.run(input) }
                    } else {
                        let first = number("from")
                        var numbers = (first..<(first + number("count"))).map { (number: $0, without: [Int]()) }
                        for part in (value("cases") ?? "").split(separator: ",") {
                            let words = part.split(separator: ":").map { $0.split(separator: ".").compactMap { Int($0) } }
                            numbers.append((words[0][0], words.count > 1 ? words[1] : []))
                        }
                        answer(numbers, skipping: number("skip"), seed: seed, showing: arguments.contains("--show"), kept: value("keep").map(Self.appending))
                    }
                }

                private static func appending(_ path: String) -> FileHandle {
                    if !FileManager.default.fileExists(atPath: path) { _ = FileManager.default.createFile(atPath: path, contents: nil) }
                    let file = FileHandle(forWritingAtPath: path)!
                    file.seekToEndOfFile()
                    return file
                }

                private func answer(_ numbers: [(number: Int, without: [Int])], skipping: Int, seed: UInt64, showing: Bool, kept: FileHandle?) {
                    var skipped = skipping
                    for (number, without) in numbers {
                        var input = input(number, seed: seed)
                        for index in without { input = causes[index].without(input) }
                        if showing { say("\(number)\tinput\t\(Self.escaped(show(input)))\t") }
                        for operation in operations.dropFirst(skipped) {
                            alarm(20)
                            let written = showing ? Self.escaped : Self.hashed
                            func answered(_ kind: String, _ given: [String], _ error: (any Error)?) {
                                let message = error.map { "\($0)" }
                                func line(_ text: (String) -> String) -> String {
                                    "\(number)\t\(kind)\t\(given.map(text).joined(separator: " | "))\t\(message.map(text) ?? "")"
                                }
                                kept?.write(Data((line(Self.escaped) + "\n").utf8))
                                say(line(written))
                            }
                            do {
                                answered("gives", [try operation.run(input)], nil)
                            } catch let refusal as Refusal {
                                answered("refuses", refusal.given, refusal.error)
                            } catch {
                                answered("refuses", [], error)
                            }
                        }
                        skipped = 0
                    }
                    say("end")
                }

                private func say(_ line: String) {
                    print(line)
                    fflush(nil)
                }

                private static func hashed(_ text: String) -> String {
                    String(text.utf8.reduce(0xCBF2_9CE4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }, radix: 16)
                }

                private static func escaped(_ text: String) -> String {
                    var escaped = ""
                    for scalar in text.unicodeScalars {
                        switch scalar.value {
                        case 0x5C: escaped += "\\\\"
                        case 0x0A: escaped += "\\n"
                        case 0x09: escaped += "\\t"
                        case 0..<0x20, 0x7F...0xA0, 0x2028, 0x2029, 0xFEFF: escaped += "\\u{\(String(scalar.value, radix: 16))}"
                        default: escaped.unicodeScalars.append(scalar)
                        }
                    }
                    return escaped
                }
            }

            private final class Box<Value>: @unchecked Sendable {
                var value: Result<Value, any Error>?
            }

            func waited<Value>(_ work: @escaping @Sendable () async throws -> Value) throws -> Value {
                let (box, done) = (Box<Value>(), DispatchSemaphore(value: 0))
                Task.detached {
                    do { box.value = .success(try await work()) } catch { box.value = .failure(error) }
                    done.signal()
                }
                done.wait()
                return try box.value!.get()
            }
            """#
    }
#endif
