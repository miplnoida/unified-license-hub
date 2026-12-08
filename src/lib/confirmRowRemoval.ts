import Swal from 'sweetalert2';

/** Asks before a row or entry of a form is removed. Resolves true only on an explicit Yes. */
export async function confirmRowRemoval(what: string): Promise<boolean> {
  const result = await Swal.fire({
    title: `Delete ${what}?`,
    text: 'Anything entered in it will be removed. This cannot be undone.',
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
