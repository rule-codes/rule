import JSON
import Rule
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep.Loosened {
    @Suite struct Test {
        @Test
        func `only a repository with an earlier, different head moved`() throws {
            let heads = try JSON.parse(#"[{"name":"a","owner":"o","sha":"2"},{"name":"b","sha":"5"},{"name":"c","sha":"7"}]"#)
            let last = try JSON.parse(#"{"heads":{"a":"1","b":"5"}}"#)
            let moves = Rule.Application.Sweep.Loosened.moves(heads: heads, last: last)
            #expect(moves == [.init(name: "a", owner: "o", was: "1", sha: "2")])
        }

        @Test
        func `a line puts name and owner before the finding`() throws {
            let move = Rule.Application.Sweep.Loosened.Move(name: "a", owner: "o", was: "1", sha: "2")
            let line = Rule.Application.Sweep.Loosened.line(try JSON.parse(#"{"commit":"c","line":4}"#), of: move)
            #expect(line.serialize() == #"{"name":"a","owner":"o","commit":"c","line":4}"#)
        }

    }
}
