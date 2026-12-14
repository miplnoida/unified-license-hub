import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { reportUploadError, uploadAccept, uploadFileError } from '@/lib/uploadRules';
import { formatFileSize as formatSize } from '@/lib/fileSize';
import { useState, useEffect, useCallback } from 'react';
import { accessCheckedFileUrl } from '@/lib/accessCheckedFile';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { RemoveFileButton } from '@/components/shared/RemoveFileButton';
import { formatDateOnly } from '@/lib/datetime';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Badge } from '@/components/ui/badge';
import { toast } from 'sonner';
import { Upload, FileText, Loader2 } from 'lucide-react';

interface Attachment {
  id: string;
  payment_id: string;
  file_name: string;
  file_path: string;
  file_size: number;
  mime_type: string;
  bucket_name: string;
  uploaded_by: string;
  created_at: string;
}

const MAX_FILE_SIZE = 10 * 1024 * 1024; // 10MB
const ALLOWED_TYPES = [
  'application/pdf', 'image/jpeg', 'image/png', 'image/webp',
  'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
];

interface Props {
  paymentId: string;
  readOnly?: boolean;
}

export function PaymentAttachments({ paymentId, readOnly = false }: Props) {
  const { user } = useAuth();
  const [attachments, setAttachments] = useState<Attachment[]>([]);
  const [uploading, setUploading] = useState(false);
  const [loading, setLoading] = useState(true);

  const loadAttachments = useCallback(async () => {
    const { data, error } = await supabase
      .from('payment_attachments' as any)
      .select('*')
      .eq('payment_id', paymentId)
      .order('created_at', { ascending: false });
    if (!error) setAttachments((data || []) as any);
    setLoading(false);
  }, [paymentId]);

  useEffect(() => { loadAttachments(); }, [loadAttachments]);

  const handleUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files ?? []);
    e.target.value = '';
    if (!files.length || !user) return;
    const uploadField = `payment-proof-${paymentId}`;
    let formatProblem: string | null = null;

    for (const file of files) {
      if (file.size > MAX_FILE_SIZE) {
        toast.error(`${file.name} exceeds 10MB limit`);
        continue;
      }
      const formatError = await uploadFileError(file, 'any');
      if (formatError) { formatProblem = formatError; reportUploadError(uploadField, formatError); continue; }
      // Duplicate check
      if (attachments.some(a => a.file_name === file.name)) {
        toast.error(`${file.name} is already uploaded`);
        continue;
      }

      setUploading(true);
      const filePath = `${user.id}/${paymentId}/${Date.now()}_${file.name}`;
      const { error: uploadErr } = await supabase.storage
        .from('payment-documents')
        .upload(filePath, file, { contentType: file.type });

      if (uploadErr) {
        toast.error(`Upload failed: ${uploadErr.message}`);
        setUploading(false);
        continue;
      }

      const { error: insertErr } = await supabase.from('payment_attachments' as any).insert({
        payment_id: paymentId,
        file_name: file.name,
        file_path: filePath,
        file_size: file.size,
        mime_type: file.type,
        bucket_name: 'payment-documents',
        uploaded_by: user.id,
      } as any);

      if (insertErr) {
        toast.error(`Failed to save record: ${insertErr.message}`);
      } else {
        toast.success(`${file.name} uploaded`);
      }
      setUploading(false);
    }
    if (!formatProblem) reportUploadError(uploadField, null);
    loadAttachments();
  };

  /** Access is re-checked by the storage rule on every open. */
  const loadFile = async (att: Attachment): Promise<string> => {
    const { data, error } = await accessCheckedFileUrl(att.bucket_name, att.file_path);
    if (error || !data?.signedUrl) throw new Error('This file is not available.');
    return data.signedUrl;
  };

  const handleDelete = async (att: Attachment) => {
    if (readOnly || !user || att.uploaded_by !== user.id) throw new Error('This attachment cannot be removed.');
    const { data, error } = await supabase.from('payment_attachments' as any).delete().eq('id', att.id)
      .eq('payment_id', paymentId).eq('uploaded_by', user.id).select('id');
    if (error) throw new Error(error.message);
    if (!data?.length) throw new Error('The attachment could not be removed. Refresh and check your access.');
    toast.success('Attachment removed');
    loadAttachments();
  };


  if (loading) return <div className="flex items-center gap-2 text-sm text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" />Loading attachments...</div>;

  return (
    <div className="space-y-3">
      <div className="flex items-center justify-between">
        <h4 className="text-sm font-medium">Supporting Documents</h4>
        {!readOnly && (
          <label className="cursor-pointer">
            <Input
              type="file"
              className="hidden"
              multiple
              accept={uploadAccept('any')}
              onChange={handleUpload}
              disabled={uploading}
            />
            <Button data-rbac="fee_management.edit" variant="outline" size="sm" asChild disabled={uploading}>
              <span>
                {uploading ? <Loader2 className="h-3 w-3 mr-1.5 animate-spin" /> : <Upload className="h-3 w-3 mr-1.5" />}
                Upload Proof
              </span>
            </Button>
          </label>
        )}
      </div>
      {!readOnly && <UploadRuleNote field={`payment-proof-${paymentId}`} />}

      {attachments.length === 0 ? (
        <p className="text-xs text-muted-foreground py-2">No documents uploaded yet.</p>
      ) : (
        <div className="space-y-2">
          {attachments.map(att => (
            <div key={att.id} className="flex items-center gap-3 rounded-md border p-2.5 text-sm">
              <FileText className="h-4 w-4 text-muted-foreground shrink-0" />
              <div className="flex-1 min-w-0">
                <FileReviewActions
                  parts={['name', 'hint']}
                  file={{ name: att.file_name, type: att.mime_type, path: att.file_path }}
                  load={() => loadFile(att)}
                />
                <p className="text-xs text-muted-foreground">{formatSize(att.file_size)} · {formatDateOnly(att.created_at)}</p>
              </div>
              <div className="flex items-center gap-1 shrink-0">
                <FileReviewActions
                  parts={['actions']}
                  file={{ name: att.file_name, type: att.mime_type, path: att.file_path }}
                  load={() => loadFile(att)}
                />
                {!readOnly && att.uploaded_by === user?.id && (
                  <RemoveFileButton name={att.file_name} onRemove={() => handleDelete(att)} disabled={uploading} className="h-7 w-7" />
                )}
              </div>
            </div>
          ))}
        </div>
      )}
      {!readOnly && (
        <p className="text-xs text-muted-foreground">
          Accepted: PDF, JPG, PNG, DOC/DOCX · Max 10MB per file
        </p>
      )}
    </div>
  );
}
