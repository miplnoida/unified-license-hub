import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { formatFileSize as formatSize } from '@/lib/fileSize';
import { useState, useRef } from 'react';
import { useAuth } from '@/contexts/AuthContext';
import { Button } from '@/components/ui/button';
import { toast } from 'sonner';
import { Upload, Loader2, ShieldCheck, Plus, FileText } from 'lucide-react';
import { secureUpload, validateFile, ACCEPT_STRING, MAX_FILE_SIZE } from '@/lib/secureFileUpload';
import { RemoveFileButton } from '@/components/shared/RemoveFileButton';
import { checkSupportingDocumentDuplicates, duplicateDocumentWarning } from '@/lib/supportingDocumentDuplicates';

interface DocumentUploadProps {
  entityType: string;
  entityId: string;
  onUploaded: () => void;
}

export function DocumentUpload({ entityType, entityId, onUploaded }: DocumentUploadProps) {
  const { user } = useAuth();
  const [stagedFiles, setStagedFiles] = useState<File[]>([]);
  const [uploading, setUploading] = useState(false);
  const fileRef = useRef<HTMLInputElement>(null);
  const selecting = useRef(false);
  const [checking, setChecking] = useState(false);
  const [warning, setWarning] = useState('');

  const handleFilesSelected = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files || []);
    e.target.value = '';
    if (!files.length || selecting.current || uploading) return;
    selecting.current = true;
    setChecking(true);
    setWarning('');
    try {
    const { accepted, duplicates } = await checkSupportingDocumentDuplicates(files, entityType, entityId, stagedFiles.map(file => file.name));
    if (duplicates.length) setWarning(duplicateDocumentWarning(duplicates));

    const validFiles: File[] = [];
    for (const file of accepted) {
      const validation = validateFile(file, { field: uploadField });
      if (!validation.valid) {
        toast.error(`${file.name}: ${validation.error}`);
      } else {
        validFiles.push(file);
      }
    }

    setStagedFiles(prev => [...prev, ...validFiles]);
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Unable to check existing documents.';
      setWarning(message); toast.error(message);
    } finally { selecting.current = false; setChecking(false); }
  };

  const removeFile = (index: number) => {
    setStagedFiles(prev => prev.filter((_, i) => i !== index));
  };

  const handleUploadAll = async () => {
    if (!user || stagedFiles.length === 0 || uploading || selecting.current) return;
    setUploading(true);

    let successCount = 0;
    try {
    const { accepted, duplicates } = await checkSupportingDocumentDuplicates(stagedFiles, entityType, entityId);
    if (duplicates.length) setWarning(duplicateDocumentWarning(duplicates));
    setStagedFiles(accepted);
    for (const file of accepted) {
      const result = await secureUpload(file, user.id, entityType, entityId);
      if (result.success) {
        successCount++;
        setStagedFiles(previous => previous.filter(item => item !== file));
      } else {
        toast.error(`Failed to upload ${file.name}: ${result.error}`);
      }
    }

    } catch (error) {
      const message = error instanceof Error ? error.message : 'Unable to check existing documents.';
      setWarning(message); toast.error(message);
    } finally {
    if (successCount > 0) {
      toast.success(`${successCount} document${successCount > 1 ? 's' : ''} uploaded securely`);
      onUploaded();
    }

    setUploading(false);
    }
  };


  const uploadField = `documents-${entityType}-${entityId ?? 'general'}`;

  return (
    <div className="space-y-3">
      <input
        ref={fileRef}
        type="file"
        className="hidden"
        onChange={event => void handleFilesSelected(event)}
        aria-label="Select supporting documents"
        accept={ACCEPT_STRING}
        multiple
      />

      {warning && <p role="alert" className="text-sm text-destructive">{warning}</p>}
      <UploadRuleNote field={uploadField} />

      {/* Staged files list */}
      {stagedFiles.length > 0 && (
        <div className="space-y-2 rounded-md border border-border p-3">
          {stagedFiles.map((file, idx) => (
            <div key={`${file.name}-${idx}`} className="flex items-center justify-between gap-2 text-sm">
              <div className="flex items-center gap-2 min-w-0">
                <FileText className="h-4 w-4 shrink-0 text-muted-foreground" />
                <span className="truncate">{file.name}</span>
                <span className="text-xs text-muted-foreground shrink-0">({formatSize(file.size)})</span>
              </div>
              <RemoveFileButton name={file.name} className="h-6 w-6" onRemove={() => removeFile(idx)} disabled={uploading} />
            </div>
          ))}
        </div>
      )}

      <div className="flex items-center gap-2 flex-wrap">
        <Button
          variant="outline"
          size="sm"
          onClick={() => fileRef.current?.click()}
          disabled={uploading || checking}
        >
          <Plus className="h-4 w-4 mr-1" />
          {stagedFiles.length > 0 ? 'Add More' : 'Add Document'}
        </Button>

        {stagedFiles.length > 0 && (
          <Button data-rbac="settings.edit" size="sm" onClick={handleUploadAll} disabled={uploading || checking}>
            {uploading ? (
              <><Loader2 className="h-4 w-4 mr-1 animate-spin" />Uploading {stagedFiles.length} file{stagedFiles.length > 1 ? 's' : ''}...</>
            ) : (
              <><Upload className="h-4 w-4 mr-1" />Upload {stagedFiles.length} file{stagedFiles.length > 1 ? 's' : ''}</>
            )}
          </Button>
        )}

        <div className="flex items-center gap-1 text-xs text-muted-foreground">
          <ShieldCheck className="h-3 w-3" />
          <span>Max {MAX_FILE_SIZE / (1024 * 1024)}MB · Private storage</span>
        </div>
      </div>
    </div>
  );
}
