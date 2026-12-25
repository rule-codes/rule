#if Command
    package import Git
    package import Rule
    import Rule_Counted

    extension Rule {
        // UNFROZEN: the laws record is still being designed and will gain fields.
        package struct Laws: Sendable, Hashable {
            package let functions: [Function]
            package let protocols: [Subject]

            package init(functions: [Function] = [], protocols: [Subject] = []) {
                self.functions = functions
                self.protocols = protocols
            }
        }
    }

    extension Rule.Laws {
        package typealias Source = (file: Git.Path, text: Swift.String)

        package init(supports: [Source], libraries: [Source] = []) {
            let supporting = supports.map { Visitor.read($0, isSupport: true) }
            var types = Rule.Counted.Types()
            for source in supports + libraries { types.merge(Rule.Counted.types(in: source.text)) }
            let names = Names(supporting + libraries.map { Visitor.read($0, isSupport: false) }, types: types)
            let functions = supporting.flatMap(\.functions).map { found in
                var function = found.function
                function.protocols = names.protocols(of: found).sorted()
                return function
            }
            self.init(
                functions: functions.sorted { ($0.name, $0.file, $0.line) < ($1.name, $1.file, $1.line) },
                protocols: names.subjects.sorted { ($0.name, $0.file) < ($1.name, $1.file) }
            )
        }

        package var names: [Swift.String] { Swift.Set(functions.map(\.name)).sorted() }

        package func laws(of subject: Subject) -> [Function] {
            functions.filter { $0.protocols.contains(subject.name) }
        }
    }
#endif
