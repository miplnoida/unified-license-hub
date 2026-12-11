import Swal from 'sweetalert2';
import { documentNameKey } from '@/lib/supportingDocumentDuplicates';

/** Screen-only guard: never uploads or changes the original attachment. */
export async function refuseSameDocumentReplacement(originalName: string, replacementName: string, chooseDifferentFile: () => void) {
  if (documentNameKey(originalName) !== documentNameKey(replacementName)) return false;
  await Swal.fire({
    title: 'Same document name',
    text: 'You are replacing your document with the same document. No need to replace it if this is the same document. Please choose a different one.',
    icon: 'warning', confirmButtonText: 'Choose a different file',
    // Open synchronously from the confirmation click to retain browser user activation.
    preConfirm: () => { chooseDifferentFile(); },
  });
  return true;
}