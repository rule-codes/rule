#if Command
    package import JSON
    package import Rule

    extension Rule.Limits {
        package struct Stream: Sendable {
            package let ended: [(test: Test, wall: Swift.Duration)]
            package let running: Test?
            package let failed: Swift.Set<Test>

            package init(_ records: [JSON], root: Swift.String) {
                var tests: [Swift.String: Test] = [:]
                var started: [Swift.String: Swift.Double] = [:]
                var last: Swift.String?
                var failed: Swift.Set<Test> = []
                var ended: [(test: Test, wall: Swift.Duration)] = []
                for record in records {
                    let payload = record["payload"]
                    if Self.text(record["kind"]) == "test" {
                        guard Self.text(payload["kind"]) == "function", let id = Self.text(payload["id"]) else { continue }
                        tests[id] = Test(
                            id: id,
                            name: Self.text(payload["displayName"]) ?? Self.text(payload["name"]) ?? id,
                            place: Self.place(payload["sourceLocation"], root: root)
                        )
                        continue
                    }
                    if Self.isFailure(payload), let test = Self.text(payload["testID"]).flatMap({ tests[$0] }) { failed.insert(test) }
                    guard let id = Self.text(payload["testID"]), let test = tests[id], let instant = Swift.Double(payload["instant"]["absolute"])
                    else { continue }
                    switch Self.text(payload["kind"]) {
                    case "testStarted":
                        started[id] = instant
                        last = id

                    case "testEnded":
                        guard let start = started.removeValue(forKey: id) else { continue }
                        ended.append((test, .seconds(instant - start)))

                    default:
                        break
                    }
                }
                self.ended = ended
                self.failed = failed
                self.running = last.flatMap { started[$0] == nil ? nil : tests[$0] }
            }
        }
    }

    extension Rule.Limits.Stream {
        private static func isFailure(_ payload: JSON) -> Swift.Bool {
            guard text(payload["kind"]) == "issueRecorded" else { return false }
            return Swift.Bool(payload["issue"]["isKnown"]) != true && text(payload["issue"]["severity"]) != "warning"
        }

        private static func text(_ json: JSON) -> Swift.String? { Swift.String(Optional(json)) }

        private static func place(_ location: JSON, root: Swift.String) -> Rule.Limits.Place? {
            guard let path = Self.text(location["_filePath"]) ?? Self.text(location["filePath"]), let line = Swift.Int(location["line"]) else { return nil }
            return .init(source: path.hasPrefix(root + "/") ? Swift.String(path.dropFirst(root.count + 1)) : path, line: line)
        }
    }
#endif
