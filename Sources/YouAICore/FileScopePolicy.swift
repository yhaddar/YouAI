import Foundation

public enum FileScopePolicy {
    /// A candidate must resolve to a strict descendant of the user-selected root.
    /// Resolving symlinks prevents an in-scope symbolic link from escaping the grant.
    public static func isWithinAuthorizedRoot(candidate: URL, root: URL) -> Bool {
        let resolvedRoot = root.resolvingSymlinksInPath().standardizedFileURL
        let resolvedCandidate = candidate.resolvingSymlinksInPath().standardizedFileURL
        let rootComponents = resolvedRoot.pathComponents
        let candidateComponents = resolvedCandidate.pathComponents
        guard candidateComponents.count > rootComponents.count else { return false }
        return candidateComponents.starts(with: rootComponents)
    }
}
