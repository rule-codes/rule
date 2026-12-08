import Rule

extension Rule.Application.Hops {
    /// The verdicts of one package's Swift functions, counted.
    struct Count {
        var functions = 0
        var switches = 0
        var spawns = 0
        var unknown = 0
    }
}
