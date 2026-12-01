import Command
import Institute_Command
import Institute_Model

await Command.main(Institute.Application.Rule.self, initial: .codes(.install(.init())))
