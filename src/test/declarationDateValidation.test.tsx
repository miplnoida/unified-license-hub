import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { useRef } from 'react';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { RegistrationStepRenderer } from '@/components/registration/RegistrationStepRenderer';
import {
  DECLARATION_DATE_PAST_MESSAGE,
  currentDateInputValue,
  declarationDateError,
  isDeclarationDateField,
  registrationDeclarationDateErrors,
} from '@/lib/declarationDate';

vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: vi.fn(), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('sweetalert2', () => ({ default: { fire: vi.fn() } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));

const NOW = new Date(2026, 11, 18, 12);
const today = currentDateInputValue();
const past = currentDateInputValue(new Date(new Date().setDate(new Date().getDate() - 1)));
const future = currentDateInputValue(new Date(new Date().setDate(new Date().getDate() + 1)));

function client() {
  return new QueryClient({ defaultOptions: { queries: { retry: false } } });
}

function mountForm({
  title = 'K. Declarations & Acknowledgement',
  label = 'Date',
  fieldName = 'declaration_date',
  value = past,
  readOnly = false,
  following = false,
} = {}) {
  const onSubmit = vi.fn();
  const sections = [
    { id: 'declaration', title, sortOrder: 0, isRepeatable: false, fields: [
      { id: 'date', fieldName, label, type: 'date', required: true },
    ] },
    ...(following ? [{ id: 'following', title: 'Following section', sortOrder: 1, isRepeatable: false, fields: [] }] : []),
  ];
  render(<QueryClientProvider client={client()}>
    <FormRenderer
      previewMode
      formName="Application"
      sections={sections as never}
      initialData={{ [fieldName]: value }}
      onSaveDraft={() => {}}
      onSubmit={onSubmit}
      readOnly={readOnly}
    />
  </QueryClientProvider>);
  return onSubmit;
}

describe('declaration date identification and calendar rule', () => {
  it('recognises declaration dates without catching historical business dates', () => {
    expect(isDeclarationDateField({ type: 'date', label: 'Date', fieldName: 'date' }, 'K. Declarations & Acknowledgement')).toBe(true);
    expect(isDeclarationDateField({ type: 'date', label: 'Date', fieldName: 'declaration_date' }, 'Review')).toBe(true);
    expect(isDeclarationDateField({ type: 'date', label: 'Date of Declaration', fieldName: 'date' }, 'Review')).toBe(true);
    expect(isDeclarationDateField({ type: 'date', label: 'Signature date', fieldName: 'date' }, 'Review')).toBe(true);
    expect(isDeclarationDateField({ type: 'date', label: 'Date ______ Signed ______', fieldName: 'date_signed' }, 'Personal Questionnaire')).toBe(true);
    expect(isDeclarationDateField({ type: 'date', label: 'Date established', fieldName: 'date_established' }, 'Declarations')).toBe(false);
    expect(isDeclarationDateField({ type: 'text', label: 'Date', fieldName: 'declaration_date' }, 'Declarations')).toBe(false);
  });

  it('refuses only dates earlier than the current calendar date', () => {
    expect(declarationDateError('2026-12-17', NOW)).toBe(DECLARATION_DATE_PAST_MESSAGE);
    expect(declarationDateError('2026-12-18', NOW)).toBeNull();
    expect(declarationDateError('2026-12-19', NOW)).toBeNull();
    expect(declarationDateError('', NOW)).toBeNull();
    expect(declarationDateError('not-a-date', NOW)).toBeNull();
  });
});

describe('application, return, post-licence and Fit & Proper shared form renderer', () => {
  it('sets the picker minimum and blocks Next for an older declaration date until corrected', () => {
    mountForm({ following: true });
    const input = screen.getByDisplayValue(past);
    expect(input).toHaveAttribute('min', today);
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getByText(DECLARATION_DATE_PAST_MESSAGE)).toBeVisible();
    fireEvent.change(input, { target: { value: today } });
    expect(screen.queryByText(DECLARATION_DATE_PAST_MESSAGE)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getByRole('heading', { name: 'Following section' })).toBeVisible();
  });

  it('blocks Submit for a saved past date and accepts today after correction', () => {
    const onSubmit = mountForm();
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText(DECLARATION_DATE_PAST_MESSAGE)).toBeVisible();
    fireEvent.change(screen.getByDisplayValue(past), { target: { value: today } });
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(onSubmit).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ declaration_date: today }));
  });

  it('catches a past declaration date after the applicant jumps straight to another section tab', () => {
    const onSubmit = mountForm({ following: true });
    fireEvent.click(screen.getByRole('button', { name: /Following section/ }));
    expect(screen.getByRole('heading', { name: 'Following section' })).toBeVisible();
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByRole('heading', { name: 'K. Declarations & Acknowledgement' })).toBeVisible();
    expect(screen.getByText(DECLARATION_DATE_PAST_MESSAGE)).toBeVisible();
  });

  it('allows a future declaration date', () => {
    const onSubmit = mountForm({ value: future });
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(onSubmit).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ declaration_date: future }));
  });

  it('does not restrict a historical date outside a declaration', () => {
    const onSubmit = mountForm({ title: 'Business Details', label: 'Date established', fieldName: 'date_established' });
    expect(screen.getByDisplayValue(past)).not.toHaveAttribute('min');
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(onSubmit).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ date_established: past }));
  });

  it('never validates a saved past declaration date in a read-only view', () => {
    mountForm({ readOnly: true, following: true });
    expect(screen.queryByDisplayValue(past)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.queryByText(DECLARATION_DATE_PAST_MESSAGE)).toBeNull();
    expect(screen.getByRole('heading', { name: 'Following section' })).toBeVisible();
  });
});

function ExternalCompletionHarness({ onComplete }: { onComplete: () => void }) {
  const validator = useRef<(() => boolean) | null>(null);
  const sections = [{ id: 'declaration', title: 'Declarations', sortOrder: 0, isRepeatable: false, fields: [
    { id: 'date', fieldName: 'declaration_date', label: 'Date', type: 'date', required: true },
  ] }];
  return <QueryClientProvider client={client()}>
    <FormRenderer
      previewMode hideActions formName="Return" sections={sections as never}
      initialData={{ declaration_date: past }} onSaveDraft={() => {}} onSubmit={() => {}}
      onDeclarationDateValidator={(next) => { validator.current = next; }}
    />
    <button onClick={() => { if (validator.current?.()) onComplete(); }}>Mark form complete</button>
  </QueryClientProvider>;
}

describe('external return completion actions', () => {
  it('runs the same cross-section check before Mark form complete', () => {
    const onComplete = vi.fn();
    render(<ExternalCompletionHarness onComplete={onComplete} />);
    fireEvent.click(screen.getByRole('button', { name: 'Mark form complete' }));
    expect(onComplete).not.toHaveBeenCalled();
    expect(screen.getByText(DECLARATION_DATE_PAST_MESSAGE)).toBeVisible();
    fireEvent.change(screen.getByDisplayValue(past), { target: { value: today } });
    fireEvent.click(screen.getByRole('button', { name: 'Mark form complete' }));
    expect(onComplete).toHaveBeenCalledTimes(1);
  });
});

describe('registration dynamic declaration steps', () => {
  it('rechecks all declaration entries at final submit without catching historical dates', () => {
    const schema = [{
      id: 'declaration', title: 'Declarations', isRepeatable: true, rows: [
        { id: 'row', columns: [
          { span: 6, field: { id: 'd', type: 'date', label: 'Date', fieldName: 'declaration_date', required: true } },
          { span: 6, field: { id: 'e', type: 'date', label: 'Date established', fieldName: 'date_established', required: false } },
        ] },
      ],
    }];
    const answers = { declaration_date: today, declaration_date__1: past, date_established: past, date_established__1: past };
    expect(registrationDeclarationDateErrors(schema as never, answers)).toEqual([
      { stepId: 'declaration', fieldName: 'declaration_date__1', label: 'Date', message: DECLARATION_DATE_PAST_MESSAGE },
    ]);
    expect(registrationDeclarationDateErrors(schema as never, { ...answers, declaration_date__1: future })).toEqual([]);
  });

  it('applies the same picker minimum only to the declaration date', () => {
    const step = {
      id: 'declaration', title: 'Declarations & Acknowledgement', rows: [
        { id: 'row', columns: [
          { span: 6, field: { id: 'd', type: 'date', label: 'Date', fieldName: 'declaration_date', required: true } },
          { span: 6, field: { id: 'e', type: 'date', label: 'Date established', fieldName: 'date_established', required: false } },
        ] },
      ],
    };
    render(<QueryClientProvider client={client()}>
      <RegistrationStepRenderer
        step={step as never}
        data={{ declaration_date: past, date_established: past }}
        errors={{}}
        onChange={() => {}}
      />
    </QueryClientProvider>);
    expect(screen.getByLabelText('Date', { selector: 'input' })).toHaveAttribute('min', today);
    expect(screen.getByLabelText('Date established', { selector: 'input' })).not.toHaveAttribute('min');
  });
});
