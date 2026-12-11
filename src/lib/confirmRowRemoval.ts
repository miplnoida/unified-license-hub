import Swal from 'sweetalert2';

/** Asks before a row or entry of a form is removed. Resolves true only on an explicit Yes. */
export async function confirmRowRemoval(what: string): Promise<boolean> {
  const result = await Swal.fire({
    title: `Delete ${what}?`,
    text: `Anything entered in ${/^row\b/i.test(what) ? 'this row' : 'this entry'} will be deleted. This cannot be undone.`,
    icon: 'warning',
    showCancelButton: true,
    confirmButtonText: 'Yes, delete',
    cancelButtonText: 'Cancel',
    confirmButtonColor: '#dc2626',
    reverseButtons: true,
    focusCancel: true,
  });
  return result.isConfirmed === true;
}

/** Asks before an uploaded file is removed from an attachment list or form answer. */
export async function confirmFileRemoval(fileName?: string): Promise<boolean> {
  const result = await Swal.fire({
    title: 'Remove this file?',
    text: fileName ? `"${fileName}" will be removed. You can upload the correct file afterwards.` : 'The uploaded file will be removed. You can upload the correct file afterwards.',
    icon: 'warning',
    showCancelButton: true,
    confirmButtonText: 'Yes, remove',
    cancelButtonText: 'Cancel',
    confirmButtonColor: '#dc2626',
    reverseButtons: true,
    focusCancel: true,
  });
  return result.isConfirmed === true;
}
