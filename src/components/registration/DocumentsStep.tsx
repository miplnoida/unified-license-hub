import { useEffect, useState, useRef } from 'react';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Upload, FileText, Trash2, AlertCircle, Image, File, Eye, Download, RefreshCw } from 'lucide-react';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { recordRegistrationUpload, registrationUploadFolder, signRegistrationFile } from '@/lib/registrationFileAccess';
import { saveBlobAs } from '@/lib/accessCheckedFile';
import type { DocumentMeta } from '@/hooks/useRegistrationForm';
import Swal from 'sweetalert2';
import {
  DEFAULT_ALLOWED_EXTENSIONS,
  DEFAULT_ALLOWED_MIME_TYPES,
  isAllowedFile,
  splitAllowedTypes,
  getFileExtension,
  normalizeMime,
} from '@/lib/fileValidation';
import { isEffectiveRequired, visibleDocumentTypes } from '@/lib/registrationItemVisibility';
import { SecurityScanningNotice } from '@/components/registration/SecurityScanningNotice';


interface DocTypeConfig {
  label: string;
  required: boolean;
  allowedTypes: string[];
  maxSizeMB: number;
  /** Admin-controlled visibility; `false` hides the type from applicants. */
  visible?: boolean;
}

interface Props {
  documents: DocumentMeta[];
  onAddDocument: (doc: DocumentMeta) => void;
  onRemoveDocument: (docId: string) => void;
  errors: Record<string, string>;
  documentTypes?: DocTypeConfig[];
}


const DEFAULT_ALLOWED_TYPES = DEFAULT_ALLOWED_MIME_TYPES;
const DEFAULT_MAX_SIZE_MB = 5;

const DEFAULT_DOCUMENT_LABELS = [
  'Certificate of Incorporation',
  'Business Registration Certificate',
  'Tax Identification Certificate',
  'Board Resolution',
  'Proof of Capital/Financial Statements',
  'ID of Principal Officers',
  'Other Supporting Document',
];

function formatSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

function getFileIcon(type: string) {
  if (type === 'application/pdf') return <FileText className="h-5 w-5 text-red-500" />;
  if (type.startsWith('image/')) return <Image className="h-5 w-5 text-blue-500" />;
  return <File className="h-5 w-5 text-muted-foreground" />;
}

function documentKey(label: string): string {
  return label.trim().toLowerCase().replace(/\s+/g, '_');
}

export function DocumentsStep({ documents, onAddDocument, onRemoveDocument, errors, documentTypes }: Props) {
  // Hidden document types never reach the applicant: no upload control, no
  // required marker, no validation. Files already uploaded for them are kept.
  const effectiveTypes = documentTypes ? visibleDocumentTypes(documentTypes) : undefined;
  const labels = effectiveTypes ? effectiveTypes.map(d => d.label) : DEFAULT_DOCUMENT_LABELS;
  const maxSizeMB = effectiveTypes?.[0]?.maxSizeMB ?? DEFAULT_MAX_SIZE_MB;
  const allowedTypes = DEFAULT_ALLOWED_TYPES;

  const [uploading, setUploading] = useState(false);
  const [downloading, setDownloading] = useState(false);
  const [selectedLabel, setSelectedLabel] = useState(labels[0]);
  const [replaceMode, setReplaceMode] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const selectedConfig = effectiveTypes?.find(d => d.label === selectedLabel);
  const selectedKey = documentKey(selectedLabel || labels[0] || 'document');
  const selectedError = errors[`document.${selectedKey}`];
  const fileRequired = isEffectiveRequired(selectedConfig);
  const existingDoc = documents.find(d => (d.documentKey || documentKey(d.label)) === selectedKey);
  const configuredAllowedTypes = selectedConfig?.allowedTypes?.length ? selectedConfig.allowedTypes : allowedTypes;
  // Supporting Documents excludes WebP even when legacy configuration lists it.
  const permittedTypes = configuredAllowedTypes.filter(type => !['webp', '.webp', 'image/webp'].includes(type.trim().toLowerCase()));
  const effectiveAllowedTypes = permittedTypes.length ? permittedTypes : DEFAULT_ALLOWED_TYPES;
  const effectiveMaxSizeMB = selectedConfig?.maxSizeMB ?? maxSizeMB;
  const allowedTypeDetails = splitAllowedTypes(effectiveAllowedTypes);
  const effectiveAllowedExtensions = allowedTypeDetails.extensions.length
    ? allowedTypeDetails.extensions
    : DEFAULT_ALLOWED_EXTENSIONS;
  const acceptedFormats = effectiveAllowedExtensions
    .map(extension => extension.slice(1).toUpperCase())
    .join(', ');
  const restrictionText = `Accepted formats: ${acceptedFormats} • Maximum file size: ${effectiveMaxSizeMB} MB per file.`;
  // An explicitly configured but fully hidden list means the applicant has
  // nothing to upload — render nothing rather than an empty type dropdown.
  const hasNothingToUpload = !!effectiveTypes && effectiveTypes.length === 0;


  useEffect(() => {
    if (!labels.includes(selectedLabel)) setSelectedLabel(labels[0]);
  }, [labels, selectedLabel]);

  const handleFileSelect = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    if (getFileExtension(file.name) === '.webp' || normalizeMime(file.type) === 'image/webp') {
      toast.error(`Invalid file type. Allowed: ${effectiveAllowedExtensions.join(', ')}`);
      if (fileInputRef.current) fileInputRef.current.value = '';
      return;
    }

    if (existingDoc && !replaceMode) {
      toast.warning('Only one active file is allowed for this document type. Use Replace to upload a new file.');
      if (fileInputRef.current) fileInputRef.current.value = '';
      return;
    }

    const effectiveMaxSizeBytes = effectiveMaxSizeMB * 1024 * 1024;

    const validation = isAllowedFile(file, {
      allowedTypes: effectiveAllowedTypes,
      maxSizeBytes: effectiveMaxSizeBytes,
    });
    if (!validation.valid) {
      toast.error(validation.error || `Invalid file type. Allowed: ${effectiveAllowedExtensions.join(', ')}`);
      if (fileInputRef.current) fileInputRef.current.value = '';
      return;
    }

    setUploading(true);
    try {
      const fileExt = file.name.split('.').pop()?.toLowerCase() || 'pdf';
      const filePath = `${await registrationUploadFolder(crypto.randomUUID())}/${Date.now()}.${fileExt}`;

      const { error: uploadError } = await supabase.storage
        .from('secure-documents')
        .upload(filePath, file, { contentType: file.type });

      if (uploadError) {
        toast.error('Upload failed: ' + uploadError.message);
        return;
      }
      await recordRegistrationUpload(filePath);


      const doc: DocumentMeta = {
        id: existingDoc?.id || crypto.randomUUID(),
        name: file.name,
        size: file.size,
        type: file.type,
        path: filePath,
        label: selectedLabel,
        documentKey: selectedKey,
      };

      if (existingDoc?.path) {
        await supabase.storage.from('secure-documents').remove([existingDoc.path]);
      }
      onAddDocument(doc);
      setReplaceMode(false);
      toast.success(`${file.name} uploaded successfully`);
    } catch (err) {
      console.error('Upload error:', err);
      toast.error(err instanceof Error ? err.message : 'Upload failed. Please try again.');
    } finally {
      setUploading(false);
      if (fileInputRef.current) fileInputRef.current.value = '';
    }
  };

  const handleRemove = async (doc: DocumentMeta) => {
    const result = await Swal.fire({
      title: 'Remove this document?',
      text: doc.name,
      icon: 'warning',
      showCancelButton: true,
      confirmButtonText: 'Remove',
      confirmButtonColor: '#dc2626',
    });
    if (!result.isConfirmed) return;
    try {
      await supabase.storage.from('secure-documents').remove([doc.path]);
    } catch { /* intentionally ignored */ }
    onRemoveDocument(doc.id);
    setReplaceMode(false);
    toast.info(`${doc.name} removed`);
  };

  const handleReplace = async () => {
    if (!existingDoc) return;
    const result = await Swal.fire({
      title: 'Replace existing document?',
      text: `Uploading a new file will replace ${existingDoc.name}.`,
      icon: 'warning',
      showCancelButton: true,
      confirmButtonText: 'Replace',
    });
    if (!result.isConfirmed) return;
    setReplaceMode(true);
    setTimeout(() => fileInputRef.current?.click(), 0);
  };

  const openSignedUrl = async (doc: DocumentMeta, download = false) => {
    if (download) setDownloading(true);
    try {
      const url = await signRegistrationFile(doc.path, 300);
      if (!url) throw new Error('Document access is unavailable.');
      if (download) {
        const response = await fetch(url);
        if (!response.ok) throw new Error('Document could not be retrieved.');
        saveBlobAs(await response.blob(), doc.name);
        return;
      }
      const a = window.document.createElement('a');
      a.href = url;
      a.target = '_blank';
      a.rel = 'noopener noreferrer';
      a.click();
    } catch {
      toast.error(download ? 'Unable to download document. Please try again.' : 'Unable to open document');
    } finally {
      if (download) setDownloading(false);
    }
  };

  if (hasNothingToUpload) return null;

  return (
    <div className="space-y-6">
      <SecurityScanningNotice restrictionText={restrictionText} />
      <div className="form-section">
        <h3 className="text-lg font-semibold text-foreground">Supporting Documents</h3>
        <p className="text-sm text-muted-foreground">
          Upload supporting documents for your registration.
        </p>
        <p className="text-sm text-muted-foreground">{restrictionText}</p>

        {/* Upload area */}
        <div className="mt-4 space-y-4">
          <div className="grid md:grid-cols-2 gap-4">
            <div className="space-y-2">
              <Label htmlFor="document-type">
                Document Type <span className="text-destructive ml-0.5" aria-hidden="true">*</span>
              </Label>
              <select
                id="document-type"
                value={selectedLabel}
                onChange={e => { setSelectedLabel(e.target.value); setReplaceMode(false); }}
                aria-required="true"
                className="flex h-10 w-full rounded-md border border-input bg-background px-3 py-2 text-sm ring-offset-background focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              >
                {labels.map(label => (
                  <option key={label} value={label}>{label}</option>
                ))}
              </select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="doc-upload">
                File {fileRequired && <span className="text-destructive ml-0.5" aria-hidden="true">*</span>}
              </Label>
              <div className="flex gap-2">
                <input
                  ref={fileInputRef}
                  type="file"
                  accept={effectiveAllowedExtensions.join(',')}
                  onChange={handleFileSelect}
                  className="hidden"
                  id="doc-upload"
                  aria-required={fileRequired}
                  aria-invalid={!!selectedError}
                  aria-describedby={selectedError ? `document-${selectedKey}-error` : undefined}
                />
                <Button
                  type="button"
                  variant="outline"
                  className={`w-full ${selectedError ? 'border-destructive focus-visible:ring-destructive' : ''}`}
                  onClick={() => fileInputRef.current?.click()}
                  disabled={uploading || (!!existingDoc && !replaceMode)}
                  aria-invalid={!!selectedError}
                  aria-describedby={selectedError ? `document-${selectedKey}-error` : undefined}
                >
                  {uploading ? (
                    <>Uploading...</>
                  ) : (
                    <>
                      <Upload className="h-4 w-4 mr-2" />
                      Choose File
                    </>
                  )}
                </Button>
              </div>
              {existingDoc && !replaceMode && (
                <p className="text-xs text-muted-foreground">A file is already attached for this document type.</p>
              )}
              {selectedError && !existingDoc && (
                <p id={`document-${selectedKey}-error`} role="alert" className="text-sm text-destructive">
                  {selectedError}
                </p>
              )}
            </div>
          </div>

          {existingDoc && (
            <div className="rounded-lg border border-border p-3 flex flex-col sm:flex-row sm:items-center justify-between gap-3 bg-muted/20">
              <div className="flex items-center gap-3 min-w-0">
                {getFileIcon(existingDoc.type)}
                <div className="min-w-0">
                  <p className="text-sm font-medium truncate">{existingDoc.name}</p>
                  <p className="text-xs text-muted-foreground">{existingDoc.label} • {formatSize(existingDoc.size)}</p>
                </div>
              </div>
              <div className="flex items-center gap-2 flex-wrap">
                <Button type="button" size="sm" variant="outline" onClick={() => openSignedUrl(existingDoc)}><Eye className="h-4 w-4 mr-1" />View</Button>
                <Button data-rbac="registration_management.view" type="button" size="sm" variant="outline" disabled={downloading} onClick={() => openSignedUrl(existingDoc, true)}><Download className="h-4 w-4 mr-1" />{downloading ? 'Downloading...' : 'Download'}</Button>
                <Button type="button" size="sm" variant="outline" onClick={handleReplace}><RefreshCw className="h-4 w-4 mr-1" />Replace</Button>
                <Button data-rbac="registration_management.edit" type="button" size="sm" variant="ghost" className="text-destructive hover:text-destructive" onClick={() => handleRemove(existingDoc)}><Trash2 className="h-4 w-4 mr-1" />Remove</Button>
              </div>
            </div>
          )}

          {/* Info */}
          <div className="flex items-start gap-2 rounded-lg bg-muted/50 border border-border p-3 text-sm text-muted-foreground">
            <AlertCircle className="h-4 w-4 mt-0.5 shrink-0" />
            <div>
              <p>{restrictionText}</p>
              <p>Documents are stored securely and encrypted at rest.</p>
            </div>
          </div>
        </div>

        {/* Uploaded documents list */}
        {documents.length > 0 && (
          <div className="mt-6 space-y-2">
            <Label className="text-sm font-medium">Uploaded Documents ({documents.length})</Label>
            <div className="divide-y divide-border rounded-lg border border-border">
              {documents.map(doc => (
                <div key={doc.id} className="flex items-center justify-between p-3 hover:bg-muted/30 transition-colors">
                  <div className="flex items-center gap-3">
                    {getFileIcon(doc.type)}
                    <div>
                      <p className="text-sm font-medium text-foreground">{doc.name}</p>
                      <p className="text-xs text-muted-foreground">
                        {doc.label} • {formatSize(doc.size)}
                      </p>
                    </div>
                  </div>
                  <Button
                    type="button"
                    variant="ghost"
                    size="icon"
                    onClick={() => handleRemove(doc)}
                    className="text-destructive hover:text-destructive hover:bg-destructive/10"
                  >
                    <Trash2 className="h-4 w-4" />
                  </Button>
                </div>
              ))}
            </div>
          </div>
        )}

        {documents.length === 0 && (
          <div className="mt-6 rounded-lg border-2 border-dashed border-border p-8 text-center">
            <Upload className="h-8 w-8 mx-auto text-muted-foreground mb-2" />
            <p className="text-sm text-muted-foreground">No documents uploaded yet</p>
            <p className="text-xs text-muted-foreground mt-1">Upload supporting documents using the form above</p>
          </div>
        )}
      </div>
    </div>
  );
}
