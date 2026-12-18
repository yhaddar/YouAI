/// Bounded concurrency policy for isolated background sessions.
/// These workers may only use tools that cannot mutate apps or disclose file contents.
public enum TaskConcurrencyPolicy {
    public static let maximumConcurrentReadOnlyTasks = 2
    private static let allowedTools: Set<String> = [
        "search_files",
        "find_installed_applications",
        "list_running_applications",
        "inspect_running_app"
    ]

    public static func canStartReadOnlyTask(activeCount: Int) -> Bool {
        activeCount >= 0 && activeCount < maximumConcurrentReadOnlyTasks
    }

    public static func allowsReadOnlyTool(_ name: String) -> Bool {
        allowedTools.contains(name)
    }
}
