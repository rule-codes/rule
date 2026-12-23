#if Command
    internal import Rule

    extension Rule.Index.Bitstream {
        enum Operand {
            case literal(Swift.UInt64)
            case fixed(Swift.Int)
            case variable(Swift.Int)
            case array
            case blob
        }
    }
#endif
