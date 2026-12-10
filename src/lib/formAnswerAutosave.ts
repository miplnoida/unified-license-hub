/**
 * Keeps answers typed into an application form from being lost when the
 * applicant leaves the form without pressing Save Draft.
 *
 * The latest answers of one form are remembered and written a short while
 * after typing stops, and at once when the form is left (`flush`). Answers
 * equal to what is already stored are never written again.
 */
export type AnswerTarget = { applicationId: string; templateId: string; versionId: string | null };
export type Answers = Record<string, any>;

export interface AnswerAutosave {
  /** The form reported new answers. */
  change(target: AnswerTarget, answers: Answers): void;
  /** The answers are already stored (loaded, or saved by Save Draft / Save & Complete). */
  settled(target: Pick<AnswerTarget, 'applicationId' | 'templateId'>, answers: Answers): void;
  /** Write anything still waiting, now. Resolves with the answers written, or null. */
  flush(): Promise<{ target: AnswerTarget; answers: Answers } | null>;
  /** Forget anything still waiting (the application was closed or discarded). */
  cancel(): void;
  hasPending(): boolean;
}

const keyOf = (t: Pick<AnswerTarget, 'applicationId' | 'templateId'>) => `${t.applicationId}:${t.templateId}`;

export const answersFingerprint = (answers: Answers | null | undefined): string => {
  const normalise = (value: any): any => {
    if (Array.isArray(value)) return value.map(normalise);
    if (value && typeof value === 'object') {
      return Object.keys(value).sort().reduce<Record<string, any>>((acc, k) => {
        const v = normalise(value[k]);
        // An untouched box and an emptied box are the same answer.
        if (v === '' || v === null || v === undefined) return acc;
        if (Array.isArray(v) && v.length === 0) return acc;
        if (typeof v === 'object' && !Array.isArray(v) && Object.keys(v).length === 0) return acc;
        acc[k] = v;
        return acc;
      }, {});
    }
    return value;
  };
  return JSON.stringify(normalise(answers || {}));
};

export function createAnswerAutosave(options: {
  save: (target: AnswerTarget, answers: Answers) => Promise<void>;
  onError?: (error: unknown) => void;
  delayMs?: number;
}): AnswerAutosave {
  const delayMs = options.delayMs ?? 1500;
  const stored = new Map<string, string>();
  let pending: { target: AnswerTarget; answers: Answers } | null = null;
  let timer: ReturnType<typeof setTimeout> | null = null;
  let chain: Promise<unknown> = Promise.resolve();

  const stopTimer = () => { if (timer) { clearTimeout(timer); timer = null; } };

  const flush = (): Promise<{ target: AnswerTarget; answers: Answers } | null> => {
    stopTimer();
    const job = pending;
    pending = null;
    if (!job) return chain.then(() => null);
    const fingerprint = answersFingerprint(job.answers);
    // One write at a time, in the order the answers were typed.
    const run = chain.then(async () => {
      if (stored.get(keyOf(job.target)) === fingerprint) return null;
      try {
        await options.save(job.target, job.answers);
        stored.set(keyOf(job.target), fingerprint);
        return job;
      } catch (error) {
        // Keep the answers waiting so the next change or leave tries again.
        if (!pending) pending = job;
        options.onError?.(error);
        return null;
      }
    });
    chain = run;
    return run;
  };

  return {
    change(target, answers) {
      const fingerprint = answersFingerprint(answers);
      const key = keyOf(target);
      // A different form took over: write the previous form's answers first.
      if (pending && keyOf(pending.target) !== key) void flush();
      if (!stored.has(key) && fingerprint === '{}') return;
      if (stored.get(key) === fingerprint) { if (pending) { pending = null; stopTimer(); } return; }
      pending = { target, answers };
      stopTimer();
      timer = setTimeout(() => { void flush(); }, delayMs);
    },
    settled(target, answers) {
      stored.set(keyOf(target), answersFingerprint(answers));
      if (pending && keyOf(pending.target) === keyOf(target)) { pending = null; stopTimer(); }
    },
    flush,
    cancel() { pending = null; stopTimer(); },
    hasPending: () => pending !== null,
  };
}
