#if Command
    import File_System

    extension Fixture {
        static func native(_ path: Swift.String) throws(File.Path.Error) -> Swift.String {
            try File.Path(path).description
        }
    }
#endif
