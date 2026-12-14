import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { useState } from 'react';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';

const h = vi.hoisted(() => ({
  rpc: vi.fn(),
  upload: vi.fn(),
  insert: vi.fn(),
  existingProofs: [] as unknown[],
}));

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    rpc: (...args: unknown[]) => h.rpc(...args),
    storage: { from: () => ({ upload: (...args: unknown[]) => h.upload(...args) }) },
    from: () => ({
      insert: (...args: unknown[]) => h.insert(...args),
      select: () => ({ eq: () => Promise.resolve({ data: h.existingProofs, error: null }) }),
    }),
  },
}));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'user-1' } }) }));
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn(), info: vi.fn() } }));

import { OfflinePaymentDialog } from '@/components/payments/OfflinePaymentDialog';
import { ApplicationPaymentStep } from '@/components/applications/ApplicationPaymentStep';
import { resolvePaymentStep, type PaymentStateSummary } from '@/lib/applicationPaymentStep';

const APP = '11111111-1111-1111-1111-111111111111';
const assessment = {
  found: true, assessment_id: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', currency: 'XCD',
  assessed_total: 50, outstanding: 50, lines: [],
};

let saveResult: unknown;
let declareResult: unknown;
let saveError: unknown;
const calls = (name: string) => h.rpc.mock.calls.filter((c) => c[0] === name).length;

const proof = () => new File(['%PDF-1.7 slip'], 'deposit-slip.pdf', { type: 'application/pdf' });

const fillDetails = async () => {
  await screen.findByText(/Amount payable/);
  fireEvent.change(screen.getByLabelText(/Bank \/ institution/), { target: { value: 'Republic Bank' } });
  fireEvent.change(screen.getByLabelText(/Reference \/ cheque number/), { target: { value: 'RB-778812' } });
};
// The proof is listed once its format and content have been checked.
const attachProof = async () => {
  fireEvent.change(screen.getByLabelText(/Proof of payment/), { target: { files: [proof()] } });
  await screen.findByText('deposit-slip.pdf');
};
const submitButton = () => screen.getByRole('button', { name: 'Submit payment' });

let errorSpy: ReturnType<typeof vi.spyOn>;

beforeEach(() => {
  h.rpc.mockReset(); h.upload.mockReset(); h.insert.mockReset();
  h.existingProofs = [];
  saveResult = { ok: true, payment_id: 'pay-1', status: 'awaiting_proof' };
  declareResult = { ok: true, payment_id: 'pay-1', status: 'pending_verification' };
  saveError = null;
  h.rpc.mockImplementation(async (name: string) => {
    if (name === 'fee_assessment_state' || name === 'fee_assessment_ensure') return { data: assessment, error: null };
    if (name === 'submit_offline_payment') return saveError ? { data: null, error: saveError } : { data: saveResult, error: null };
    if (name === 'offline_payment_declare') return { data: declareResult, error: null };
    if (name === 'offline_payment_withdraw') return { data: { ok: true }, error: null };
    return { data: null, error: null };
  });
  h.upload.mockResolvedValue({ error: null });
  h.insert.mockResolvedValue({ error: null });
  errorSpy = vi.spyOn(console, 'error').mockImplementation(() => {});
});

afterEach(() => {
  // No React warning (such as "Function components cannot be given refs") and no runtime error.
  expect(errorSpy.mock.calls.map((c) => String(c[0]))).toEqual([]);
  errorSpy.mockRestore();
});

function Window(props: { onDeclared?: () => void; resumePaymentId?: string | null; onClosed?: () => void }) {
  const [open, setOpen] = useState(true);
  return (
    <OfflinePaymentDialog
      open={open}
      onOpenChange={(next) => { setOpen(next); if (!next) props.onClosed?.(); }}
      applicationId={APP}
      resumePaymentId={props.resumePaymentId}
      onDeclared={props.onDeclared}
    />
  );
}

describe('Record offline payment window', () => {
  it('needs the details and a proof file before it can be submitted', async () => {
    render(<Window />);
    await fillDetails();
    expect(submitButton()).toBeDisabled();
    await attachProof();
    expect(submitButton()).toBeEnabled();
  });

  it('one submission saves, uploads proof, declares, and closes the window', async () => {
    const onDeclared = vi.fn();
    render(<Window onDeclared={onDeclared} />);
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());
    fireEvent.click(submitButton()); // double click

    await waitFor(() => expect(onDeclared).toHaveBeenCalledTimes(1));
    expect(calls('submit_offline_payment')).toBe(1);
    expect(h.upload).toHaveBeenCalledTimes(1);
    expect(h.insert).toHaveBeenCalledTimes(1);
    expect(calls('offline_payment_declare')).toBe(1);
    await waitFor(() => expect(screen.queryByText('Record offline payment')).not.toBeInTheDocument());
  });

  it('sends the full amount payable and the entered details', async () => {
    render(<Window />);
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());
    await waitFor(() => expect(calls('offline_payment_declare')).toBe(1));
    const args = h.rpc.mock.calls.find((c) => c[0] === 'submit_offline_payment')?.[1];
    expect(args).toMatchObject({
      _application_id: APP, _amount: 50, _offline_method: 'bank_transfer',
      _reference: 'RB-778812', _bank_name: 'Republic Bank',
    });
  });

  it('a server refusal is shown in the window, which stays open with the entries kept', async () => {
    saveResult = { ok: false, code: 'ALREADY_EXISTS', message: 'An offline payment for this application is already awaiting verification.' };
    const onClosed = vi.fn();
    render(<Window onClosed={onClosed} />);
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());

    expect(await screen.findByRole('alert')).toHaveTextContent('already awaiting verification');
    expect(onClosed).not.toHaveBeenCalled();
    expect(screen.getByLabelText(/Reference \/ cheque number/)).toHaveValue('RB-778812');
    expect(screen.getByText('deposit-slip.pdf')).toBeInTheDocument();
    expect(h.upload).not.toHaveBeenCalled();
    expect(calls('offline_payment_declare')).toBe(0);
  });

  it('a reference that was already used is refused with a plain message', async () => {
    saveError = { message: 'DUPLICATE_PAYMENT_REFERENCE' };
    render(<Window />);
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());
    expect(await screen.findByRole('alert')).toHaveTextContent(
      'This payment reference has already been submitted. Please verify your payment details.',
    );
    expect(h.upload).not.toHaveBeenCalled();
    // The refused reference cannot be sent again; a different one can.
    expect(submitButton()).toBeDisabled();
    fireEvent.change(screen.getByLabelText(/Reference \/ cheque number/), { target: { value: 'RB-778813' } });
    expect(screen.queryByRole('alert')).not.toBeInTheDocument();
    expect(submitButton()).toBeEnabled();
  });

  it('shows the method message under the field and keeps Submit payment disabled', async () => {
    render(<Window />);
    await fillDetails();
    await attachProof();
    const field = screen.getByLabelText(/Reference \/ cheque number/);
    for (const bad of ['ASDFGHJKL', '@#$%^&', '   ', 'A1'.repeat(20)]) {
      fireEvent.change(field, { target: { value: bad } });
      expect(screen.getByRole('alert')).toHaveTextContent('Please enter a valid bank transaction reference number.');
      expect(submitButton()).toBeDisabled();
    }
    fireEvent.change(field, { target: { value: 'FT26348/00912' } });
    expect(screen.queryByRole('alert')).not.toBeInTheDocument();
    expect(submitButton()).toBeEnabled();
    fireEvent.click(submitButton());
    await waitFor(() => expect(calls('offline_payment_declare')).toBe(1));
    expect(calls('submit_offline_payment')).toBe(1);
  });

  it('after a failed proof upload the details are not asked for or saved again', async () => {
    h.upload.mockResolvedValueOnce({ error: { message: 'network error' } });
    const onDeclared = vi.fn();
    render(<Window onDeclared={onDeclared} />);
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());

    expect(await screen.findByRole('alert')).toHaveTextContent('could not be uploaded');
    expect(screen.getByText('Payment details are saved')).toBeInTheDocument();
    expect(screen.queryByLabelText(/Reference \/ cheque number/)).not.toBeInTheDocument();
    expect(onDeclared).not.toHaveBeenCalled();

    fireEvent.click(submitButton());
    await waitFor(() => expect(onDeclared).toHaveBeenCalledTimes(1));
    expect(calls('submit_offline_payment')).toBe(1);
    expect(h.upload).toHaveBeenCalledTimes(2);
    expect(calls('offline_payment_declare')).toBe(1);
  });

  it('a declaration the server refuses is shown and the window stays open', async () => {
    declareResult = { ok: false, code: 'AMOUNT_CHANGED', message: 'The amount payable has changed since these details were saved. Withdraw this declaration and start again.' };
    const onDeclared = vi.fn();
    render(<Window onDeclared={onDeclared} />);
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());
    expect(await screen.findByRole('alert')).toHaveTextContent('amount payable has changed');
    expect(onDeclared).not.toHaveBeenCalled();
    expect(screen.getByRole('button', { name: 'Withdraw and start again' })).toBeInTheDocument();
  });

  it('saved details waiting for proof ask only for the proof', async () => {
    const onDeclared = vi.fn();
    render(<Window resumePaymentId="pay-9" onDeclared={onDeclared} />);
    expect(await screen.findByText('Payment details are saved')).toBeInTheDocument();
    expect(screen.queryByLabelText(/Reference \/ cheque number/)).not.toBeInTheDocument();
    expect(submitButton()).toBeDisabled();
    await attachProof();
    fireEvent.click(submitButton());
    await waitFor(() => expect(onDeclared).toHaveBeenCalledTimes(1));
    expect(calls('submit_offline_payment')).toBe(0);
    expect(h.rpc.mock.calls.find((c) => c[0] === 'offline_payment_declare')?.[1]).toEqual({ _payment_id: 'pay-9' });
  });

  it('refuses a proof file of the wrong type', async () => {
    render(<Window />);
    await fillDetails();
    fireEvent.change(screen.getByLabelText(/Proof of payment/), {
      target: { files: [new File(['x'], 'notes.txt', { type: 'text/plain' })] },
    });
    expect(await screen.findByRole('alert')).toHaveTextContent('Invalid file format. Please upload a PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX or PDF file.');
    expect(submitButton()).toBeDisabled();
  });
});

describe('Payment step with the offline window', () => {
  const choose: PaymentStateSummary = {
    ok: true, outstanding: 50, online: { available: false }, new_attempt_blocked: null,
    submission_eligible: false, attempt: null,
  };
  const declaredState: PaymentStateSummary = {
    ...choose, new_attempt_blocked: 'AWAITING_FINANCE', submission_eligible: true,
    attempt: { id: 'pay-1', mode: 'offline', status: 'pending_verification', amount: 50, currency: 'XCD', offline_method: 'bank_transfer', reference: 'RB-778812', proof_count: 1 },
  };

  function Step({ onDeclared }: { onDeclared: () => void }) {
    const [state, setState] = useState(choose);
    const decision = resolvePaymentStep({ feeAmount: 50, state });
    return (
      <>
        <ApplicationPaymentStep
          applicationId={APP}
          decision={decision}
          state={state}
          currency="XCD"
          loading={false}
          // The server summary after a refresh: declared once the declaration was accepted.
          onRefresh={() => setState(calls('offline_payment_declare') > 0 ? declaredState : choose)}
          onDeclared={onDeclared}
        />
        <button disabled={!decision.canSubmit}>Submit Application</button>
      </>
    );
  }

  it('after one offline submission the window is closed, the payment cannot be entered again and Submit Application opens', async () => {
    const onDeclared = vi.fn();
    render(<Step onDeclared={onDeclared} />);
    expect(screen.getByRole('button', { name: 'Submit Application' })).toBeDisabled();
    expect(screen.getByRole('button', { name: 'Online payment unavailable' })).toBeDisabled();

    fireEvent.click(screen.getByRole('button', { name: 'Pay Offline' }));
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());

    await waitFor(() => expect(screen.queryByText('Record offline payment')).not.toBeInTheDocument());
    expect(screen.queryByRole('button', { name: 'Pay Offline' })).not.toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Submit Application' })).toBeEnabled();
    expect(onDeclared).toHaveBeenCalledTimes(1);
    expect(calls('submit_offline_payment')).toBe(1);
  });

  it('a refused submission keeps the window open on the same entries', async () => {
    saveResult = { ok: false, code: 'INVALID', message: 'Enter the bank name.' };
    render(<Step onDeclared={vi.fn()} />);
    fireEvent.click(screen.getByRole('button', { name: 'Pay Offline' }));
    await fillDetails();
    await attachProof();
    fireEvent.click(submitButton());
    expect(await screen.findByRole('alert')).toHaveTextContent('Enter the bank name.');
    expect(screen.getByLabelText(/Reference \/ cheque number/)).toHaveValue('RB-778812');
    expect(screen.getByRole('button', { name: 'Submit Application', hidden: true })).toBeDisabled();
  });
});
