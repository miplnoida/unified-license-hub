import Swal from 'sweetalert2';

/** Cancellation never authorizes a payment change; the comment is returned only on Yes. */
export async function confirmPaymentApproval(comment: string, requireComment = false): Promise<string | null> {
  const result = await Swal.fire<string>({
    title: 'Approve this payment?',
    text: 'Are you sure you want to approve this payment? You can add a comment below.',
    icon: 'question',
    input: 'textarea',
    inputLabel: requireComment ? 'Comment (required)' : 'Comment (optional)',
    inputValue: comment,
    showCancelButton: true,
    confirmButtonText: 'Yes, approve',
    cancelButtonText: 'No, cancel',
    focusCancel: true,
    reverseButtons: true,
    // The confirmation must remain keyboard-accessible above the Payment Details dialog.
    target: document.querySelector<HTMLElement>('[role="dialog"][data-state="open"]') ?? document.body,
    inputValidator: (value) => requireComment && !value.trim() ? 'Please enter a comment before approving.' : undefined,
  });
  return result.isConfirmed ? (result.value ?? '').trim() : null;
}