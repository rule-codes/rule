#if Command
    import Git
    extension Rule.Source {
        package enum Files {}
    }

    extension Rule.Source.Files {
        package static func digest(_ files: [Rule::Rule.Source.Repair.Staged.File]) -> Digest {
            var bytes: [Byte] = []
            for file in files.sorted(by: { $0.path < $1.path }) {
                bytes.append(contentsOf: file.path.description.utf8.map(Byte.init(_:)))
                bytes.append(Byte(0))
                if let contents = file.contents {
                    let hex = NIST.FIPS.`180-4`.SHA256.digest(contents.map(Byte.init(_:))).hex
                    bytes.append(contentsOf: hex.utf8.map(Byte.init(_:)))
                } else {
                    bytes.append(contentsOf: "absent".utf8.map(Byte.init(_:)))
                }
                bytes.append(Byte(10))
            }
            return .init(NIST.FIPS.`180-4`.SHA256.digest(bytes).hex)
        }
    }
#endif
