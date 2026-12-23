import { describe, expect, it } from 'vitest';
import { integrationOperatorMessage } from '@/lib/integrationOperatorMessages';

describe('integration recovery refusals are shown in plain words', () => {
  it('explains a role refusal', () => {
    expect(integrationOperatorMessage({ message: 'not_authorized_integration_retry' })).toMatch(/role does not allow/);
  });
  it('explains that only a failed set-up job can be run again', () => {
    expect(integrationOperatorMessage(new Error('provisioning_task_not_replayable'))).toMatch(/Only a failed job/);
  });
  it('asks for a reason when none was given', () => {
    expect(integrationOperatorMessage({ message: 'justification_required' })).toMatch(/at least 5 characters/);
  });
  it('never shows an unknown server code', () => {
    const text = integrationOperatorMessage({ message: 'relation "x" violates check constraint y_chk' });
    expect(text).not.toMatch(/constraint|relation/);
  });
});
