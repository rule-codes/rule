public import JSON
public import Rule
public import Source_Repair

extension Rule.Source.Preparation {
    public enum Binding: Sendable, Equatable {
        case package(Rule::Rule.Source.Subject.Binding)
    }
}

extension Rule.Source.Preparation.Binding: JSON.Coded {
    public static var coder: Coder { Coder() }
}
