import { describe, expect, it, vi } from 'vitest';

vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

import { mergeSubmittedFormAnswers, templatesMissingAnswers } from '@/lib/submittedFormAnswers';

const A = 'form-a';
const B = 'form-b';

describe('answers shown for a submitted application', () => {
  it('reports only the listed forms whose working copy is empty', () => {
    expect(templatesMissingAnswers([A, B], { [A]: { name: 'Northgate Credit Union' }, [B]: {} })).toEqual([B]);
    expect(templatesMissingAnswers([A], {})).toEqual([A]);
    expect(templatesMissingAnswers([A], undefined)).toEqual([A]);
  });

  it('shows the submitted record when the working copy is empty', () => {
    const merged = mergeSubmittedFormAnswers([A], {}, {
      [A]: { source: 'submitted_response', data: { name: 'Northgate Credit Union' } },
    });
    expect(merged[A]).toEqual({ name: 'Northgate Credit Union' });
  });

  it('never replaces answers the working copy already holds', () => {
    const merged = mergeSubmittedFormAnswers([A], { [A]: { name: 'Current' } }, {
      [A]: { source: 'submitted_response', data: { name: 'Older' } },
    });
    expect(merged[A]).toEqual({ name: 'Current' });
  });

  it('adds nothing when the server has no submitted record', () => {
    const merged = mergeSubmittedFormAnswers([A], {}, { [A]: { source: 'none', data: {} } });
    expect(merged[A]).toBeUndefined();
  });

  it('ignores answers for a form that is not listed on the application', () => {
    const merged = mergeSubmittedFormAnswers([A], { [A]: { x: 1 } }, {
      [B]: { source: 'submitted_response', data: { y: 2 } },
    });
    expect(Object.keys(merged)).toEqual([A]);
  });
});
