import { supabase } from '@/integrations/supabase/client';
import { secureUpload } from '@/lib/secureFileUpload';

/** Upload first, then detach only the selected attachment; never overwrite stored bytes. */
export async function replaceSupportingDocument(file: File, attachment: {
  id: string; source: 'documents' | 'file_uploads'; uploaded_by: string | null; entity_type: string;
}, scope: { userId: string; entityType: string; entityId: string }) {
  if (attachment.uploaded_by !== scope.userId || attachment.entity_type !== scope.entityType) {
    throw new Error('This document cannot be replaced from this screen.');
  }
  const uploaded = await secureUpload(file, scope.userId, scope.entityType, scope.entityId);
  if (!uploaded.success || !uploaded.fileUploadId) {
    throw new Error(uploaded.error || 'The replacement could not be uploaded. The original document is unchanged.');
  }
  const { data, error } = await supabase.from(attachment.source).delete()
    .eq('id', attachment.id).eq('entity_type', scope.entityType).eq('entity_id', scope.entityId)
    .eq('uploaded_by', scope.userId).select('id');
  if (error || !data?.length) {
    throw new Error('The new document was uploaded, but the original could not be removed. Both documents have been retained; refresh and check your access.');
  }
}