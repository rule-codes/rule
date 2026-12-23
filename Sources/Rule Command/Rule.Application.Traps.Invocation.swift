#if Command
    import Rule

    extension Rule.Application.Traps {
        struct Invocation {
            let module: Swift.String
            let program: [Swift.String]
        }
    }

    extension Rule.Application.Traps.Invocation {
        static func read(_ output: Swift.String) -> [Rule.Application.Traps.Invocation] {
            var seen: Swift.Set<Swift.String> = []
            return output.split(separator: "\n").compactMap { line in
                guard let marker = line.firstRange(of: "builtin-SwiftDriver -- ") else { return nil }
                let words = Self.words(line[marker.upperBound...])
                guard let program = Self.rewritten(words), let name = words.firstIndex(of: "-module-name"), name + 1 < words.count,
                    seen.insert(words[name + 1]).inserted
                else { return nil }
                return .init(module: words[name + 1], program: program)
            }
        }

        static func documents(_ output: Swift.String) -> [Swift.String] {
            var documents: [Swift.String] = []
            var bytes = Swift.Array(output.utf8)[...]
            let marker = Swift.Array("{\"_kind\":\"source_file\"".utf8)
            while let start = bytes.indices.first(where: { bytes[$0...].starts(with: marker) }) {
                var depth = 0
                var quoted = false
                var escaped = false
                var end = start
                while end < bytes.endIndex {
                    let byte = bytes[end]
                    end += 1
                    if escaped {
                        escaped = false
                    } else if quoted {
                        if byte == UInt8(ascii: "\\") { escaped = true } else if byte == UInt8(ascii: "\"") { quoted = false }
                    } else if byte == UInt8(ascii: "\"") {
                        quoted = true
                    } else if byte == UInt8(ascii: "{") {
                        depth += 1
                    } else if byte == UInt8(ascii: "}") {
                        depth -= 1
                        if depth == 0 { break }
                    }
                }
                documents.append(Swift.String(decoding: bytes[start..<end], as: Swift.UTF8.self))
                bytes = bytes[end...]
            }
            return documents
        }

        static func words(_ line: Swift.Substring) -> [Swift.String] {
            var words: [Swift.String] = []
            var word = ""
            var escaped = false
            for character in line {
                if escaped {
                    word.append(character)
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == " " {
                    if !word.isEmpty { words.append(word) }
                    word = ""
                } else {
                    word.append(character)
                }
            }
            if !word.isEmpty { words.append(word) }
            return words
        }

        static func rewritten(_ words: [Swift.String]) -> [Swift.String]? {
            let flags: Swift.Set<Swift.String> = [
                "-c", "-enable-batch-mode", "-incremental", "-save-temps", "-color-diagnostics", "-emit-dependencies", "-emit-module",
                "-serialize-diagnostics", "-emit-objc-header", "-experimental-emit-module-separately", "-disable-cmo",
                "-emit-const-values", "-whole-module-optimization", "-warnings-as-errors",
            ]
            let pairs: Swift.Set<Swift.String> = [
                "-output-file-map", "-emit-module-path", "-const-gather-protocols-list", "-emit-objc-header-path", "-index-store-path",
            ]
            var result: [Swift.String] = []
            var skip = false
            for word in words {
                if skip {
                    skip = false
                } else if pairs.contains(word) {
                    skip = true
                } else if !flags.contains(word), !(word.hasPrefix("-j") && Swift.Int(word.dropFirst(2)) != nil) {
                    result.append(word)
                }
            }
            guard !result.isEmpty else { return nil }
            return result + ["-Xllvm", "-assert-continue", "-dump-ast", "-dump-ast-format", "json"]
        }
    }
#endif
