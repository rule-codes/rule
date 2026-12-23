#if Command
    import Git
    import JSON
    import Product_Macro
    package import Rule

    extension Rule.Compare {
        @Memberwise
        package struct Answer: Sendable {
            package let candidates: [Candidate]
            package let left: Swift.Int
        }
    }

    extension Rule.Compare.Answer {
        package static var limit: Swift.Int { 20_000 }

        package static func location(of words: [Swift.String]) -> Swift.String {
            "https://rule.codes/packages/declarations.json?words=\(words.joined(separator: "+"))&limit=\(limit)"
        }

        package init(json text: Swift.String) throws(Rule.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .unmeasured("census's answer is not JSON: \(error)")
            }
            guard let matches = document["matches"].array else { throw .unmeasured("census's answer holds no matches") }
            self.init(
                candidates: matches.compactMap { match -> Rule.Compare.Candidate? in
                    guard let repository = Rule.Repository.Slug(Swift.String(match["repository"] as JSON?) ?? "") else { return nil }
                    return Rule.Compare.Candidate(
                        repository: repository,
                        module: Swift.String(match["module"] as JSON?) ?? "",
                        kind: Swift.String(match["kind"] as JSON?) ?? "",
                        name: Swift.String(match["name"] as JSON?) ?? "",
                        declaration: Swift.String(match["declaration"] as JSON?) ?? "",
                        depth: Swift.Int(match["depth"]) ?? Swift.Int.max,
                        head: Swift.String(match["head"] as JSON?).flatMap(Git.Object.ID.init(rawValue:))
                    )
                },
                left: Swift.Int(document["left"]) ?? 0
            )
        }
    }

    extension Rule.Compare.Answer {
        package static func types(of interface: Swift.String) -> Swift.Set<Swift.String> {
            let symbols: [JSON]
            do throws(JSON.Error) {
                symbols = try JSON.parse(interface)["symbols"].array ?? []
            } catch {
                return []
            }
            let kinds: Swift.Set<Swift.String> = ["actor", "class", "enum", "protocol", "struct", "typealias"]
            return Swift.Set(
                symbols.compactMap { symbol in
                    guard kinds.contains(Swift.String(symbol["kind"] as JSON?) ?? "") else { return nil }
                    return Swift.String(symbol["name"] as JSON?).map {
                        Rule.Compare.Source.Visitor.path($0).joined(separator: ".")
                    }
                }
            )
        }
    }
#endif
