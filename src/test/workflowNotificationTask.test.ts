import { describe, expect, it, vi } from 'vitest';
import { finishWorkflowNotifications } from '../../supabase/functions/_shared/workflowNotificationTask';

function pendingTask() {
  let complete: () => void = () => undefined;
  const promise = new Promise<void>(resolve => { complete = resolve; });
  return { promise, complete };
}

describe('approval notification response timing', () => {
  it('returns without waiting for delivery while registering the full work with the runtime', async () => {
    const delivery = pendingTask();
    const work = vi.fn(() => delivery.promise);
    const waitUntil = vi.fn();
    await finishWorkflowNotifications(work, { waitUntil });
    expect(work).toHaveBeenCalledTimes(1);
    expect(waitUntil).toHaveBeenCalledTimes(1);
    let delivered = false;
    const retained = waitUntil.mock.calls[0]?.[0] as Promise<unknown>;
    retained.then(() => { delivered = true; });
    expect(delivered).toBe(false);
    delivery.complete();
    await retained;
    expect(delivered).toBe(true);
  });

  it('waits for notices when the runtime cannot retain background work', async () => {
    const delivery = pendingTask();
    let returned = false;
    const completion = finishWorkflowNotifications(() => delivery.promise).then(() => { returned = true; });
    await Promise.resolve();
    expect(returned).toBe(false);
    delivery.complete();
    await completion;
    expect(returned).toBe(true);
  });

  it('falls back to waiting if registration fails, without dispatching a second time', async () => {
    const delivery = pendingTask();
    const work = vi.fn(() => delivery.promise);
    const warning = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    let returned = false;
    const completion = finishWorkflowNotifications(work, { waitUntil: () => { throw new Error('unavailable'); } })
      .then(() => { returned = true; });
    await Promise.resolve();
    expect(returned).toBe(false);
    delivery.complete();
    await completion;
    expect(work).toHaveBeenCalledTimes(1);
    warning.mockRestore();
  });
});