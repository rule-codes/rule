#if Command
    extension Manifest.Target {

        package enum Kind {
            case target
            case executableTarget
            case testTarget
            case macro
        }
    }
#endif
