import { useState, useMemo, useCallback, useEffect } from 'react';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';
import { useSearchParams, useNavigate } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Badge } from '@/components/ui/badge';
import {
  Card, CardContent, CardHeader, CardTitle,
} from '@/components/ui/card';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription,
} from '@/components/ui/dialog';
import { Eye, Save, GitBranch, History, Loader2, AlertTriangle } from 'lucide-react';
import { VersionHistory } from '@/components/form-builder/VersionHistory';
import { FileImportDialog, type MultiSheetParseResult } from '@/components/form-builder/FileImport';
import { toast } from 'sonner';
import { useSectors, useSubSectors, useCategories, useServices } from '@/hooks/useMasterConfig';
import { useReturnTypes } from '@/hooks/useReturnsManagement';
import { FormBuilderFieldPalette } from '@/components/form-builder/FieldPalette';
import { SectionManager } from '@/components/form-builder/SectionManager';
import { FormBuilderFieldProperties } from '@/components/form-builder/FieldProperties';
import {
  useFormTemplate, useLatestVersion, useFormVersion, useFormVersions, useSaveFormTemplate,
  useFormFields, useFieldConditions, fieldRowsToSections,
} from '@/hooks/useFormTemplates';
import { displayVersion, summarizeVersions, templateStatusAfterSave, versionChips } from '@/lib/formVersionDraft';
import { useRegulator } from '@/contexts/RegulatorContext';
import { fieldTypes } from '@/components/form-builder/FieldPalette';
import { supabase } from '@/integrations/supabase/client';
import { useCan } from '@/hooks/useCan';
import { ScrollArea } from '@/components/ui/scroll-area';
import type { FormField, FormSection, FieldType, FormRow } from '@/types/formBuilder';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { migrateSectionsToRows, syncSectionFields, appendFieldToRows } from '@/lib/formRows';
import { FORM_FIELDS_REQUIRED_MESSAGE, formSectionsHaveField } from '@/lib/formFieldRequirement';
import { formMetadataErrors } from '@/lib/formMetadataValidation';

function toFieldName(label: string): string {
  return label.replace(/[^a-z0-9]/gi, '_').toLowerCase();
}

// Lightweight read-only field renderer used only by the preview dialog.
function FieldPreview({ field }: { field: FormField }) {
  const label = (
    <Label className="text-sm flex items-baseline gap-2">
      {field.lineCode && (
        <span className="font-mono text-xs text-muted-foreground">{field.lineCode}</span>
      )}
      <span>
        {field.label}
        {field.required && <span className="text-destructive ml-1">*</span>}
      </span>
    </Label>
  );
  let control: React.ReactNode;
  switch (field.type) {
    case 'textarea':
      control = <Textarea placeholder={field.placeholder} disabled rows={3} />;
      break;
    case 'paragraph':
      return <p className="text-sm text-muted-foreground whitespace-pre-wrap">{field.content}</p>;
    case 'heading': {
      const lvl = field.headingLevel || 3;
      const Tag = (`h${lvl}` as unknown) as keyof JSX.IntrinsicElements;
      return <Tag className="font-semibold">{field.label}</Tag>;
    }
    case 'select':
    case 'multi_select':
      control = (
        <Select disabled>
          <SelectTrigger><SelectValue placeholder={field.placeholder || 'Select...'} /></SelectTrigger>
          <SelectContent>
            {(field.options || []).map((opt) => (
              <SelectItem key={opt} value={opt}>{opt}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      );
      break;
    case 'radio':
      control = (
        <div className="space-y-1">
          {(field.options || []).map((opt) => (
            <div key={opt} className="flex items-center gap-2 text-sm">
              <input type="radio" disabled /> {opt}
            </div>
          ))}
        </div>
      );
      break;
    case 'checkbox':
      control = (
        <div className="space-y-1">
          {(field.options || []).map((opt) => (
            <div key={opt} className="flex items-center gap-2 text-sm">
              <input type="checkbox" disabled /> {opt}
            </div>
          ))}
        </div>
      );
      break;
    case 'file':
      control = <Input type="file" disabled />;
      break;
    case 'date':
      control = <Input type="date" disabled />;
      break;
    case 'number':
    case 'decimal':
      control = <Input type="number" placeholder={field.placeholder} disabled />;
      break;
    default:
      control = <Input type="text" placeholder={field.placeholder} disabled />;
  }
  return (
    <div className="space-y-1">
      {label}
      {control}
      {field.helpText && <p className="text-xs text-muted-foreground">{field.helpText}</p>}
    </div>
  );
}


function isValidSnapshotSections(snapshot: unknown): snapshot is FormSection[] {
  return Array.isArray(snapshot) && snapshot.every((section) => {
    if (!section || typeof section !== 'object') return false;
    const maybeSection = section as Partial<FormSection>;
    return typeof maybeSection.id === 'string'
      && typeof maybeSection.title === 'string'
      && Array.isArray(maybeSection.fields)
      && maybeSection.fields.every((field) => !!field && typeof field === 'object');
  });
}

export default function FormBuilder() {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  // The list merged the legacy internal type into licence-action forms; old
  // creation links must use the same required taxonomy rather than bypass it.
  const requestedFormType = searchParams.get('type') || 'pre_license';
  const formType = requestedFormType === 'internal' ? 'internal_license_action' : requestedFormType;
  const editId = searchParams.get('id');
  // Backend contract ("Manage form templates" RLS): every template write,
  // including inserts, requires super admin or scoped form_management.edit.
  const canSave = useCan('form_management', 'edit');
  const selectedVersionId = searchParams.get('versionId');
  const isViewMode = searchParams.get('mode') === 'view';
  const { activeRegulatorId } = useRegulator();

  const saveTemplateMutation = useSaveFormTemplate();

  const { data: existingTemplate, isFetched: templateFetched } = useFormTemplate(editId);
  const { data: latestVersion, isFetched: latestVersionFetched } = useLatestVersion(editId);
  const { data: selectedVersion, isFetched: selectedVersionFetched } = useFormVersion(
    editId && selectedVersionId ? selectedVersionId : null,
  );

  const { data: allVersions = [] } = useFormVersions(editId);
  const versionSummary = useMemo(() => summarizeVersions(allVersions as any[]), [allVersions]);
  const draftInProgress = versionSummary.draft;

  // One draft per form: a link that names an older (published or archived)
  // version opens the draft in progress instead, so saving can never replace
  // that draft with the older content.
  useEffect(() => {
    if (isViewMode || !editId || !selectedVersionId || !draftInProgress) return;
    if (!selectedVersionFetched || !selectedVersion) return;
    if (selectedVersion.status === 'draft' || selectedVersion.id === draftInProgress.id) return;
    const next = new URLSearchParams(searchParams);
    next.set('versionId', draftInProgress.id);
    navigate(`/admin/forms/create?${next.toString()}`, { replace: true });
    toast.info(`Opened ${displayVersion(draftInProgress.semantic_version, draftInProgress.version)} · Draft — the draft in progress for this form.`);
  }, [isViewMode, editId, selectedVersionId, selectedVersion, selectedVersionFetched, draftInProgress, searchParams, navigate]);

  // Active version: explicit selection wins, otherwise latest.
  const activeVersion = selectedVersionId ? selectedVersion : latestVersion;
  const activeVersionFetched = selectedVersionId ? selectedVersionFetched : latestVersionFetched;

  const {
    data: versionFieldRows = [],
    isFetched: fieldsFetched,
    isFetching: fieldsFetching,
  } = useFormFields(activeVersion?.id || null);
  const {
    data: versionConditionRows = [],
    isFetched: conditionsFetched,
    isFetching: conditionsFetching,
  } = useFieldConditions(activeVersion?.id || null);

  // An existing form is edited within its own regulator's taxonomy. A new form
  // may use any sector the person can read and belongs to that sector's
  // regulator; the remembered regulator is only the last-resort default.
  const taxonomyRegulatorId = (editId && (existingTemplate as any)?.regulator_id) || activeRegulatorId || undefined;
  const { data: dbSectors = [] } = useSectors(taxonomyRegulatorId);
  const { data: dbSubSectors = [] } = useSubSectors(taxonomyRegulatorId);
  const { data: dbCategories = [] } = useCategories(taxonomyRegulatorId);
  const { data: dbServices = [] } = useServices(taxonomyRegulatorId);

  const activeSectors = dbSectors.filter(s => s.status === 'active');

  const [sections, setSections] = useState<FormSection[]>([]);
  const [initialSections, setInitialSections] = useState<FormSection[]>([]);
  const [selectedField, setSelectedField] = useState<FormField | null>(null);
  const [selectedSectionId, setSelectedSectionId] = useState<string | null>(null);
  const [showPreview, setShowPreview] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const [showEmptyFieldError, setShowEmptyFieldError] = useState(false);
  const [metadataAttempted, setMetadataAttempted] = useState(false);
  const [metadataCheckName, setMetadataCheckName] = useState(true);
  const [formName, setFormName] = useState('');
  const [formDescription, setFormDescription] = useState('');
  const [tabName, setTabName] = useState('');
  const [formOrder, setFormOrder] = useState(0);
  const [selectedSector, setSelectedSector] = useState('');
  const formRegulatorId: string | null =
    (editId && (existingTemplate as any)?.regulator_id)
    || (dbSectors.find(x => x.id === selectedSector) as any)?.regulator_id
    || activeRegulatorId
    || null;
  const [selectedSubSector, setSelectedSubSector] = useState('');
  const [selectedCategory, setSelectedCategory] = useState('');
  const metadata = { form_type: formType, name: formName, sector_id: selectedSector, sub_sector_id: selectedSubSector, category_id: selectedCategory };
  const metadataErrors = metadataAttempted ? formMetadataErrors(metadata, metadataCheckName) : {};
  const validateMetadata = (checkName = true) => {
    setMetadataAttempted(true);
    setMetadataCheckName(checkName);
    const errors = formMetadataErrors(metadata, checkName);
    if (!Object.keys(errors).length) return true;
    toast.error('Please complete the required form details before saving.');
    const key = Object.keys(errors)[0];
    document.getElementById(`form-${key}`)?.focus();
    return false;
  };
  const [selectedService, setSelectedService] = useState('');
  const [selectedReturnTypeId, setSelectedReturnTypeId] = useState<string>('');
  const { data: returnTypes = [] } = useReturnTypes();
  const activeReturnTypes = (returnTypes || []).filter((rt: any) => rt.status === 'active');
  const [initialized, setInitialized] = useState(false);

  const validSnapshotSections = useMemo(
    () => (isValidSnapshotSections(activeVersion?.schema_snapshot) ? activeVersion.schema_snapshot : []),
    [activeVersion?.schema_snapshot],
  );
  const parsedSections = useMemo(() => {
    let result: FormSection[] = [];
    if (fieldsFetched && !fieldsFetching && validSnapshotSections.length > 0) {
      result = validSnapshotSections;
    } else if (versionFieldRows.length > 0) {
      result = fieldRowsToSections(versionFieldRows, versionConditionRows);
    }
    return migrateSectionsToRows(result);
  }, [versionFieldRows, versionConditionRows, fieldsFetched, fieldsFetching, validSnapshotSections]);
  const builderReady = !editId || (
    templateFetched
    && !!existingTemplate
    && activeVersionFetched
    && !!activeVersion
    && fieldsFetched
    && !fieldsFetching
    && conditionsFetched
    && !conditionsFetching
  );
  const hasNoFields = builderReady && !!editId && parsedSections.length === 0;

  useEffect(() => {
    if (import.meta.env.DEV && editId && builderReady) {
      console.debug('[FormBuilder] hydrate', {
        activeVersionId: activeVersion?.id ?? null,
        fieldRowCount: versionFieldRows.length,
        conditionRowCount: versionConditionRows.length,
        snapshotSectionCount: validSnapshotSections.length,
        parsedSectionCount: parsedSections.length,
      });
    }
  }, [editId, builderReady, activeVersion?.id, versionFieldRows.length, versionConditionRows.length, validSnapshotSections.length, parsedSections.length]);

  // Reset hydration when target template/version changes so we re-load cleanly.
  useEffect(() => {
    setInitialized(false);
    setSections([]);
    setInitialSections([]);
    setSelectedField(null);
    setSelectedSectionId(null);
  }, [editId, selectedVersionId]);

  // For new-form mode (no editId) initialize immediately so the empty builder shows.
  useEffect(() => {
    if (!editId && !initialized && dbSectors.length > 0) {
      setInitialized(true);
    }
  }, [editId, initialized, dbSectors.length]);

  // Populate state when existing template + version loads.
  useEffect(() => {
    if (!editId || initialized || dbSectors.length === 0) return;
    if (!builderReady) return;

    setSections(parsedSections);
    setInitialSections(JSON.parse(JSON.stringify(parsedSections)));
    setFormName(existingTemplate.name || '');
    setFormDescription(existingTemplate.description || '');
    setTabName((existingTemplate as any).tab_name || '');
    setFormOrder((existingTemplate as any).form_order || 0);
    const sectorId = existingTemplate.sector_id || dbSectors.find(s => s.name === existingTemplate.sector)?.id || '';
    setSelectedSector(sectorId);
    const subSectorId = existingTemplate.sub_sector_id || dbSubSectors.find(s => s.name === existingTemplate.sub_sector)?.id || '';
    setSelectedSubSector(subSectorId);
    const catId = existingTemplate.category_id || dbCategories.find(c => c.name === existingTemplate.category)?.id || '';
    setSelectedCategory(catId);
    const svcId = existingTemplate.service_id || dbServices.find(s => s.name === existingTemplate.service)?.id || '';
    setSelectedService(svcId);
    const resolvedReturnTypeId = (existingTemplate as any).return_type_id || '';
    setSelectedReturnTypeId(resolvedReturnTypeId);
    setInitialized(true);
  }, [
    editId,
    existingTemplate,
    templateFetched,
    activeVersionFetched,
    builderReady,
    parsedSections,
    initialized,
    dbSectors,
    dbSubSectors,
    dbCategories,
    dbServices,
  ]);


  const filteredSubSectors = useMemo(
    () => dbSubSectors.filter(s => s.sector_id === selectedSector && s.status === 'active'),
    [selectedSector, dbSubSectors]
  );
  const filteredCategories = useMemo(
    () => dbCategories.filter(c => c.sub_sector_id === selectedSubSector && c.status === 'active'),
    [selectedSubSector, dbCategories]
  );
  const filteredServices = useMemo(
    () => dbServices.filter(s => s.sub_sector_id === selectedSubSector && s.status === 'active'),
    [selectedSubSector, dbServices]
  );

  const handleSectorChange = (v: string) => { setSelectedSector(v); setSelectedSubSector(''); setSelectedCategory(''); setSelectedService(''); };
  const handleSubSectorChange = (v: string) => { setSelectedSubSector(v); setSelectedCategory(''); setSelectedService(''); };

  const allFields = useMemo(() => sections.flatMap(s => s.fields), [sections]);
  const selectedFieldRowColumns = useMemo<1 | 2 | 3 | 4>(() => {
    if (!selectedField) return 1;
    for (const section of sections) {
      const row = section.rows?.find(r => r.fields.some(f => f?.id === selectedField.id));
      if (row) return row.columns;
    }
    return 1;
  }, [sections, selectedField?.id]);
  const hasFields = useMemo(() => formSectionsHaveField(sections), [sections]);

  useEffect(() => {
    if (hasFields) setShowEmptyFieldError(false);
  }, [hasFields]);

  const buildNewField = useCallback((type: FieldType): FormField => {
    const ft = fieldTypes.find(f => f.type === type);
    const label = ft?.label || 'New Field';
    return {
      id: crypto.randomUUID(),
      type,
      label,
      fieldName: toFieldName(label),
      required: false,
      placeholder: '',
      options: ['radio', 'select', 'checkbox', 'multi_select'].includes(type) ? ['Option 1', 'Option 2'] : undefined,
      content: type === 'paragraph' ? 'Enter text here...' : undefined,
      tableColumns: type === 'table' ? [{ id: crypto.randomUUID(), label: 'Column 1', type: 'text' }] : undefined,
    };
  }, []);

  // Append field into a section's rows (last empty slot, or new 1-col row).
  const handleAddField = useCallback((sectionId: string, type: FieldType) => {
    const newField = buildNewField(type);
    setSections(prev => prev.map(s => {
      if (s.id !== sectionId) return s;
      const rows = appendFieldToRows(s.rows || [], newField);
      return syncSectionFields({ ...s, rows });
    }));
    setSelectedField(newField);
    setSelectedSectionId(sectionId);
  }, [buildNewField]);

  const handleAddFieldFromPalette = useCallback((type: FieldType) => {
    if (sections.length === 0) {
      const sId = crypto.randomUUID();
      const newField = buildNewField(type);
      const section = syncSectionFields({
        id: sId,
        title: 'Section 1',
        sortOrder: 0,
        isRepeatable: false,
        rows: [{ id: crypto.randomUUID(), columns: 1, fields: [newField] }],
        fields: [],
      });
      setSections([section]);
      setSelectedField(newField);
      setSelectedSectionId(sId);
    } else {
      handleAddField(sections[sections.length - 1].id, type);
    }
  }, [sections, handleAddField, buildNewField]);

  const handleDeleteField = useCallback((sectionId: string, fieldId: string) => {
    setSections(prev => prev.map(s => {
      if (s.id !== sectionId) return s;
      const rows = (s.rows || []).map(r => ({
        ...r,
        fields: r.fields.map(f => (f && f.id === fieldId ? null : f)),
      }));
      return syncSectionFields({ ...s, rows });
    }));
    if (selectedField?.id === fieldId) setSelectedField(null);
  }, [selectedField]);

  const handleDuplicateField = useCallback((sectionId: string, fieldId: string) => {
    setSections(prev => prev.map(s => {
      if (s.id !== sectionId) return s;
      const rows = s.rows || [];
      // Find the row+slot containing the field
      let foundRowIdx = -1;
      let foundSlotIdx = -1;
      for (let i = 0; i < rows.length; i++) {
        const idx = rows[i].fields.findIndex(f => f && f.id === fieldId);
        if (idx >= 0) { foundRowIdx = i; foundSlotIdx = idx; break; }
      }
      if (foundRowIdx === -1) return s;
      const orig = rows[foundRowIdx].fields[foundSlotIdx]!;
      const clone: FormField = { ...orig, id: crypto.randomUUID(), fieldName: orig.fieldName + '_copy' };
      // Try to put in next empty slot of same row, else new 1-col row right after
      const row = rows[foundRowIdx];
      const emptyIdx = row.fields.findIndex((f, i) => i > foundSlotIdx && !f);
      let newRows: FormRow[];
      if (emptyIdx >= 0) {
        const newFields = row.fields.slice();
        newFields[emptyIdx] = clone;
        newRows = rows.slice();
        newRows[foundRowIdx] = { ...row, fields: newFields };
      } else {
        newRows = [...rows];
        newRows.splice(foundRowIdx + 1, 0, { id: crypto.randomUUID(), columns: 1, fields: [clone] });
      }
      return syncSectionFields({ ...s, rows: newRows });
    }));
  }, []);

  const handleUpdateField = useCallback((id: string, updates: Partial<FormField>) => {
    setSections(prev => prev.map(s => {
      const rows = (s.rows || []).map(r => ({
        ...r,
        fields: r.fields.map(f => (f && f.id === id ? { ...f, ...updates } : f)),
      }));
      return syncSectionFields({ ...s, rows });
    }));
    setSelectedField(prev => prev?.id === id ? { ...prev, ...updates } : prev);
  }, []);

  const handleSelectField = useCallback((field: FormField, sectionId: string) => {
    setSelectedField(field);
    setSelectedSectionId(sectionId);
  }, []);

  // Compute display version (active = the one being edited)
  const currentVersionStr = activeVersion
    ? (activeVersion as any).semantic_version || `${activeVersion.version}.0`
    : '1.0';

  // "V2.0 · Published" beside "V3.0 · Draft" — only while the form is live.
  const builderVersionChips = existingTemplate?.status === 'published' ? versionChips(versionSummary) : [];

  // Are we editing a historical (non-draft) version explicitly?
  const isEditingHistoricalVersion = !!selectedVersionId
    && !!activeVersion
    && activeVersion.status !== 'draft'
    && activeVersion.id !== latestVersion?.id;

  const handleSave = async () => {
    if (!canSave) return;
    const metadataValid = validateMetadata();
    setShowEmptyFieldError(!hasFields);
    if (!metadataValid || !hasFields) return;
    setIsSaving(true);
    try {
      const sectorName = dbSectors.find(s => s.id === selectedSector)?.name || '';
      const subSectorName = dbSubSectors.find(s => s.id === selectedSubSector)?.name || '';
      const categoryName = selectedCategory ? (dbCategories.find(c => c.id === selectedCategory)?.name || '') : '';
      const serviceName = selectedService ? (dbServices.find(s => s.id === selectedService)?.name || '') : '';

      const templateId = editId || crypto.randomUUID();
      // Use the active (selected or latest) version as the base. The save
      // mutation auto-branches a new draft if the source is published/archived,
      // so historical versions are never overwritten.
      const versionId = activeVersion?.id || crypto.randomUUID();
      const intVersion = activeVersion?.version || 1;

      // Save never bumps the version. Versioning is handled exclusively at
      // Publish time so submissions stay linked to their original published
      // version and version history stays clean.
      // A form that is live stays live: saving only writes the draft version.
      const statusAfterSave = templateStatusAfterSave(editId ? existingTemplate?.status : null);
      const saved = await saveTemplateMutation.mutateAsync({
        template: {
          id: templateId,
          name: formName.trim(),
          description: formDescription.trim() || null,
          form_type: formType,
          category: categoryName,
          service: serviceName,
          sector: sectorName,
          sub_sector: subSectorName,
          sector_id: selectedSector || null,
          sub_sector_id: selectedSubSector || null,
          category_id: selectedCategory || null,
          service_id: selectedService || null,
          sector_name: sectorName || null,
          sub_sector_name: subSectorName || null,
          category_name: categoryName || null,
          service_name: serviceName || null,
          // Saving never unpublishes: the published version keeps serving
          // applicants while the draft is prepared. Status changes
          // (publish/archive) are performed exclusively from the form list.
          status: statusAfterSave,
          regulator_id: formRegulatorId || existingTemplate?.regulator_id || null,
          is_reusable: true,
          created_by: existingTemplate?.created_by || null,
          tab_name: tabName.trim() || null,
          form_order: formOrder,
          return_type_id: formType === 'returns' ? (selectedReturnTypeId || null) : null,
        } as any,
        sections,
        versionId,
        version: intVersion,
        // Intentionally omit changeNotes / semanticVersion: existing values are preserved.
      });

      // Also save to legacy forms table for backward compatibility
      await supabase.from('forms').upsert({
        id: templateId,
        name: formName.trim(),
        description: formDescription.trim(),
        form_type: formType,
        category: categoryName,
        service: serviceName,
        sector: sectorName,
        sub_sector: subSectorName,
        status: statusAfterSave,
        version: intVersion,
        parent_form_id: null,
        regulator_id: formRegulatorId || existingTemplate?.regulator_id || null,
        rows: JSON.parse(JSON.stringify(sections)),
      } as any);

      if (statusAfterSave === 'published' && saved?.hasPublishedVersion) {
        toast.success(
          `Saved as ${displayVersion(saved.draftLabel)} · Draft. ${displayVersion(saved.liveLabel)} · Published stays live until you publish the draft from the form list.`,
        );
      } else {
        toast.success(`Form saved as Draft — publish from the form list to make it live.`);
      }
      navigate(`/admin/forms?tab=${formType}`);
    } catch (error: any) {
      console.error('[FormBuilder] save failed:', error);
      const msg = error?.message || error?.error_description || 'Unknown error';
      toast.error(`Failed to save form: ${msg}`);
    } finally {
      setIsSaving(false);
    }
  };

  // handleCreateVersion removed: versions are now created automatically on Publish
  // when structural changes are detected. See useUpdateTemplateStatus.

  const handleFileImport = useCallback((imported: FormSection[]) => {
    if (!canSave) return;
    setSections(prev => {
      const offset = prev.length;
      // Imported sections arrive as flat field lists; lay them out in rows so
      // they render in the builder and are kept on save.
      return [...prev, ...migrateSectionsToRows(imported).map((s, i) => ({ ...s, sortOrder: offset + i }))];
    });
  }, [canSave]);

  const handleMultiSheetImport = useCallback(async (result: MultiSheetParseResult) => {
    if (!canSave) return;
    if (!validateMetadata(false)) return;
    try {
      setIsSaving(true);
      const sectorName = dbSectors.find(s => s.id === selectedSector)?.name || '';
      const subSectorName = dbSubSectors.find(s => s.id === selectedSubSector)?.name || '';
      const categoryName = selectedCategory ? (dbCategories.find(c => c.id === selectedCategory)?.name || '') : '';
      const serviceName = selectedService ? (dbServices.find(s => s.id === selectedService)?.name || '') : '';

      // 1. Create return template
      const returnTemplateId = crypto.randomUUID();
      const { error: rtErr } = await supabase.from('return_templates' as any).insert({
        id: returnTemplateId,
        name: result.fileName,
        description: `Imported from ${result.fileName} with ${result.sheets.length} sheets`,
        source_file_name: result.fileName,
        sheet_count: result.sheets.length,
        regulator_id: formRegulatorId || null,
      });
      if (rtErr) throw rtErr;

      // 2. Create a form template + version for each sheet
      const sheetToTemplateId = new Map<string, string>();

      for (let sheetIdx = 0; sheetIdx < result.sheets.length; sheetIdx++) {
        const sheet = result.sheets[sheetIdx];
        const templateId = crypto.randomUUID();
        const versionId = crypto.randomUUID();
        sheetToTemplateId.set(sheet.sheetName, templateId);

        // Derive tab_name from sheet name (use letter prefix if present, otherwise sheet name)
        const tabMatch = sheet.sheetName.match(/^([A-Z])\d/i);
        const tabName = tabMatch ? tabMatch[1].toUpperCase() : sheet.sheetName;

        // Save template with return_template_id, sheet_name, tab_name, and form_order
        const { error: tErr } = await supabase.from('form_templates').upsert({
          id: templateId,
          name: sheet.formName,
          description: `Sheet "${sheet.sheetName}" from ${result.fileName}`,
          form_type: formType,
          category: categoryName,
          service: serviceName,
          sector: sectorName,
          sub_sector: subSectorName,
          sector_id: selectedSector || null,
          sub_sector_id: selectedSubSector || null,
          category_id: selectedCategory || null,
          service_id: selectedService || null,
          status: 'draft',
          regulator_id: formRegulatorId || null,
          is_reusable: true,
          return_template_id: returnTemplateId,
          sheet_name: sheet.sheetName,
          tab_name: tabName,
          form_order: sheetIdx,
        } as any);
        if (tErr) throw tErr;

        // Save version with schema snapshot
        const { error: vErr } = await supabase.from('form_versions').upsert({
          id: versionId,
          template_id: templateId,
          version: 1,
          schema_snapshot: JSON.parse(JSON.stringify(sheet.sections)),
          status: 'draft',
          change_notes: `Auto-imported from Excel sheet "${sheet.sheetName}"`,
        } as any);
        if (vErr) throw vErr;

        // Save to legacy forms table
        await supabase.from('forms').upsert({
          id: templateId,
          name: sheet.formName,
          description: `Sheet "${sheet.sheetName}" from ${result.fileName}`,
          form_type: formType,
          category: categoryName,
          service: serviceName,
          sector: sectorName,
          sub_sector: subSectorName,
          status: 'draft',
          version: 1,
          parent_form_id: null,
          regulator_id: formRegulatorId || null,
          rows: JSON.parse(JSON.stringify(sheet.sections)),
        } as any);
      }

      // 3. Save cross-sheet dependencies
      const deps = result.allCrossSheetRefs.filter(
        r => sheetToTemplateId.has(r.sourceSheet) && sheetToTemplateId.has(r.targetSheet)
      );
      if (deps.length > 0) {
        const depRows = deps.map(d => ({
          id: crypto.randomUUID(),
          source_form_id: sheetToTemplateId.get(d.sourceSheet)!,
          source_field_id: d.sourceField,
          dependent_form_id: sheetToTemplateId.get(d.targetSheet)!,
          dependent_field_id: d.targetField,
          formula_reference: d.formula,
        }));
        await supabase.from('form_field_dependencies' as any).insert(depRows);
      }

      toast.success(`Created ${result.sheets.length} forms under "${result.fileName}" template!`);
      navigate(`/admin/forms?tab=${formType}`);
    } catch (error) {
      console.error(error);
      toast.error('Failed to create forms from Excel import.');
    } finally {
      setIsSaving(false);
    }
  }, [canSave, formType, formRegulatorId, selectedSector, selectedSubSector, selectedCategory, selectedService, dbSectors, dbSubSectors, dbCategories, dbServices, navigate]);

  const formTypeLabel = formType === 'pre_license' ? 'Pre-License' : formType === 'post_license' ? 'Post-License' : formType === 'returns' ? 'Returns' : formType === 'registration' ? 'Registration' : formType === 'internal' ? 'Internal' : formType === 'internal_license_action' ? 'Internal — License Action' : 'Form';

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <WorkingRegulatorBar module="form_management" />
        <PageHeader
          title={`${formTypeLabel} Form Builder`}
          description={`Design dynamic forms with sections, fields, and conditional logic.`}
          backHref={`/admin/forms?tab=${formType}`}
          backLabel="Form Management"
          actions={
            <div className="flex items-center gap-2">
              {editId && activeVersion && (builderVersionChips.length > 0 ? (
                builderVersionChips.map((chip) => (
                  <Badge
                    key={chip.key}
                    variant={chip.key === 'live' ? 'default' : 'secondary'}
                    className="gap-1"
                    data-testid={`builder-version-${chip.key}`}
                  >
                    <GitBranch className="h-3 w-3" />
                    {chip.text}
                  </Badge>
                ))
              ) : (
                <Badge variant={selectedVersionId ? 'default' : 'secondary'} className="gap-1">
                  <GitBranch className="h-3 w-3" />
                  {selectedVersionId ? `Editing v${currentVersionStr}` : `v${currentVersionStr}`}
                </Badge>
              ))}
              {/* "New Version" button removed — versions are managed automatically on Publish.
                  Structural changes auto-create a new version; cosmetic changes keep the same version. */}
              {editId && (
                <VersionHistory templateId={editId} formName={formName || 'Untitled Form'} formType={formType} />
              )}
              {canSave && (
                <FileImportDialog
                  onImport={handleFileImport}
                  // Multi-sheet import builds return templates; other form types merge
                  // the imported sections into the form being edited.
                  onMultiSheetImport={formType === 'returns' ? handleMultiSheetImport : undefined}
                  autoOpen={searchParams.get('import') === 'excel'}
                  buttonLabel={formType === 'returns' ? 'Import from Excel' : 'Import File'}
                  writeAction="edit"
                />
              )}
              <Button
                variant="outline"
                onClick={() => {
                  if (activeVersion?.id) {
                    window.open(`/preview/${activeVersion.id}`, '_blank', 'noopener');
                  } else {
                    toast.info('Save the form first to preview it in a new tab.');
                    setShowPreview(true);
                  }
                }}
                title={activeVersion?.id ? 'Open preview in new tab' : 'Save first to enable new-tab preview'}
              >
                <Eye className="h-4 w-4 mr-2" /> Preview
              </Button>
              {!isViewMode && (
                <Button
                  onClick={handleSave}
                  disabled={isSaving || !canSave}
                  aria-describedby={showEmptyFieldError && !hasFields ? 'form-fields-required-error' : undefined}
                >
                  <Save className="h-4 w-4 mr-2" /> {isSaving ? 'Saving...' : 'Save Form'}
                </Button>
              )}
            </div>
          }
        />

        {/* Loading state while existing template/version/fields are loading */}
        {editId && !initialized && !builderReady && (
          <div className="flex flex-col items-center justify-center py-16 text-muted-foreground">
            <Loader2 className="h-8 w-8 animate-spin mb-3" />
            <p className="text-sm">Loading form…</p>
          </div>
        )}

        {/* Warning when editing a published/archived historical version */}
        {initialized && isEditingHistoricalVersion && !isViewMode && (
          <div className="flex items-start gap-2 rounded-md border border-amber-300 bg-amber-50 dark:bg-amber-950/30 px-3 py-2 text-xs text-amber-800 dark:text-amber-200">
            <AlertTriangle className="h-4 w-4 mt-[1px] shrink-0" />
            <span>
              You are editing from an older version (v{currentVersionStr}). Saving will create a new draft version based on this version — the historical version and its submissions will not be modified.
            </span>
          </div>
        )}

        {/* Form Metadata */}
        {(initialized || !editId) && (<>
        <Card>
          <CardHeader className="pb-3">
            <CardTitle className="text-base">Form Details</CardTitle>
          </CardHeader>
          <CardContent>
            <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-4">
              {formType !== 'internal' && (
                <div className="space-y-1.5">
                  <Label htmlFor="form-sector_id" className="text-xs">Sector<span className="text-destructive"> *</span></Label>
                  <Select value={selectedSector} onValueChange={handleSectorChange} disabled={isViewMode}>
                    <SelectTrigger id="form-sector_id" aria-required="true" aria-invalid={!!metadataErrors.sector_id} aria-describedby={metadataErrors.sector_id ? 'form-sector-error' : undefined} className={`h-9 ${metadataErrors.sector_id ? 'border-destructive' : ''}`}><SelectValue placeholder="Select sector" /></SelectTrigger>
                    <SelectContent>
                      {activeSectors.map(s => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                    </SelectContent>
                  </Select>
                  {metadataErrors.sector_id && <p id="form-sector-error" className="text-xs text-destructive">{metadataErrors.sector_id}</p>}
                </div>
              )}
              {formType !== 'internal' && (
                <div className="space-y-1.5">
                  <Label htmlFor="form-sub_sector_id" className="text-xs">Sub-Sector<span className="text-destructive"> *</span></Label>
                  <Select value={selectedSubSector} onValueChange={handleSubSectorChange} disabled={isViewMode || !selectedSector}>
                    <SelectTrigger id="form-sub_sector_id" aria-required="true" aria-invalid={!!metadataErrors.sub_sector_id} aria-describedby={metadataErrors.sub_sector_id ? 'form-sub-sector-error' : undefined} className={`h-9 ${metadataErrors.sub_sector_id ? 'border-destructive' : ''}`}><SelectValue placeholder="Select sub-sector" /></SelectTrigger>
                    <SelectContent>
                      {filteredSubSectors.map(ss => <SelectItem key={ss.id} value={ss.id}>{ss.name}</SelectItem>)}
                    </SelectContent>
                  </Select>
                  {metadataErrors.sub_sector_id && <p id="form-sub-sector-error" className="text-xs text-destructive">{metadataErrors.sub_sector_id}</p>}
                </div>
              )}
              {formType !== 'internal' && (
                <div className="space-y-1.5">
                  <Label htmlFor="form-category_id" className="text-xs">Category<span className="text-destructive"> *</span></Label>
                  <Select value={selectedCategory} onValueChange={setSelectedCategory} disabled={isViewMode || !selectedSubSector}>
                    <SelectTrigger id="form-category_id" aria-required="true" aria-invalid={!!metadataErrors.category_id} aria-describedby={metadataErrors.category_id ? 'form-category-error' : undefined} className={`h-9 ${metadataErrors.category_id ? 'border-destructive' : ''}`}><SelectValue placeholder="Select category" /></SelectTrigger>
                    <SelectContent>
                      {filteredCategories.map(c => <SelectItem key={c.id} value={c.id}>{c.name}</SelectItem>)}
                    </SelectContent>
                  </Select>
                  {metadataErrors.category_id && <p id="form-category-error" className="text-xs text-destructive">{metadataErrors.category_id}</p>}
                </div>
              )}
              {formType !== 'internal' && selectedSubSector && (
                <div className="space-y-1.5">
                  <Label className="text-xs">Service</Label>
                  <Select value={selectedService} onValueChange={setSelectedService} disabled={isViewMode}>
                    <SelectTrigger className="h-9"><SelectValue placeholder="Select service" /></SelectTrigger>
                    <SelectContent>
                      {filteredServices.map(svc => <SelectItem key={svc.id} value={svc.id}>{svc.name}</SelectItem>)}
                    </SelectContent>
                  </Select>
                </div>
              )}
              <div className="space-y-1.5">
                <Label htmlFor="form-name" className="text-xs">Form Name <span className="text-destructive">*</span></Label>
                <Input id="form-name" aria-required="true" aria-invalid={!!metadataErrors.name} aria-describedby={metadataErrors.name ? 'form-name-error' : undefined} value={formName} onChange={e => setFormName(e.target.value)} placeholder="Enter form name" disabled={isViewMode} className={`h-9 ${metadataErrors.name ? 'border-destructive' : ''}`} />
                {metadataErrors.name && <p id="form-name-error" className="text-xs text-destructive">{metadataErrors.name}</p>}
              </div>
              <div className="space-y-1.5">
                <Label className="text-xs">Description</Label>
                <Input value={formDescription} onChange={e => setFormDescription(e.target.value)} placeholder="Brief form description" disabled={isViewMode} className="h-9" />
              </div>
              {(formType === 'post_license' || formType === 'returns') && (
                <>
                  {formType === 'returns' && (
                    <div className="space-y-1.5">
                      <Label className="text-xs">Return Type <span className="text-destructive">*</span></Label>
                      <Select
                        key={`${editId || 'new'}-${selectedReturnTypeId || 'none'}`}
                        value={selectedReturnTypeId || 'none'}
                        onValueChange={(value) => setSelectedReturnTypeId(value === 'none' ? '' : value)}
                        disabled={isViewMode}
                      >
                        <SelectTrigger className="h-9"><SelectValue placeholder="Select return type" /></SelectTrigger>
                        <SelectContent>
                          <SelectItem value="none">None</SelectItem>
                          {activeReturnTypes.map((rt: any) => (
                            <SelectItem key={rt.id} value={rt.id}>{rt.name}</SelectItem>
                          ))}
                        </SelectContent>
                      </Select>
                      <p className="text-[10px] text-muted-foreground">Pulled from the Return Types master configuration</p>
                    </div>
                  )}
                  <div className="space-y-1.5">
                    <Label className="text-xs">Tab Name</Label>
                    <Input value={tabName} onChange={e => setTabName(e.target.value)} placeholder="e.g. B1, B2, Q14" disabled={isViewMode} className="h-9" />
                    <p className="text-[10px] text-muted-foreground">Used to group forms into tabs on the licensee side</p>
                  </div>
                  <div className="space-y-1.5">
                    <Label className="text-xs">Form Order</Label>
                    <Input type="number" value={formOrder} onChange={e => setFormOrder(parseInt(e.target.value) || 0)} placeholder="0" disabled={isViewMode} className="h-9" />
                    <p className="text-[10px] text-muted-foreground">Controls display order within its tab</p>
                  </div>
                </>
              )}
            </div>
          </CardContent>
        </Card>

        {/* Read-only banner in View mode */}
        {isViewMode && (
          <div className="rounded-md border border-amber-300 bg-amber-50 px-3 py-2 text-xs text-amber-900 dark:bg-amber-950/30 dark:text-amber-200 dark:border-amber-800">
            View-only mode — editing, saving, and structural changes are disabled. Use History to compare or export versions.
          </div>
        )}

        {showEmptyFieldError && !hasFields && (
          <p id="form-fields-required-error" role="alert" className="rounded-md border border-destructive/30 bg-destructive/10 px-3 py-2 text-sm text-destructive">
            {FORM_FIELDS_REQUIRED_MESSAGE}
          </p>
        )}

        {/* Builder: 3-column layout */}
        {!hasNoFields ? (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-4" style={{ minHeight: 'calc(100vh - 400px)' }}>
          {/* Left: Field Palette — hidden in view mode */}
          {!isViewMode && (
            <div className="lg:col-span-2">
              <ScrollArea className="h-[calc(100vh-400px)]">
                <FormBuilderFieldPalette onAddField={handleAddFieldFromPalette} />
              </ScrollArea>
            </div>
          )}

          {/* Center: Section Manager (wider in view mode since palette/props are hidden) */}
          <div className={isViewMode ? 'lg:col-span-12' : 'lg:col-span-7'}>
            <ScrollArea className="h-[calc(100vh-400px)]">
              <div
                className={isViewMode ? 'pointer-events-none opacity-90 select-none' : ''}
                aria-disabled={isViewMode}
              >
                <SectionManager
                  sections={sections}
                  selectedFieldId={selectedField?.id || null}
                  onSelectField={isViewMode ? () => {} : handleSelectField}
                  onSectionsChange={isViewMode ? () => {} : (next) => setSections(next.map(syncSectionFields))}
                  onAddField={isViewMode ? () => {} : handleAddField}
                  onDeleteField={isViewMode ? () => {} : handleDeleteField}
                  onDuplicateField={isViewMode ? () => {} : handleDuplicateField}
                />
              </div>
            </ScrollArea>
          </div>

          {/* Right: Field Properties — hidden in view mode */}
          {!isViewMode && (
            <div className="lg:col-span-3">
              <ScrollArea className="h-[calc(100vh-400px)]">
                <FormBuilderFieldProperties
                  selectedField={selectedField}
                  allFields={allFields}
                  rowColumns={selectedFieldRowColumns}
                  onUpdateField={handleUpdateField}
                  onDeleteField={selectedField && selectedSectionId ? () => {
                    handleDeleteField(selectedSectionId, selectedField.id);
                    setSelectedField(null);
                    setSelectedSectionId(null);
                  } : undefined}
                />
              </ScrollArea>
            </div>
          )}
        </div>
        ) : (
          <Card>
            <CardContent className="py-10 text-center text-muted-foreground">
              <p className="text-sm font-medium">No fields found in this version.</p>
            </CardContent>
          </Card>
        )}
        </>)}
      </div>

      {/* Preview Dialog — renders saved row.fields/row.columns directly (no flat fields, no colSpan). */}
      <Dialog open={showPreview} onOpenChange={setShowPreview}>
        <DialogContent className="max-w-4xl max-h-[85vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{formName || 'Untitled Form'}</DialogTitle>
            <DialogDescription>
              Preview — {sections.length} sections, {allFields.length} fields
            </DialogDescription>
          </DialogHeader>
          <div className="pt-4 space-y-6">
            {sections.map((section) => (
              <div key={section.id} className="space-y-3">
                <div>
                  <h3 className="text-base font-semibold">{section.title}</h3>
                  {section.description && (
                    <p className="text-sm text-muted-foreground">{section.description}</p>
                  )}
                </div>
                <div className="space-y-3">
                  {(section.rows || []).map((row) => (
                    <div
                      key={row.id}
                      className="grid gap-4"
                      style={{ gridTemplateColumns: `repeat(${row.columns}, minmax(0, 1fr))` }}
                    >
                      {row.fields.map((field, index) =>
                        field ? (
                          <FieldPreview key={field.id} field={field} />
                        ) : (
                          <div key={`empty-${index}`} />
                        )
                      )}
                    </div>
                  ))}
                </div>
              </div>
            ))}
          </div>
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
