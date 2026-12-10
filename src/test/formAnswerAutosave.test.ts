import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { readFileSync } from 'node:fs';
import { createAnswerAutosave, answersFingerprint } from '@/lib/formAnswerAutosave';

const target = { applicationId: 'app-1', templateId: 'tpl-1', versionId: 'v1' };

describe('typed application answers are kept without pressing Save Draft', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it('writes the latest answers once typing stops', async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    const auto = createAnswerAutosave({ save, delayMs: 1500 });
    auto.change(target, { full_name: 'I' });
    auto.change(target, { full_name: 'Ishu' });
    expect(save).not.toHaveBeenCalled();
    await vi.advanceTimersByTimeAsync(1500);
    expect(save).toHaveBeenCalledTimes(1);
    expect(save).toHaveBeenCalledWith(target, { full_name: 'Ishu' });
  });

  it('writes at once when the form is left, before the wait is over', async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    const auto = createAnswerAutosave({ save });
    auto.change(target, { email: 'a@b.com' });
    const written = await auto.flush();
    expect(save).toHaveBeenCalledWith(target, { email: 'a@b.com' });
    expect(written?.answers).toEqual({ email: 'a@b.com' });
    await vi.advanceTimersByTimeAsync(5000);
    expect(save).toHaveBeenCalledTimes(1);
  });

  it('does not write an untouched form or answers already stored', async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    const auto = createAnswerAutosave({ save });
    auto.change(target, { full_name: '' });
    auto.settled({ applicationId: 'app-2', templateId: 'tpl-1' }, { full_name: 'Ishu' });
    auto.change({ ...target, applicationId: 'app-2' }, { full_name: 'Ishu', email: '' });
    await auto.flush();
    await vi.advanceTimersByTimeAsync(5000);
    expect(save).not.toHaveBeenCalled();
  });

  it('writes an answer the applicant cleared after it was stored', async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    const auto = createAnswerAutosave({ save });
    auto.settled(target, { full_name: 'Ishu' });
    auto.change(target, { full_name: '' });
    await auto.flush();
    expect(save).toHaveBeenCalledWith(target, { full_name: '' });
  });

  it('keeps the answers waiting when a write fails and tries again on leaving', async () => {
    const save = vi.fn().mockRejectedValueOnce(new Error('offline')).mockResolvedValue(undefined);
    const onError = vi.fn();
    const auto = createAnswerAutosave({ save, onError });
    auto.change(target, { full_name: 'Ishu' });
    await vi.advanceTimersByTimeAsync(1500);
    expect(onError).toHaveBeenCalledTimes(1);
    expect(auto.hasPending()).toBe(true);
    await auto.flush();
    expect(save).toHaveBeenCalledTimes(2);
    expect(auto.hasPending()).toBe(false);
  });

  it('never sends one form\'s answers under another form', async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    const auto = createAnswerAutosave({ save });
    const other = { ...target, templateId: 'tpl-2' };
    auto.change(target, { a: 1 });
    auto.change(other, { b: 2 });
    await auto.flush();
    expect(save.mock.calls).toEqual([[target, { a: 1 }], [other, { b: 2 }]]);
  });

  it('a Save Draft of the same answers cancels the waiting write', async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    const auto = createAnswerAutosave({ save });
    auto.change(target, { a: 1 });
    auto.settled(target, { a: 1 });
    await vi.advanceTimersByTimeAsync(5000);
    expect(save).not.toHaveBeenCalled();
  });

  it('treats empty boxes and key order as the same answers', () => {
    expect(answersFingerprint({ b: '', a: 1, c: [] })).toBe(answersFingerprint({ a: 1 }));
  });

  it('the application form reports typed answers to the auto-save', () => {
    const wizard = readFileSync('src/pages/NewApplication.tsx', 'utf8');
    expect(wizard).toMatch(/onChange=\{handleAnswersTyped\}/);
    expect(wizard).toMatch(/answerAutosave\.flush\(\)/);
  });
});

describe('every applicant form page keeps typed answers', () => {
  it.each([
    'src/pages/ApplicationForms.tsx',
    'src/pages/PostLicenseApplicationForms.tsx',
  ])('%s reports typed answers to the auto-save', (file) => {
    const page = readFileSync(file, 'utf8');
    expect(page).toMatch(/useFormAnswerAutosave\(/);
    expect(page).toMatch(/answerAutosave(Ref\.current\?)?\.typed/);
  });
});
