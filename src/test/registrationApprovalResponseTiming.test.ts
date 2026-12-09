import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { runInNewContext } from 'node:vm';
import ts from 'typescript';
import { describe, expect, it, vi } from 'vitest';
import { finishWorkflowNotifications } from '../../supabase/functions/_shared/workflowNotificationTask';

// Execute the real request handler; substitute only external authorization,
// database and delivery services. No account or business record is changed.
function approvalHandler(options: { authorized?: boolean; refusal?: boolean } = {}) {
  let completeDelivery: () => void = () => undefined;
  const delivery = new Promise<void>(resolve => { completeDelivery = resolve; });
  const dispatch = vi.fn(() => delivery);
  const retained: Promise<unknown>[] = [];
  const rpc = vi.fn().mockResolvedValue({
    data: options.refusal ? { error: 'Not assigned approver', code: 'FORBIDDEN', http: 403 }
      : { success: true, new_status: 'approved' },
    error: null,
  });
  const exports: { handler?: (req: Request) => Promise<Response> } = {};
  const source = readFileSync(resolve(__dirname, '../../supabase/functions/perform-registration-workflow-action/index.ts'), 'utf8')
    .replace(/^import .*;\s*$/gm, '');
  const compiled = ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 } });
  runInNewContext(compiled.outputText, {
    exports, Response, console,
    Deno: { env: { get: () => 'test-only' }, serve: vi.fn() },
    withSecondFactor: (handler: unknown) => handler,
    handleCorsPreflight: () => null,
    buildCorsHeaders: () => ({}),
    noticeOverrideMap: () => new Map(),
    isOriginAllowed: () => false,
    requireUserPermission: async () => options.authorized === false
      ? { ok: false, response: new Response('{}', { status: 401 }) }
      : { ok: true, userId: 'qa-officer' },
    createClient: () => ({ rpc, from: () => ({ select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: { full_name: 'Reviewer' } }) }) }) }) }),
    dispatchOrEnqueueNotification: dispatch,
    finishWorkflowNotifications: (work: () => Promise<unknown>) => finishWorkflowNotifications(work, {
      waitUntil: task => { retained.push(task); },
    }),
  });
  const handler = exports.handler;
  if (!handler) throw new Error('Registration request handler missing');
  const request = new Request('http://localhost/approval', {
    method: 'POST', headers: { authorization: 'Bearer test-only', 'content-type': 'application/json' },
    body: JSON.stringify({ registration_id: 'reg-test', action_type: 'approve' }),
  });
  return { handler, request, rpc, dispatch, retained, completeDelivery };
}

describe('registration Approve → Send response', () => {
  it('returns the committed approval while slow notification delivery is still pending', async () => {
    const flow = approvalHandler();
    const response = await flow.handler(flow.request);
    expect(response.status).toBe(200);
    expect(await response.json()).toMatchObject({ success: true, new_status: 'approved' });
    expect(flow.rpc).toHaveBeenCalledWith('perform_registration_workflow_transition', expect.objectContaining({ _actor_id: 'qa-officer', _action_type: 'approve' }));
    expect(flow.dispatch).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({ event_key: 'registration.final_approved', entity_id: 'reg-test' }), expect.anything());
    expect(flow.retained).toHaveLength(1);
    flow.completeDelivery();
    await Promise.all(flow.retained);
  });

  it('does not dispatch or report success for a refused approval', async () => {
    const flow = approvalHandler({ refusal: true });
    const response = await flow.handler(flow.request);
    expect(response.status).toBe(403);
    expect(await response.json()).toMatchObject({ code: 'FORBIDDEN' });
    expect(flow.dispatch).not.toHaveBeenCalled();
    expect(flow.retained).toHaveLength(0);
  });

  it('does not run the decision or notification when authorization fails', async () => {
    const flow = approvalHandler({ authorized: false });
    expect((await flow.handler(flow.request)).status).toBe(401);
    expect(flow.rpc).not.toHaveBeenCalled();
    expect(flow.dispatch).not.toHaveBeenCalled();
  });
});