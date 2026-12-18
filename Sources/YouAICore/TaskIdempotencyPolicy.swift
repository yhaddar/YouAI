/// Local at-most-once gate for a task step. This cannot promise exactly-once delivery
/// from an external UI/API that does not support idempotency keys; uncertain attempts
/// must be reconciled rather than replayed.
public enum TaskIdempotencyPolicy {
    public static func mayBegin(existingPhase: TaskStepPhase?) -> Bool {
        switch existingPhase {
        case nil, .prepared, .awaitingApproval:
            return true
        case .executing, .completed, .failed, .uncertain, .cancelled:
            return false
        }
    }
}
