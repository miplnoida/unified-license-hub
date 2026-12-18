import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { personNameInputAllowed } from '@/lib/personName';
import { numberEntryAllowed } from '@/lib/numberSign';

vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: vi.fn(), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('sweetalert2', () => ({ default: { fire: vi.fn() } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));

const officer = { type: 'text', label: 'Name of authorised officer', fieldName: 'name_of_authorised_officer' };

describe('erasing an older saved name', () => {
  it('lets Backspace shorten a saved answer that holds refused characters', () => {
    const saved = 'Arti name: ---123';
    for (let end = saved.length - 1; end >= 0; end--) {
      expect(personNameInputAllowed(officer, saved.slice(0, end), saved.slice(0, end + 1))).toBe(true);
    }
    // deleting from the front or the middle works too
    expect(personNameInputAllowed(officer, '-12', 'A-12')).toBe(true);
    expect(personNameInputAllowed(officer, 'Arti name ---123', saved)).toBe(true);
  });
  it('still refuses adding or swapping in refused characters', () => {
    expect(personNameInputAllowed(officer, 'Arti1')).toBe(false);
    expect(personNameInputAllowed(officer, 'Arti1', 'Arti')).toBe(false);
    expect(personNameInputAllowed(officer, 'Arti 124', 'Arti 123')).toBe(false);
    expect(personNameInputAllowed(officer, 'Arti 1233', 'Arti 123')).toBe(false);
    expect(personNameInputAllowed(officer, '--', '-')).toBe(false);
    expect(personNameInputAllowed(officer, '-', '')).toBe(false);
    expect(personNameInputAllowed(officer, 'Arti 123x', 'Arti 123')).toBe(true);
  });
  it('erases a saved authorised officer name character by character in the form', () => {
    const sections = [{ id: 's', title: 'K. Declarations & Acknowledgement', sortOrder: 0, isRepeatable: false, fields: [{ id: 'o', ...officer, required: true }] }];
    render(<QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
      <FormRenderer previewMode formName="Application" sections={sections as never} initialData={{ name_of_authorised_officer: 'Arti: 12' }} onSaveDraft={() => {}} onSubmit={() => {}} />
    </QueryClientProvider>);
    const input = screen.getByDisplayValue('Arti: 12');
    for (const next of ['Arti: 1', 'Arti: ', 'Arti:', 'Arti', '']) {
      fireEvent.change(input, { target: { value: next } });
      expect(input).toHaveValue(next);
    }
    fireEvent.change(input, { target: { value: 'Arti 9' } });
    expect(input).toHaveValue('');
  });
});

describe('shortening an older saved number', () => {
  it('accepts edits that remove a refused sign or excess digits, and refuses adding them', () => {
    expect(numberEntryAllowed('-', '-5', false, 15)).toBe(true);
    expect(numberEntryAllowed('-5', '', false, 15)).toBe(false);
    expect(numberEntryAllowed('-5', '', true, 15)).toBe(true);
    expect(numberEntryAllowed('1'.repeat(16), '1'.repeat(17), false, 15)).toBe(true);
    expect(numberEntryAllowed('1'.repeat(16), '1'.repeat(15), false, 15)).toBe(false);
    expect(numberEntryAllowed('1'.repeat(17), '1'.repeat(17), false, 15)).toBe(false);
  });
});
