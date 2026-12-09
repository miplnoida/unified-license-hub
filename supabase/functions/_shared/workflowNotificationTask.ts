interface NotificationTaskRuntime {
  waitUntil(task: Promise<unknown>): void;
}

/** Only call after the decision is committed. Keep notice delivery alive without delaying its response. */
export async function finishWorkflowNotifications(
  work: () => Promise<unknown>,
  runtime: NotificationTaskRuntime | undefined = (globalThis as typeof globalThis & { EdgeRuntime?: NotificationTaskRuntime }).EdgeRuntime,
): Promise<void> {
  const task = Promise.resolve().then(work).catch(error => {
    console.error('Post-approval notification task failed:', error);
  });
  if (runtime) {
    try {
      runtime.waitUntil(task);
      return;
    } catch (error) {
      console.warn('Notification task could not be retained; waiting for completion:', error);
    }
  }
  // Local/unsupported runtimes must not abandon notifications at response time.
  await task;
}