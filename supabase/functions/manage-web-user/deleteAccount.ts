// Recoverable, repeatable account deletion (monitoring finding: half-removed accounts).
//
// Order: nothing is changed until the sign-in is removed. Removing the sign-in also removes the
// account profile, its institution links and its dynamic roles in the same database transaction.
// What that does not reach (memberships, role grants) is cleaned afterwards by steps that are safe
// to repeat, so a repeated request always finishes an interrupted deletion.
// Pure orchestration, shared by the function and its test: every effect is injected.

export interface Refusal {
  code: string;
  message: string;
}

export interface CleanupStep {
  stage: string;
  run(): Promise<void>;
}

export interface DeleteDeps {
  /** True while the sign-in still exists. */
  signInExists(): Promise<boolean>;
  /** Read-only checks made before anything is changed; null when deletion may go ahead. */
  preflight(): Promise<Refusal | null>;
  /** Removes the sign-in (and, by cascade, profile, links and dynamic roles). Throws on failure. */
  removeSignIn(): Promise<void>;
  /** Repeat-safe steps for records the cascade does not reach. */
  cleanup: CleanupStep[];
  /** Names of stores that still hold records for the account. */
  leftovers(): Promise<string[]>;
}

export type DeleteState = "deleted" | "already_deleted" | "refused" | "failed_unchanged" | "incomplete";

export interface DeleteOutcome {
  ok: boolean;
  state: DeleteState;
  stage?: string;
  code?: string;
  message: string;
  /** True when repeating the same request can finish the job. */
  retryable: boolean;
  completed: string[];
}

export const ACTIVITY_HISTORY_MESSAGE =
  "This account has recorded activity, so it cannot be deleted without losing that history. Nothing was changed. Deactivate the account instead.";

const reason = (e: unknown) => (e instanceof Error ? e.message : String(e ?? "unknown error"));

export async function deleteWebUser(deps: DeleteDeps): Promise<DeleteOutcome> {
  const completed: string[] = [];

  let exists: boolean;
  try {
    exists = await deps.signInExists();
  } catch (e) {
    return { ok: false, state: "failed_unchanged", stage: "lookup", code: "LOOKUP_FAILED", message: `The account could not be read. Nothing was changed. (${reason(e)})`, retryable: true, completed };
  }

  if (exists) {
    let refusal: Refusal | null;
    try {
      refusal = await deps.preflight();
    } catch (e) {
      return { ok: false, state: "failed_unchanged", stage: "preflight", code: "PREFLIGHT_FAILED", message: `The account could not be checked. Nothing was changed. (${reason(e)})`, retryable: true, completed };
    }
    if (refusal) {
      return { ok: false, state: "refused", stage: "preflight", code: refusal.code, message: refusal.message, retryable: false, completed };
    }
    try {
      await deps.removeSignIn();
    } catch (e) {
      const text = reason(e);
      const history = /audit_logs entries are immutable/i.test(text);
      return {
        ok: false,
        state: "failed_unchanged",
        stage: "remove_sign_in",
        code: history ? "HAS_ACTIVITY_HISTORY" : "SIGN_IN_REMOVAL_FAILED",
        message: history ? ACTIVITY_HISTORY_MESSAGE : `The account could not be deleted. Nothing was changed. (${text})`,
        retryable: !history,
        completed,
      };
    }
    completed.push("remove_sign_in");
  }

  for (const step of deps.cleanup) {
    try {
      await step.run();
    } catch (e) {
      return { ok: false, state: "incomplete", stage: step.stage, code: "CLEANUP_INCOMPLETE", message: `The account can no longer sign in, but some linked records remain. Repeat Delete to finish. (${reason(e)})`, retryable: true, completed };
    }
    completed.push(step.stage);
  }

  let left: string[];
  try {
    left = await deps.leftovers();
  } catch (e) {
    return { ok: false, state: "incomplete", stage: "verify", code: "VERIFY_FAILED", message: `The deletion could not be confirmed. Repeat Delete to finish. (${reason(e)})`, retryable: true, completed };
  }
  if (left.length > 0) {
    return { ok: false, state: "incomplete", stage: "verify", code: "CLEANUP_INCOMPLETE", message: `The account can no longer sign in, but records remain in: ${left.join(", ")}. Repeat Delete to finish.`, retryable: true, completed };
  }
  completed.push("verify");

  return exists
    ? { ok: true, state: "deleted", message: "Account deleted.", retryable: false, completed }
    : { ok: true, state: "already_deleted", message: "This account was already deleted; nothing remained to remove.", retryable: false, completed };
}
