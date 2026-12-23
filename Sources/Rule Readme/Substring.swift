#if Command
    extension Substring {
        internal func trimmingSuffix(while predicate: (Character) -> Swift.Bool) -> Substring {
            var end = endIndex
            while end > startIndex, predicate(self[index(before: end)]) { end = index(before: end) }
            return self[startIndex..<end]
        }
    }
#endif
