import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { SweetAlertOptions } from 'sweetalert2';
import { confirmPaymentApproval } from '@/lib/confirmPaymentApproval';

const { fire } = vi.hoisted(() => ({ fire: vi.fn<(options: SweetAlertOptions) => Promise<{ isConfirmed: boolean; value?: string }>>() }));
vi.mock('sweetalert2', () => ({ default: { fire } }));

beforeEach(() => vi.clearAllMocks());

describe('Payment approval confirmation', () => {
  it('No does not authorize approval, even with a comment', async () => {
    fire.mockResolvedValue({ isConfirmed: false, value: 'Approved' });
    expect(await confirmPaymentApproval('Existing comment')).toBeNull();
  });

  it('Yes returns the entered comment for approval', async () => {
    fire.mockResolvedValue({ isConfirmed: true, value: '  Receipt checked  ' });
    expect(await confirmPaymentApproval('')).toBe('Receipt checked');
  });

  it('offline approval permits Yes without a comment', async () => {
    fire.mockResolvedValue({ isConfirmed: true, value: '' });
    expect(await confirmPaymentApproval('')).toBe('');
  });

  it('preserves the required comment rule for the existing received-and-verify action', async () => {
    fire.mockResolvedValue({ isConfirmed: false });
    await confirmPaymentApproval('', true);
    const options = fire.mock.calls[0]?.[0];
    if (typeof options !== 'object' || !options || !('inputValidator' in options) || typeof options.inputValidator !== 'function') {
      throw new Error('Missing comment validator');
    }
    const validate = options.inputValidator as (value: string) => unknown;
    expect(validate('')).toBe('Please enter a comment before approving.');
    expect(validate('Bank receipt checked')).toBeUndefined();
  });
});