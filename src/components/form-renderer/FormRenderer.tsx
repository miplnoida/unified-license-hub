import { formatFileSize } from '@/lib/fileSize';
import { RichLabel } from '@/components/shared/RichLabel';
import { policyLinksInLabel } from '@/lib/policyPages';
import { cn } from '@/lib/utils';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { isUploadFormatMessage, rememberUploadField, reportUploadError, uploadAccept, uploadFileError, uploadMaxSizeMB, uploadRule } from '@/lib/uploadRules';
import { useState, useMemo, useCallback, useRef, useEffect } from 'react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Checkbox } from '@/components/ui/checkbox';
import { Badge } from '@/components/ui/badge';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import {
  Card, CardContent, CardHeader, CardTitle,
} from '@/components/ui/card';
import { Progress } from '@/components/ui/progress';
import {
  ArrowLeft, ArrowRight, Save, CheckCircle2, Plus, Trash2,
  FileText, Eye, Download, Upload, Loader2,
} from 'lucide-react';
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription,
} from '@/components/ui/dialog';
import type { FormSection, FormField, FormRow } from '@/types/formBuilder';
import { migrateSectionsToRows } from '@/lib/formRows';
import { isSectionEffectivelyVisible } from '@/lib/sectionVisibility';
import { EmailFieldControl } from '@/components/forms/EmailFieldControl';
import { resolveEmailFieldSettings } from '@/lib/emailFieldConfig';
import { validateEmailFieldSettings } from '@/lib/emailFieldValidation';

import { isFieldChanged, deepEqualField, isFileFieldChanged, diffRepeatable, type DiffPair, type DiffStatus } from '@/lib/formDiff';
import { evaluateFormula } from '@/lib/safeEval';
import { uploadFormFile, refreshFormFileUrl, resolveFormFileStoragePath, type FormFileData } from '@/lib/formFileUpload';
import { uploadVersionedDocument } from '@/lib/documentVersioning';
import { DocumentVersionHistoryDialog } from '@/components/documents/versioned/DocumentVersionHistoryDialog';
import { History } from 'lucide-react';
import { useAuth } from '@/contexts/AuthContext';
import { toast } from 'sonner';
import { useActiveMasterItems } from '@/hooks/useMasterData';
import { isDisplayOnlyFieldType, resolveDisplayOnlyFieldText } from '@/lib/registrationDisplayTypes';
import { evaluateCondition, isFieldRequired, isFieldVisible } from '@/lib/formFieldRules';
import { useExternalPortalAccess } from '@/hooks/useExternalPortalAccess';
import { useIsInternal } from '@/hooks/useUserPermissions';
import type { PortalArea, PortalCapability } from '@/lib/portalAccess';
import { requiredTableColumnIds, seriesColumn, seriesStarterRows, tableAnswerIssues } from '@/lib/tableAnswers';
import { confirmRowRemoval } from '@/lib/confirmRowRemoval';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { RemoveFileButton } from '@/components/shared/RemoveFileButton';
import { registrationMaxLength, registrationTextError, registrationTypingNote, isValidEmailFormat, REGISTRATION_LIMITS } from '@/lib/registrationFieldLimits';
import { personNameError, personNameInputAllowed } from '@/lib/personName';
import { AnswerEmpty, AnswerFile, AnswerLabel, AnswerTable, AnswerText, AnswerValue } from './AnswerDisplay';
import { checkboxAnswer, collectMasterItemIds, isMasterDataAnswerField, masterAnswerText, tableAnswerRows } from '@/lib/formAnswerDisplay';
import { useMasterItemNames } from '@/hooks/useMasterItemNames';
import { allowsNegativeNumber, negativeNumberError, identifierSignError, isIdentifierTextField, stripLeadingMinus, blockSignKeys, blockSignPaste, numberEntryAllowed } from '@/lib/numberSign';
import { currentDateInputValue, declarationDateError, isDeclarationDateField } from '@/lib/declarationDate';

const SUBMIT_CAPABILITY_BY_AREA: Record<PortalArea, PortalCapability> = {
  licensing: 'can_submit',
  returns: 'can_submit_returns',
  complaints: 'can_submit_complaints',
  fp_declarations: 'can_submit_fp_declarations',
};

// Returns Tailwind col-span class for a field's row width.
// Default: full-width for content blocks (paragraph/heading/table/calculated), half-width otherwise.
function getFieldSpanClass(field: FormField): string {
  const fallback: 1 | 2 | 3 | 4 =
    ['paragraph', 'heading', 'table', 'calculated'].includes(field.type) ? 4 : 2;
  const span = field.colSpan ?? fallback;
  switch (span) {
    case 1: return 'md:col-span-1';
    case 2: return 'md:col-span-2';
    case 3: return 'md:col-span-3';
    case 4:
    default: return 'md:col-span-4';
  }
}

interface Props {
  formName: string;
  sections: FormSection[];
  initialData?: Record<string, any>;
  onSaveDraft: (data: Record<string, any>) => void;
  onSubmit: (data: Record<string, any>) => void;
  /** Optional: fires on every field change with merged data (used for live state sync to parent). */
  onChange?: (data: Record<string, any>) => void;
  saving?: boolean;
  readOnly?: boolean;
  applicationId?: string;
  stepStorageKey?: string;
  /** When true, section tabs show full title instead of letter-prefixed labels */
  showFullTabTitles?: boolean;
  /** Hide the renderer's built-in action bar when parent pages provide their own save/submit controls. */
  hideActions?: boolean;
  /** Form Management context for versioned document uploads. */
  formId?: string;
  formVersionId?: string | null;
  submissionId?: string | null;
  entityType?: string;
  entityId?: string | null;
  /** External portal area for capability gating (Submit/Upload). Internal users bypass. */
  portalArea?: PortalArea;
  /**
   * Optional baseline values keyed by `fieldName`. When provided, each field
   * whose current value deep-differs from the baseline is highlighted yellow
   * with a "Changed" badge. Used by the license renewal flow to surface edits
   * relative to the original approved application.
   */
  originalData?: Record<string, any>;
  /**
   * When set, the renderer opens the section with this id on mount (and whenever
   * the value changes). Used by the review screen's per-section "Edit" action so
   * the applicant lands directly on the section they chose to correct.
   */
  focusSectionId?: string | null;
  /** Preview mode: fields are interactive and validated, but file uploads are never sent. */
  previewMode?: boolean;
  /** Lets external action buttons run the same cross-section declaration-date check. */
  onDeclarationDateValidator?: (validator: (() => boolean) | null) => void;
  /**
   * Hands the caller a check of every visible section (mandatory fields and
   * formats), for completion buttons rendered outside this form. It opens the
   * first section with a problem and shows the errors inline.
   */
  onCompletionValidator?: (validator: (() => boolean) | null) => void;
  /**
   * How a read-only form is shown. `answers` (default) presents each question with its stored
   * answer as text, tables as tables and files as file rows. `inputs` keeps the disabled entry
   * controls, for screens that show the form's design rather than someone's answers.
   */
  readOnlyStyle?: 'answers' | 'inputs';
}


// Component for fields that load options from master data
function MasterDataField({ field, value, onChange, disabled, placeholder, allFormData }: {
  field: FormField;
  value: any;
  onChange: (fieldName: string, val: any) => void;
  disabled?: boolean;
  placeholder?: string;
  allFormData: Record<string, any>;
}) {
  const parentValue = field.masterDataParentField ? allFormData[field.masterDataParentField] : undefined;
  const { data: items = [] } = useActiveMasterItems(
    field.masterDataTypeCode || '',
    field.masterDataParentField ? (parentValue || null) : undefined
  );

  const options = items.map(i => ({ value: i.id, label: i.name }));
  const isDisabled = disabled || (field.masterDataParentField && !parentValue);

  if (field.type === 'select') {
    return (
      <Select value={value} onValueChange={v => onChange(field.fieldName, v)} disabled={!!isDisabled}>
        <SelectTrigger><SelectValue placeholder={placeholder || 'Select...'} /></SelectTrigger>
        <SelectContent>
          {options.length === 0 && <SelectItem value="__empty" disabled>No options available</SelectItem>}
          {options.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
        </SelectContent>
      </Select>
    );
  }

  if (field.type === 'multi_select') {
    const selected = Array.isArray(value) ? value : [];
    return (
      <div className="space-y-1">
        {options.length === 0 && <p className="text-xs text-muted-foreground">No options available</p>}
        {options.map(opt => (
          <label key={opt.value} className="flex items-center gap-2 text-sm">
            <Checkbox
              checked={selected.includes(opt.value)}
              onCheckedChange={checked => {
                const next = checked ? [...selected, opt.value] : selected.filter((v: string) => v !== opt.value);
                onChange(field.fieldName, next);
              }}
              disabled={!!isDisabled}
            />
            {opt.label}
          </label>
        ))}
      </div>
    );
  }

  if (field.type === 'radio') {
    return (
      <div className="space-y-1.5">
        {options.length === 0 && <p className="text-xs text-muted-foreground">No options available</p>}
        {options.map(opt => (
          <label key={opt.value} className="flex items-center gap-2 text-sm cursor-pointer">
            <input type="radio" name={field.fieldName} value={opt.value} checked={value === opt.value} onChange={() => onChange(field.fieldName, opt.value)} disabled={!!isDisabled} className="accent-primary" />
            {opt.label}
          </label>
        ))}
      </div>
    );
  }

  return null;
}

function RowsGrid({ rows, renderField, divided }: {
  rows: FormRow[];
  renderField: (field: FormField) => React.ReactNode;
  /** Read-only answers: a thin rule between rows, and rows with nothing to show are left out. */
  divided?: boolean;
}) {
  if (!rows.length) return null;
  const colsClass: Record<1 | 2 | 3 | 4, string> = {
    1: 'md:grid-cols-1',
    2: 'md:grid-cols-2',
    3: 'md:grid-cols-3',
    4: 'md:grid-cols-4',
  };
  return (
    <div className={divided ? 'divide-y divide-border/70' : 'space-y-4'}>
      {rows.map((row) => {
        const cells = Array.from({ length: row.columns }).map((_, i) => {
          const field = row.fields[i] || null;
          return { key: field ? field.id : `empty-${row.id}-${i}`, node: field ? renderField(field) : null };
        });
        if (divided && cells.every((cell) => cell.node === null || cell.node === undefined || cell.node === false)) return null;
        return (
          <div key={row.id} className={`grid grid-cols-1 ${divided ? 'gap-x-8 gap-y-3 py-3 first:pt-0 last:pb-0' : 'gap-4'} ${colsClass[row.columns] || 'md:grid-cols-1'}`}>
            {cells.map((cell) => (
              <div key={cell.key} className="min-w-0">{cell.node}</div>
            ))}
          </div>
        );
      })}
    </div>
  );
}

export function FormRenderer({
  formName, sections: rawSections, initialData, onSaveDraft, onSubmit, onChange, saving, readOnly, applicationId, previewMode, stepStorageKey, showFullTabTitles,
  hideActions, formId, formVersionId, submissionId, entityType, entityId, portalArea, originalData, focusSectionId, readOnlyStyle, onDeclarationDateValidator, onCompletionValidator,
}: Props) {
  const { user } = useAuth();
  const { can } = useExternalPortalAccess();
  const isInternal = useIsInternal();
  const submitCap = portalArea ? SUBMIT_CAPABILITY_BY_AREA[portalArea] : null;
  const capSubmitAllowed = !portalArea || isInternal || can(portalArea, submitCap!, entityId ?? null);
  const capUploadAllowed = !portalArea || isInternal || can(portalArea, 'can_upload_documents', entityId ?? null);
  const [historyGroup, setHistoryGroup] = useState<{ groupId: string; name: string } | null>(null);
  const [currentStep, setCurrentStep] = useState(() => {
    if (!stepStorageKey) return 0;
    try {
      const raw = sessionStorage.getItem(stepStorageKey);
      if (!raw) return 0;
      const parsed = JSON.parse(raw) as { currentStep?: number; activeFormIdx?: number; activeGroup?: string };
      return Number.isFinite(parsed.currentStep) && (parsed.currentStep ?? 0) >= 0 ? parsed.currentStep! : 0;
    } catch {
      return 0;
    }
  });
  const [formData, setFormData] = useState<Record<string, any>>(initialData || {});
  const [repeatableData, setRepeatableData] = useState<Record<string, Record<string, any>[]>>(
    initialData?.__repeatable || {}
  );
  // Re-sync when parent supplies a different initialData object (e.g. after
  // the application detail finishes loading or after a status flip into
  // resubmission_requested). Without this, the form stays blank because
  // useState only honours the initial value on first mount.
  const lastInitialDataRef = useRef<Record<string, any> | undefined>(initialData);
  useEffect(() => {
    if (initialData === lastInitialDataRef.current) return;
    lastInitialDataRef.current = initialData;
    if (initialData && Object.keys(initialData).length > 0) {
      setFormData(initialData);
      setRepeatableData((initialData as any).__repeatable || {});
    }
  }, [initialData]);
  const [validationErrors, setErrors] = useState<Record<string, string>>({});
  const errors = readOnly ? {} : validationErrors;
  const [uploadingFields, setUploadingFields] = useState<Record<string, boolean>>({});
  const fileInputRefs = useRef<Record<string, HTMLInputElement | null>>({});


  // Normalize incoming sections so every section has a `rows` layout.
  const sections = useMemo(() => migrateSectionsToRows(rawSections), [rawSections]);
  const allFields = useMemo(() => sections.flatMap(s => s.fields), [sections]);

  // Read-only answers are shown as text, never as disabled entry controls.
  const answerMode = !!readOnly && readOnlyStyle !== 'inputs';
  const masterItemIds = useMemo(
    () => (answerMode ? collectMasterItemIds(allFields, [formData, ...Object.values(repeatableData).flat()]) : []),
    [answerMode, allFields, formData, repeatableData],
  );
  const masterNames = useMasterItemNames(masterItemIds);
  const visibleSections = useMemo(() =>
    sections.filter(s =>
      isSectionEffectivelyVisible(s, formData, allFields, evaluateCondition)
    ),
    [sections, formData, allFields]
  );

  // Detect grouped sections (e.g. "A1-...", "B3-...", etc.)
  const sectionGroups = useMemo(() => {
    const groups = new Map<string, typeof visibleSections>();
    let hasGroups = false;
    for (const s of visibleSections) {
      const match = s.title.match(/^([A-Z])\d+-/i);
      if (match) {
        hasGroups = true;
        const letter = match[1].toUpperCase();
        if (!groups.has(letter)) groups.set(letter, []);
        groups.get(letter)!.push(s);
      }
    }
    if (!hasGroups) return null;
    return groups;
  }, [visibleSections]);

  const groupKeys = useMemo(() => sectionGroups ? Array.from(sectionGroups.keys()).sort() : [], [sectionGroups]);
  const [activeGroup, setActiveGroup] = useState(() => {
    if (!stepStorageKey) return groupKeys[0] || '';
    try {
      const raw = sessionStorage.getItem(stepStorageKey);
      if (!raw) return groupKeys[0] || '';
      const parsed = JSON.parse(raw) as { activeGroup?: string };
      return parsed.activeGroup || groupKeys[0] || '';
    } catch {
      return groupKeys[0] || '';
    }
  });
  const [activeFormIdx, setActiveFormIdx] = useState(() => {
    if (!stepStorageKey) return 0;
    try {
      const raw = sessionStorage.getItem(stepStorageKey);
      if (!raw) return 0;
      const parsed = JSON.parse(raw) as { activeFormIdx?: number };
      return Number.isFinite(parsed.activeFormIdx) && (parsed.activeFormIdx ?? 0) >= 0 ? parsed.activeFormIdx! : 0;
    } catch {
      return 0;
    }
  });

  // Keep activeGroup valid if groupKeys change
  useEffect(() => {
    if (groupKeys.length > 0 && !groupKeys.includes(activeGroup)) {
      setActiveGroup(groupKeys[0]);
      setActiveFormIdx(0);
    }
  }, [groupKeys, activeGroup]);

  // Jump to the requested section (per-section "Edit" from the review screen).
  useEffect(() => {
    if (!focusSectionId) return;
    if (sectionGroups) {
      for (const [letter, forms] of sectionGroups.entries()) {
        const idx = forms.findIndex((s) => s.id === focusSectionId);
        if (idx >= 0) {
          setActiveGroup(letter);
          setActiveFormIdx(idx);
          return;
        }
      }
      return;
    }
    const idx = visibleSections.findIndex((s) => s.id === focusSectionId);
    if (idx >= 0) setCurrentStep(idx);
  }, [focusSectionId, sectionGroups, visibleSections]);



  useEffect(() => {
    if (!stepStorageKey) return;
    try {
      sessionStorage.setItem(stepStorageKey, JSON.stringify({
        currentStep,
        activeGroup,
        activeFormIdx,
      }));
    } catch {
      // noop
    }
  }, [stepStorageKey, currentStep, activeGroup, activeFormIdx]);

  const activeGroupForms = sectionGroups?.get(activeGroup) || [];
  const currentSection = sectionGroups
    ? activeGroupForms[activeFormIdx] || activeGroupForms[0]
    : visibleSections[currentStep];

  const totalSteps = sectionGroups ? activeGroupForms.length : visibleSections.length;
  const currentStepIdx = sectionGroups ? activeFormIdx : currentStep;
  const progress = totalSteps > 0 ? ((currentStepIdx + 1) / totalSteps) * 100 : 0;
  const showTabs = !sectionGroups && visibleSections.length > 1;

  // -------------------- Memoized renewal-diff data --------------------
  // Computed once per (formData, repeatableData, originalData) change so the
  // renderer doesn't redo deep comparison per field on every keystroke.
  const repeatableBaseline = useMemo<Record<string, any[]>>(() => {
    if (!originalData) return {};
    const out: Record<string, any[]> = {};
    const repIndex = (originalData as any).__repeatable;
    if (repIndex && typeof repIndex === 'object') {
      for (const [sid, arr] of Object.entries(repIndex)) {
        if (Array.isArray(arr)) out[sid] = arr as any[];
      }
    }
    for (const key of Object.keys(originalData)) {
      if (key.startsWith('_repeatable_')) {
        const sid = key.replace('_repeatable_', '');
        if (Array.isArray((originalData as any)[key]) && !out[sid]) {
          out[sid] = (originalData as any)[key];
        }
      }
    }
    return out;
  }, [originalData]);

  const repeatablePairsBySection = useMemo<Record<string, ReturnType<typeof diffRepeatable>>>(() => {
    if (!originalData) return {};
    const out: Record<string, ReturnType<typeof diffRepeatable>> = {};
    for (const [sid, current] of Object.entries(repeatableData)) {
      out[sid] = diffRepeatable(current, repeatableBaseline[sid]);
    }
    return out;
  }, [repeatableData, repeatableBaseline, originalData]);


  // Check if a section has any data filled in
  const isSectionCompleted = useCallback((section: FormSection): boolean => {
    return section.fields.some(f => {
      if (isDisplayOnlyFieldType(f.type)) return false;
      const val = formData[f.fieldName];
      return val !== undefined && val !== null && val !== '';
    });
  }, [formData]);

  const updateField = useCallback((fieldName: string, value: any) => {
    setFormData(prev => ({ ...prev, [fieldName]: value }));
    setErrors(prev => {
      const n = { ...prev };
      const field = allFields.find(f => f.fieldName === fieldName);
      if (field?.type === 'table' && Object.keys(prev).some(key => key === fieldName || key.startsWith(`${fieldName}__`))) {
        const issues = tableAnswerIssues(field.label, value, field.tableColumns || [], isFieldRequired(field, { ...formData, [fieldName]: value }, allFields));
        const remaining = new Set(issues.map(issue => issue.row === null ? fieldName : `${fieldName}__${issue.row}__${issue.columnId}`));
        // Typing only clears previously reported errors. New errors belong to
        // an explicit Next/Submit attempt, not an edit elsewhere in the table.
        for (const key of Object.keys(n)) {
          if (key === fieldName) {
            if (issues.length === 0) delete n[key];
          } else if (key.startsWith(`${fieldName}__`) && !remaining.has(key)) {
            delete n[key];
          }
        }
        return n;
      }
      delete n[fieldName];
      return n;
    });
  }, [allFields, formData]);

  const withCalculatedValues = useCallback((baseData: Record<string, any>): Record<string, any> => {
    const calculatedFields = allFields.filter(
      field => field.type === 'calculated' && field.calculatedExpression && isFieldVisible(field, baseData, allFields)
    );

    if (calculatedFields.length === 0) return baseData;

    const next = { ...baseData };

    // Run multiple passes so calculated fields can safely depend on other
    // calculated fields without requiring a specific field order in the schema.
    for (let pass = 0; pass < Math.max(1, calculatedFields.length); pass += 1) {
      let changed = false;

      for (const field of calculatedFields) {
        const result = evaluateFormula(field.calculatedExpression || '', next);
        if (next[field.fieldName] !== result) {
          next[field.fieldName] = result;
          changed = true;
        }
      }

      if (!changed) break;
    }

    return next;
  }, [allFields]);

  // Merge repeatable data into the main payload for save/submit
  const getMergedData = useCallback((): Record<string, any> => {
    const merged = withCalculatedValues(formData);
    // Store repeatable data under a special key
    if (Object.keys(repeatableData).length > 0) {
      merged.__repeatable = repeatableData;
    }
    // Also flatten repeatable data into named fields for backward compatibility
    for (const [sectionId, entries] of Object.entries(repeatableData)) {
      if (entries.length > 0) {
        merged[`_repeatable_${sectionId}`] = entries;
      }
    }
    return merged;
  }, [formData, repeatableData, withCalculatedValues]);

  // Bubble live changes up to parent (used by Returns to keep allData in sync for Save/Next)
  const onChangeRef = useRef(onChange);
  onChangeRef.current = onChange;
  const didMountRef = useRef(false);
  useEffect(() => {
    if (!onChangeRef.current) return;
    if (!didMountRef.current) { didMountRef.current = true; return; }
    onChangeRef.current(getMergedData());
  }, [formData, repeatableData, getMergedData]);

  const [leftFields, setLeftFields] = useState<Set<string>>(new Set());
  const markLeft = (name: string) => setLeftFields(prev => (prev.has(name) ? prev : new Set(prev).add(name)));

  const validateCurrentStep = (section: FormSection | undefined = currentSection, commit = true): { ok: boolean; entries: Array<{ fieldName: string; label: string; message: string }> } => {
    const currentSection = section;
    if (readOnly || !currentSection) return { ok: true, entries: [] };
    const stepErrors: Record<string, string> = {};
    const entries: Array<{ fieldName: string; label: string; message: string }> = [];
    const pushErr = (field: FormField, message: string) => {
      if (stepErrors[field.fieldName]) return;
      stepErrors[field.fieldName] = message;
      entries.push({ fieldName: field.fieldName, label: field.label || field.fieldName, message });
    };
    const fieldsToCheck = currentSection.fields.filter(f => isFieldVisible(f, formData, allFields));

    for (const field of fieldsToCheck) {
      const val = formData[field.fieldName];
      const required = isFieldRequired(field, formData, allFields);

      if (field.type === 'table') {
        const issues = tableAnswerIssues(field.label, val, field.tableColumns || [], required);
        if (issues.length) {
          for (const issue of issues) pushErr({ ...field, fieldName: issue.row === null ? field.fieldName : `${field.fieldName}__${issue.row}__${issue.columnId}`, label: issue.label }, issue.message);
          continue;
        }
      }
      if (required && (val === undefined || val === null || val === '' || (Array.isArray(val) && val.length === 0))) {
        pushErr(field, `${field.label} is required`);
        continue;
      }
      if (isDeclarationDateField(field, currentSection.title)) {
        const dateErr = declarationDateError(val);
        if (dateErr) { pushErr(field, dateErr); continue; }
      }
      if (['text', 'textarea', 'phone', 'email'].includes(field.type)) {
        const limitErr = registrationTextError(field, val);
        if (limitErr) { pushErr(field, limitErr); continue; }
        const nameErr = personNameError(field, val);
        if (nameErr) { pushErr(field, nameErr); continue; }
      }
      if (val && field.validation) {
        const v = field.validation;
        const strVal = String(val);
        if (v.minLength && strVal.length < v.minLength) pushErr(field, `Minimum ${v.minLength} characters`);
        if (v.maxLength && strVal.length > v.maxLength) pushErr(field, `Maximum ${v.maxLength} characters`);
        if (v.min !== undefined && Number(val) < v.min) pushErr(field, `Minimum value is ${v.min}`);
        if (v.max !== undefined && Number(val) > v.max) pushErr(field, `Maximum value is ${v.max}`);
        if (v.pattern && ['text', 'textarea'].includes(field.type)) {
          try {
            const re = new RegExp(v.pattern);
            if (!re.test(strVal)) pushErr(field, v.patternMessage || 'Invalid format');
          } catch {
            // ignore malformed regex (admin-configured)
          }
        }
      }
      if (field.type === 'email' && val && !isValidEmailFormat(val)) {
        pushErr(field, 'Invalid email address');
      }
      if (field.type === 'email' && val) {
        // Admin-configured verification / uniqueness. Only reachable for fields
        // the user can actually see (hidden sections never get here).
        const emailIssue = validateEmailFieldSettings({
          field,
          fieldKey: field.fieldName,
          value: val,
          ownEmail: (initialData?.[field.fieldName] as string | undefined) ?? null,
        });
        if (emailIssue) pushErr(field, emailIssue);
      }

      if (field.type === 'phone' && val && !/^[+]?[\d\s\-()]{7,20}$/.test(String(val))) {
        pushErr(field, 'Invalid phone number');
      }
      if ((field.type === 'number' || field.type === 'decimal') && val !== undefined && val !== '' && val !== null) {
        const numVal = Number(val);
        if (isNaN(numVal)) {
          pushErr(field, 'Must be a valid number');
        } else {
          const signErr = negativeNumberError(field, val);
          if (signErr) pushErr(field, signErr);
        }
      }
      {
        const idErr = identifierSignError(field, val);
        if (idErr) pushErr(field, idErr);
      }
      // Table per-column validation
      if (field.type === 'table' && Array.isArray(val) && field.tableColumns) {
        for (let r = 0; r < val.length; r++) {
          const row = val[r] || {};
          for (const col of field.tableColumns) {
            const cv = col.validation;
            if (!cv) continue;
            const cellVal = row[col.id];
            if (cellVal === undefined || cellVal === null || cellVal === '') continue;
            const label = `${field.label} → ${col.label} (row ${r + 1})`;
            const errField = { ...field, fieldName: `${field.fieldName}__${r}__${col.id}`, label } as FormField;
            if (col.type === 'text') {
              const s = String(cellVal);
              if (cv.minLength && s.length < cv.minLength) { pushErr(errField, `Minimum ${cv.minLength} characters`); continue; }
              if (cv.maxLength && s.length > cv.maxLength) { pushErr(errField, `Maximum ${cv.maxLength} characters`); continue; }
              if (cv.pattern) {
                try { if (!new RegExp(cv.pattern).test(s)) { pushErr(errField, cv.patternMessage || 'Invalid format'); continue; } } catch { /* intentionally ignored */ }
              }
            }
            if (col.type === 'number') {
              const n = Number(cellVal);
              if (isNaN(n)) { pushErr(errField, 'Must be a valid number'); continue; }
              { const se = negativeNumberError({ type: 'number', label: col.label, validation: cv }, cellVal); if (se) { pushErr(errField, se); continue; } }
              if (cv.min !== undefined && n < cv.min) { pushErr(errField, `Minimum value is ${cv.min}`); continue; }
              if (cv.max !== undefined && n > cv.max) { pushErr(errField, `Maximum value is ${cv.max}`); continue; }
            }
          }
        }
      }
    }

    if (commit) setErrors(stepErrors);
    return { ok: entries.length === 0, entries };
  };

  const reportValidationFailure = (entries: Array<{ fieldName: string; label: string; message: string }>) => {
    if (entries.length === 0) return;
    // Detailed validation stays beside each field; Next may show one short common notice.
    // Scroll to + focus first invalid field after errors paint
    const first = entries[0];
    if (typeof window !== 'undefined' && first) {
      requestAnimationFrame(() => {
        const selector = `[data-field-name="${(window as any).CSS?.escape ? CSS.escape(first.fieldName) : first.fieldName}"]`;
        const el = document.querySelector<HTMLElement>(selector);
        if (el) {
          el.scrollIntoView({ behavior: 'smooth', block: 'center' });
          const focusable = el.querySelector<HTMLElement>('input, select, textarea, [tabindex]:not([tabindex="-1"])');
          focusable?.focus({ preventScroll: true });
        }
      });
    }
  };

  const validateAllDeclarationDates = (skipCurrentSection = false): boolean => {
    if (readOnly) return true;
    const entries: Array<{ fieldName: string; label: string; message: string; section: FormSection }> = [];
    for (const section of visibleSections) {
      if (skipCurrentSection && section.id === currentSection?.id) continue;
      for (const field of section.fields) {
        if (!isFieldVisible(field, formData, allFields) || !isDeclarationDateField(field, section.title)) continue;
        const message = declarationDateError(formData[field.fieldName]);
        if (message) entries.push({ fieldName: field.fieldName, label: field.label || field.fieldName, message, section });
      }
    }
    if (entries.length === 0) return true;

    const firstSection = entries[0].section;
    if (sectionGroups) {
      for (const [letter, forms] of sectionGroups.entries()) {
        const formIndex = forms.findIndex((section) => section.id === firstSection.id);
        if (formIndex >= 0) {
          setActiveGroup(letter);
          setActiveFormIdx(formIndex);
          break;
        }
      }
    } else {
      setCurrentStep(visibleSections.findIndex((section) => section.id === firstSection.id));
    }
    setErrors(Object.fromEntries(entries.map((entry) => [entry.fieldName, entry.message])));
    reportValidationFailure(entries);
    return false;
  };

  const openSection = (target: FormSection) => {
    if (sectionGroups) {
      for (const [letter, forms] of sectionGroups.entries()) {
        const formIndex = forms.findIndex((section) => section.id === target.id);
        if (formIndex >= 0) {
          setActiveGroup(letter);
          setActiveFormIdx(formIndex);
          break;
        }
      }
    } else {
      setCurrentStep(visibleSections.findIndex((section) => section.id === target.id));
    }
  };

  // Completion from outside the form: every visible section must pass the same
  // checks as Next, so a form cannot be marked complete with blank mandatory fields.
  const validateAllSections = (): boolean => {
    if (readOnly) return true;
    for (const section of visibleSections) {
      if (section.isRepeatable) continue;
      const res = validateCurrentStep(section, false);
      if (res.ok) continue;
      openSection(section);
      setErrors(Object.fromEntries(res.entries.map((entry) => [entry.fieldName, entry.message])));
      toast.error('Please complete or correct the highlighted fields before continuing.', { id: 'form-next-validation' });
      reportValidationFailure(res.entries);
      return false;
    }
    return validateAllDeclarationDates();
  };

  useEffect(() => {
    if (!onCompletionValidator) return;
    onCompletionValidator(() => validateAllSections());
    return () => onCompletionValidator(null);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- the values the check reads are listed
  }, [onCompletionValidator, visibleSections, formData, allFields, readOnly, sectionGroups, currentSection?.id]);

  useEffect(() => {
    if (!onDeclarationDateValidator) return;
    onDeclarationDateValidator(() => validateAllDeclarationDates());
    return () => onDeclarationDateValidator(null);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- the values the check reads are listed
  }, [onDeclarationDateValidator, visibleSections, formData, allFields, readOnly, sectionGroups, currentSection?.id]);

  const handleNext = () => {
    // View navigation only changes the displayed section, regardless of stored answers.
    if (!readOnly) {
      const res = validateCurrentStep();
      if (!res.ok) {
        toast.error('Please complete or correct the highlighted fields before continuing.', { id: 'form-next-validation' });
        reportValidationFailure(res.entries);
        return;
      }
    }
    if (sectionGroups) {
      if (activeFormIdx < activeGroupForms.length - 1) {
        setActiveFormIdx(prev => prev + 1);
      } else {
        // Move to next group
        const nextGroupIdx = groupKeys.indexOf(activeGroup) + 1;
        if (nextGroupIdx < groupKeys.length) {
          setActiveGroup(groupKeys[nextGroupIdx]);
          setActiveFormIdx(0);
        }
      }
    } else {
      if (currentStep < visibleSections.length - 1) setCurrentStep(prev => prev + 1);
    }
  };

  const handlePrev = () => {
    if (sectionGroups) {
      if (activeFormIdx > 0) {
        setActiveFormIdx(prev => prev - 1);
      } else {
        // Move to previous group's last form
        const prevGroupIdx = groupKeys.indexOf(activeGroup) - 1;
        if (prevGroupIdx >= 0) {
          const prevKey = groupKeys[prevGroupIdx];
          setActiveGroup(prevKey);
          setActiveFormIdx((sectionGroups.get(prevKey)?.length || 1) - 1);
        }
      }
    } else {
      if (currentStep > 0) setCurrentStep(prev => prev - 1);
    }
  };

  // Callers may return a promise that rejects when the write is refused; the
  // caller surfaces the error itself, we only prevent an unhandled rejection.
  const runSave = (fn: (data: Record<string, any>) => void | Promise<void>, data: Record<string, any>) => {
    try {
      const maybe = fn(data) as unknown;
      if (maybe && typeof (maybe as Promise<void>).catch === 'function') {
        (maybe as Promise<void>).catch(() => undefined);
      }
    } catch {
      // handled by caller
    }
  };

  const handleSaveDraft = () => runSave(onSaveDraft, getMergedData());

  const handleSubmit = () => {
    if (readOnly) return;
    const res = validateCurrentStep();
    if (!res.ok) { reportValidationFailure(res.entries); return; }
    // Section tabs do not run Next: a declaration date in any other visible
    // section must still be corrected before this form can be submitted.
    if (!validateAllDeclarationDates(true)) return;
    // A period-series table (Year 1, Year 2, Year 3 …) on a section the applicant
    // skipped through the section tabs must still be complete before the form is.
    for (const section of visibleSections) {
      if (section === currentSection || section.isRepeatable) continue;
      for (const field of section.fields) {
        if (field.type !== 'table' || !seriesColumn(field.tableColumns || []) || !isFieldVisible(field, formData, allFields)) continue;
        const issues = tableAnswerIssues(field.label, formData[field.fieldName], field.tableColumns || [], isFieldRequired(field, formData, allFields));
        if (!issues.length) continue;
        if (!sectionGroups) setCurrentStep(visibleSections.indexOf(section));
        const entries = issues.map(issue => ({ fieldName: issue.row === null ? field.fieldName : `${field.fieldName}__${issue.row}__${issue.columnId}`, label: issue.label, message: issue.message }));
        setErrors(Object.fromEntries(entries.map(e => [e.fieldName, e.message])));
        reportValidationFailure(entries);
        return;
      }
    }
    if (stepStorageKey) {
      try {
        sessionStorage.removeItem(stepStorageKey);
      } catch {
        // noop
      }
    }
    runSave(onSubmit, getMergedData());
  };


  // Handle file upload to storage.
  // When formId is provided (Form Management context), uses versioned upload:
  // uploading another file for the same field creates a new version of the same
  // logical document group. Otherwise falls back to the legacy uploadFormFile.
  // Size limits come from the field; the format rule is the application-wide
  // one (`uploadRules.ts`), narrowed by what the designer ticked for the field.
  // A format refusal is shown below the field (`UploadRuleNote`), keyed by `key`.
  const fileFieldRule = (validation?: { allowedTypes?: string[] } | null) => uploadRule(null, validation?.allowedTypes);
  const validateFileAgainstField = async (field: Pick<FormField, 'validation'>, file: File, key: string): Promise<string | null> => {
    const v = field.validation;
    if (v?.maxSizeMB && file.size > v.maxSizeMB * 1024 * 1024) {
      return `File exceeds maximum size of ${v.maxSizeMB} MB`;
    }
    if (v?.minSizeKB && file.size < v.minSizeKB * 1024) {
      return `File must be at least ${v.minSizeKB} KB`;
    }
    const rule = fileFieldRule(v);
    const formatError = await uploadFileError(file, rule);
    reportUploadError(key, formatError);
    if (!formatError) rememberUploadField(file, key, rule);
    return formatError;
  };
  const showFileProblem = (message: string) => { if (!isUploadFormatMessage(message)) toast.error(message); };

  const handleFileUpload = async (field: FormField, file: File) => {
    if (previewMode) {
      const previewError = await validateFileAgainstField(field, file, field.fieldName);
      if (previewError) { showFileProblem(previewError); return; }
      updateField(field.fieldName, { name: file.name, url: '', type: file.type, size: file.size, filePath: '' });
      toast.info('Preview only — the file was checked but not uploaded.');
      return;
    }
    if (!user) { toast.error('You must be logged in to upload files'); return; }
    const validationError = await validateFileAgainstField(field, file, field.fieldName);
    if (validationError) { showFileProblem(validationError); return; }
    const fieldName = field.fieldName;
    setUploadingFields(prev => ({ ...prev, [fieldName]: true }));

    const existing = formData[fieldName] as (FormFileData & { groupId?: string; versionId?: string; version?: number }) | undefined;

    if (formId) {
      const docType = (field as any).documentType || fieldName;
      const res = await uploadVersionedDocument({
        file,
        userId: user.id,
        entityType: entityType || 'form_submission',
        entityId: entityId || applicationId || submissionId || null,
        documentType: docType,
        documentLabel: field.label || fieldName,
        displayName: file.name,
        formId,
        fieldId: field.id,
        submissionId: submissionId || applicationId || undefined,
        groupId: existing?.groupId,
      });
      setUploadingFields(prev => ({ ...prev, [fieldName]: false }));
      if (res.success === true) {
        const data = res.data;
        const value: FormFileData & { groupId: string; versionId: string; version: number; documentType: string } = {
          name: file.name,
          url: '',
          type: file.type,
          size: file.size,
          filePath: existing?.filePath || '',
          uploadId: data.fileUploadId,
          groupId: data.groupId,
          versionId: data.versionId,
          version: data.version,
          documentType: docType,
        };
        updateField(fieldName, value);
        toast.success(`${file.name} uploaded (v${data.version})`);
      } else {
        toast.error((res as { success: false; error: string }).error || 'Upload failed');
      }
      return;
    }

    const result = await uploadFormFile(file, user.id, applicationId);
    setUploadingFields(prev => ({ ...prev, [fieldName]: false }));
    if (result.success && result.data) {
      updateField(fieldName, result.data);
      toast.success(`${file.name} uploaded`);
    } else {
      toast.error(result.error || 'Upload failed');
    }
  };

  // Handle file removal
  const handleFileRemove = async (fieldName: string) => {
    // Remove the working answer only; saved versions may still refer to this file.
    updateField(fieldName, '');
  };

  // Multi-file upload: append each successful upload to the field's array value.
  // Each file becomes its own document group (no groupId passed), so re-uploading a
  // different file does NOT replace prior rows. To re-version a specific row, that
  // row's group is targeted via the History dialog.
  const handleMultiFileUpload = async (field: FormField, chosen: File[]) => {
    if (!user) { toast.error('You must be logged in to upload files'); return; }
    // Refused files are left out; the files already attached stay as they are.
    const files: File[] = [];
    let refusal: string | null = null;
    for (const file of chosen) {
      const problem = await validateFileAgainstField(field, file, field.fieldName);
      if (problem) { refusal = problem; showFileProblem(problem); } else files.push(file);
    }
    if (refusal && isUploadFormatMessage(refusal)) reportUploadError(field.fieldName, refusal);
    if (!files.length) return;
    const fieldName = field.fieldName;
    setUploadingFields(prev => ({ ...prev, [fieldName]: true }));
    const docType = (field as any).documentType || fieldName;
    const existing: any[] = Array.isArray(formData[fieldName]) ? [...formData[fieldName]] : [];
    let okCount = 0;
    let failCount = 0;
    for (const file of files) {
      const res = await uploadVersionedDocument({
        file,
        userId: user.id,
        entityType: entityType || 'form_submission',
        entityId: entityId || applicationId || submissionId || null,
        documentType: docType,
        documentLabel: field.label || fieldName,
        displayName: file.name,
        formId,
        fieldId: field.id,
        submissionId: submissionId || applicationId || undefined,
      });
      if (res.success === true) {
        okCount += 1;
        existing.push({
          name: file.name,
          url: '',
          type: file.type,
          size: file.size,
          filePath: '',
          uploadId: res.data.fileUploadId,
          groupId: res.data.groupId,
          versionId: res.data.versionId,
          version: res.data.version,
          documentType: docType,
        });
      } else {
        failCount += 1;
        toast.error(`${file.name}: ${(res as { success: false; error: string }).error || 'Upload failed'}`);
      }
    }
    setUploadingFields(prev => ({ ...prev, [fieldName]: false }));
    if (okCount > 0) {
      updateField(fieldName, existing);
      toast.success(`${okCount} file${okCount > 1 ? 's' : ''} uploaded`);
    }
    if (failCount > 0 && okCount === 0) {
      // already toasted per failure
    }
  };

  const handleMultiFileRemoveAt = (fieldName: string, idx: number) => {
    const list = Array.isArray(formData[fieldName]) ? [...formData[fieldName]] : [];
    list.splice(idx, 1);
    updateField(fieldName, list);
  };

  // Loads a stored form file with a fresh access check. Versioned uploads store an empty
  // filePath in form data, so the real storage path is resolved from the
  // document version / group identifiers first.
  const loadFormFile = async (fileData: FormFileData & { versionId?: string; groupId?: string }): Promise<string> => {
    const path = await resolveFormFileStoragePath(fileData as any);
    if (path) {
      const freshUrl = await refreshFormFileUrl(path);
      if (freshUrl) return freshUrl;
    }
    if (!path && fileData.url?.startsWith('blob:')) return fileData.url;
    throw new Error('Unable to open this document — the stored file could not be located.');
  };
  const formFileRef = (f: any) => ({ name: f.name, type: f.type, path: f.filePath });


  // Repeatable section helpers
  const addRepeatableEntry = (sectionId: string) => {
    setRepeatableData(prev => ({
      ...prev,
      [sectionId]: [...(prev[sectionId] || [{}]), {}],
    }));
  };

  const removeRepeatableEntry = (sectionId: string, idx: number) => {
    setRepeatableData(prev => ({
      ...prev,
      [sectionId]: (prev[sectionId] || []).filter((_, i) => i !== idx),
    }));
  };

  const updateRepeatableField = (sectionId: string, entryIdx: number, fieldName: string, value: any) => {
    setRepeatableData(prev => {
      const entries = [...(prev[sectionId] || [])];
      entries[entryIdx] = { ...entries[entryIdx], [fieldName]: value };
      return { ...prev, [sectionId]: entries };
    });
  };

  const renderAnswerFile = (item: any, key: React.Key, compact = false) => (
    <AnswerFile
      key={key}
      file={formFileRef(item)}
      load={() => loadFormFile(item)}
      size={item.size}
      version={item.version}
      compact={compact}
      onHistory={item.groupId ? () => setHistoryGroup({ groupId: item.groupId, name: item.name }) : undefined}
    />
  );

  /** One question with its stored answer, as text. Used for every read-only view of answers. */
  const renderAnswer = (
    field: FormField,
    data: Record<string, any>,
    val: any,
    baselineForField: unknown,
    baselineProvided: boolean,
  ) => {
    let body: React.ReactNode;
    let changed = baselineProvided && (field.type === 'file'
      ? isFileFieldChanged(val, baselineForField)
      : !deepEqualField(val, baselineForField));

    if (field.type === 'file') {
      const files = (Array.isArray(val) ? val : [val]).filter((f: any) => f && typeof f === 'object' && f.name);
      body = files.length > 0
        ? <div className="space-y-1.5">{files.map((f: any, i: number) => renderAnswerFile(f, `${f.uploadId || f.groupId || f.name}-${i}`))}</div>
        : <AnswerEmpty />;
    } else if (field.type === 'table') {
      const columns = field.tableColumns || [];
      const rows = tableAnswerRows(val, columns);
      const baselineRows = baselineProvided && Array.isArray(baselineForField) ? tableAnswerRows(baselineForField, columns) : null;
      const diff = baselineRows ? diffRepeatable(rows, baselineRows) : null;
      const statusByRow = new Map<number, DiffStatus>();
      diff?.pairs.forEach((p) => { if (p.currentIndex !== null) statusByRow.set(p.currentIndex, p.status); });
      const removed = diff?.pairs.filter((p) => p.status === 'deleted') || [];
      const anyRowChange = !!diff && diff.pairs.some((p) => p.status !== 'unchanged');
      changed = anyRowChange;
      const marker = (rowIdx: number) => {
        const status = statusByRow.get(rowIdx);
        const label = status === 'added' ? 'Added' : status === 'reordered' ? 'Reordered' : status === 'edited' ? 'Changed' : null;
        return label
          ? <Badge variant="outline" className="text-[10px] text-yellow-800 border-yellow-500 bg-yellow-100/70 dark:text-yellow-200">{label}</Badge>
          : null;
      };
      body = (
        <div className="space-y-2">
          <AnswerTable
            label={field.label}
            columns={columns}
            rows={rows}
            leading={anyRowChange ? { header: 'Change', render: (_row, rowIdx) => marker(rowIdx) } : undefined}
            rowClassName={(_row, rowIdx) => {
              const status = statusByRow.get(rowIdx);
              return status && status !== 'unchanged' ? 'bg-yellow-50 dark:bg-yellow-950/30' : undefined;
            }}
            renderCell={(column, row) => {
              const cell = (row as Record<string, any>)[column.id];
              return column.type === 'file' && cell && typeof cell === 'object' && cell.name
                ? renderAnswerFile(cell, column.id, true)
                : undefined;
            }}
          />
          {removed.length > 0 && (
            <div className="text-xs text-muted-foreground border border-dashed border-red-300 bg-red-50/40 dark:bg-red-950/20 rounded-md p-2">
              <div className="font-medium mb-1 text-red-700 dark:text-red-200">{removed.length} row(s) removed since the original application</div>
              {removed.map((p, di) => (
                <div key={di} className="break-words">
                  {columns.map((c) => String((p.original as Record<string, unknown> | null)?.[c.id] ?? '')).filter(Boolean).join(' · ') || '(empty row)'}
                </div>
              ))}
            </div>
          )}
        </div>
      );
    } else if (field.type === 'calculated') {
      body = <AnswerText value={field.calculatedExpression ? evaluateFormula(field.calculatedExpression, data) : '0'} />;
    } else if (field.type === 'checkbox') {
      body = <AnswerValue>{checkboxAnswer(val)}</AnswerValue>;
    } else if (isMasterDataAnswerField(field)) {
      const text = masterAnswerText(val, masterNames);
      body = text === null ? <AnswerEmpty /> : <AnswerValue>{text}</AnswerValue>;
    } else {
      body = <AnswerText value={val} type={field.type} />;
    }

    return (
      <div
        key={field.id}
        className={cn('space-y-0.5', changed && 'rounded-md border border-yellow-400 bg-yellow-50 dark:bg-yellow-950/30 p-2')}
        data-field-name={field.fieldName}
        data-answer-field={field.type}
        data-changed={changed ? 'true' : undefined}
      >
        <AnswerLabel className="flex flex-wrap items-baseline gap-2">
          {field.lineCode && <span className="font-mono text-xs shrink-0 min-w-[3.5rem]">{field.lineCode}</span>}
          <span>{field.type === 'checkbox' ? <RichLabel label={field.label} links={policyLinksInLabel(field.label)} /> : field.label}</span>
          {changed && (
            <Badge variant="outline" className="text-[10px] text-yellow-800 border-yellow-500 bg-yellow-100/70 dark:text-yellow-200">Changed</Badge>
          )}
        </AnswerLabel>
        {body}
      </div>
    );
  };

  const renderField = (
    field: FormField,
    data: Record<string, any>,
    onChange: (fieldName: string, val: any) => void,
    baselineForField?: unknown,
    baselineProvided: boolean = false,
  ) => {
    if (!isFieldVisible(field, data, allFields)) return null;
    const val = data[field.fieldName] ?? field.defaultValue ?? '';
    const required = isFieldRequired(field, data, allFields);
    const error = errors[field.fieldName];
    const isUploading = uploadingFields[field.fieldName];

    const fieldLabel = !isDisplayOnlyFieldType(field.type) && field.type !== 'checkbox' ? (
      <Label className="text-sm flex items-baseline gap-2">
        {field.lineCode && (
          <span className="font-mono text-xs text-muted-foreground shrink-0 min-w-[3.5rem]">
            {field.lineCode}
          </span>
        )}
        <span>
          {field.label}
          {required && !readOnly && <span className="text-destructive ml-1">*</span>}
        </span>
      </Label>
    ) : null;

    let input: React.ReactNode;
    const fieldType = String(field.type || '');

    if (isDisplayOnlyFieldType(fieldType)) {
      if (fieldType === 'divider') {
        input = <div className="border-t border-border my-2" aria-hidden="true" />;
      } else if (fieldType === 'heading' || fieldType === 'section_title') {
        const level = Math.min(6, Math.max(1, Number(field.headingLevel) || 2));
        const Tag = `h${level}` as keyof JSX.IntrinsicElements;
        const sizeClass = ['text-3xl', 'text-2xl', 'text-xl', 'text-lg', 'text-base', 'text-sm'][level - 1];
        input = <Tag className={`${sizeClass} font-semibold text-foreground`}>{resolveDisplayOnlyFieldText(field)}</Tag>;
      } else {
        input = <p className="text-sm text-muted-foreground whitespace-pre-wrap">{resolveDisplayOnlyFieldText(field)}</p>;
      }

      const showLineCode = fieldType !== 'divider' && !!field.lineCode;
      return (
        <div className="space-y-1.5" data-field-name={field.fieldName}>
          {showLineCode ? (
            <div className="flex items-baseline gap-2">
              <span className="font-mono text-xs text-muted-foreground shrink-0 min-w-[3.5rem]">
                {field.lineCode}
              </span>
              <div className="flex-1">{input}</div>
            </div>
          ) : (
            input
          )}
          {error && <p className="text-xs text-destructive">{error}</p>}
        </div>
      );
    }

    if (answerMode) return renderAnswer(field, data, val, baselineForField, baselineProvided);

    const typingNote = !readOnly && ['text', 'email', 'phone', 'textarea'].includes(field.type)
      ? registrationTypingNote(field, val, leftFields.has(field.fieldName))
      : null;

    switch (field.type) {
      case 'text':
      case 'email': {
        const emailSettings = field.type === 'email'
          ? resolveEmailFieldSettings(field)
          : { requireVerification: false, requireUniqueness: false };
        if (field.type === 'email' && (emailSettings.requireVerification || emailSettings.requireUniqueness) && !readOnly) {
          input = (
            <EmailFieldControl
              fieldKey={field.fieldName}
              value={typeof val === 'string' ? val : ''}
              onChange={v => onChange(field.fieldName, v)}
              settings={emailSettings}
              placeholder={field.placeholder}
              disabled={readOnly}
              invalid={!!error}
              formError={error}
              ownEmail={(initialData?.[field.fieldName] as string | undefined) ?? null}
            />
          );
          break;
        }
        input = <Input type={field.type === 'email' ? 'email' : 'text'} maxLength={registrationMaxLength(field)} onBlur={() => {
          if (readOnly) return;
          markLeft(field.fieldName);
          const nameError = personNameError(field, val);
          if (nameError) setErrors(prev => ({ ...prev, [field.fieldName]: nameError }));
        }} value={val} onChange={e => {
          if (!personNameInputAllowed(field, e.target.value, val)) return;
          onChange(field.fieldName, isIdentifierTextField(field) ? stripLeadingMinus(e.target.value) : e.target.value);
        }} placeholder={field.placeholder} disabled={readOnly} />;
        break;
      }

      case 'phone':
        input = <Input type="tel" maxLength={registrationMaxLength(field)} value={val} onChange={e => onChange(field.fieldName, e.target.value)} placeholder={field.placeholder || '+1 (555) 123-4567'} disabled={readOnly} />;
        break;
      case 'number':
      case 'decimal':
        input = (
          <Input
            type="number"
            step={field.type === 'decimal' ? '0.01' : '1'}
            min={allowsNegativeNumber(field) ? field.validation?.min : Math.max(0, field.validation?.min ?? 0)}
            onKeyDown={blockSignKeys(allowsNegativeNumber(field))}
            onPaste={blockSignPaste(allowsNegativeNumber(field))}
            value={val}
            onChange={e => {
              const raw = e.target.value;
              // Pasted or wheel-entered negatives are refused where the field does not accept them.
              if (!numberEntryAllowed(raw, val, allowsNegativeNumber(field), REGISTRATION_LIMITS.numberDigits)) return;
              // Store as number when valid, empty string when blank
              if (raw === '' || raw === '-') {
                onChange(field.fieldName, raw);
              } else {
                const num = field.type === 'decimal' ? parseFloat(raw) : parseInt(raw, 10);
                onChange(field.fieldName, isNaN(num) ? raw : num);
              }
            }}
            placeholder={field.placeholder}
            disabled={readOnly}
          />
        );
        break;
      case 'date':
        input = <Input
          type="date"
          value={val}
          min={!readOnly && isDeclarationDateField(field, currentSection?.title) ? currentDateInputValue() : undefined}
          onChange={e => onChange(field.fieldName, e.target.value)}
          disabled={readOnly}
        />;
        break;
      case 'textarea':
        input = <Textarea maxLength={registrationMaxLength(field)} value={val} onChange={e => onChange(field.fieldName, e.target.value)} placeholder={field.placeholder} rows={3} disabled={readOnly} />;
        break;
      case 'select':
        if (field.optionSource === 'master_data' && field.masterDataTypeCode) {
          input = <MasterDataField field={field} value={val} onChange={onChange} disabled={readOnly} placeholder={field.placeholder} allFormData={data} />;
        } else {
          input = (
            <Select value={val} onValueChange={v => onChange(field.fieldName, v)} disabled={readOnly}>
              <SelectTrigger><SelectValue placeholder={field.placeholder || 'Select...'} /></SelectTrigger>
              <SelectContent>{(field.options || []).map(o => <SelectItem key={o} value={o}>{o}</SelectItem>)}</SelectContent>
            </Select>
          );
        }
        break;
      case 'multi_select':
        if (field.optionSource === 'master_data' && field.masterDataTypeCode) {
          input = <MasterDataField field={field} value={val} onChange={onChange} disabled={readOnly} placeholder={field.placeholder} allFormData={data} />;
        } else {
          input = (
            <div className="space-y-1">
              {(field.options || []).map(opt => {
                const selected = Array.isArray(val) ? val : [];
                return (
                  <label key={opt} className="flex items-center gap-2 text-sm">
                    <Checkbox
                      checked={selected.includes(opt)}
                      onCheckedChange={checked => {
                        const next = checked ? [...selected, opt] : selected.filter((v: string) => v !== opt);
                        onChange(field.fieldName, next);
                      }}
                      disabled={readOnly}
                    />
                    {opt}
                  </label>
                );
              })}
            </div>
          );
        }
        break;
      case 'checkbox':
        input = (
          <div className="flex items-center gap-2">
            <Checkbox checked={val === true || val === 'true'} onCheckedChange={v => onChange(field.fieldName, v)} disabled={readOnly} />
            <Label className="text-sm"><RichLabel label={field.label} links={policyLinksInLabel(field.label)} />{required && !readOnly && <span className="text-destructive ml-1">*</span>}</Label>
          </div>
        );
        break;
      case 'radio':
        if (field.optionSource === 'master_data' && field.masterDataTypeCode) {
          input = <MasterDataField field={field} value={val} onChange={onChange} disabled={readOnly} placeholder={field.placeholder} allFormData={data} />;
        } else {
          input = (
            <div className="space-y-1.5">
              {(field.options || []).map(opt => (
                <label key={opt} className="flex items-center gap-2 text-sm cursor-pointer">
                  <input type="radio" name={field.fieldName} value={opt} checked={val === opt} onChange={() => onChange(field.fieldName, opt)} disabled={readOnly} className="accent-primary" />
                  {opt}
                </label>
              ))}
            </div>
          );
        }
        break;
      case 'file':
        if (field.allowMultiple) {
          const multiList: any[] = Array.isArray(val) ? val : [];
          input = (
            <div className="space-y-2">
              {!readOnly && (
                <div className="flex items-center gap-2">
                  <Input
                    type="file"
                    multiple
                    accept={uploadAccept(fileFieldRule(field.validation))}
                    ref={el => { fileInputRefs.current[field.fieldName] = el; }}
                    onChange={e => {
                      const files = Array.from(e.target.files || []);
                      if (files.length) handleMultiFileUpload(field, files);
                      if (e.target) e.target.value = '';
                    }}
                    className="flex-1"
                    disabled={isUploading || !capUploadAllowed}
                    title={!capUploadAllowed ? "You don't have permission to upload documents in this portal" : undefined}
                  />
                  {isUploading && <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />}
                </div>
              )}
              {!readOnly && <UploadRuleNote field={field.fieldName} rule={fileFieldRule(field.validation)} maxSizeMB={uploadMaxSizeMB(field.validation?.maxSizeMB)} />}
              {!readOnly && <p className="text-xs text-muted-foreground">Word and Excel files are download only. Other files can be previewed or downloaded.</p>}
              {multiList.length > 0 && (
                <div className="space-y-1.5">
                  {multiList.map((item: any, idx: number) => (
                    <div key={`${item.uploadId || item.groupId || item.name}-${idx}`} className="flex items-center gap-2 p-2 rounded-lg border bg-muted/30">
                      <FileText className="h-4 w-4 text-primary shrink-0" />
                      <FileReviewActions parts={['name', 'hint']} file={formFileRef(item)} load={() => loadFormFile(item)} className="flex-1" nameClassName="font-normal" />
                      <span className="text-xs text-muted-foreground shrink-0">
                        {item.size ? formatFileSize(item.size) : ''}
                      </span>
                      {item.version && (
                        <span className="text-[10px] uppercase tracking-wide font-medium text-muted-foreground border rounded px-1.5 py-0.5 shrink-0">
                          v{item.version}
                        </span>
                      )}
                      <FileReviewActions parts={['actions']} file={formFileRef(item)} load={() => loadFormFile(item)} />

                      {item.groupId && (
                        <Button
                          variant="ghost"
                          size="icon"
                          className="h-7 w-7"
                          title="Version history"
                          onClick={() => setHistoryGroup({ groupId: item.groupId, name: item.name })}
                        >
                          <History className="h-3.5 w-3.5" />
                        </Button>
                      )}
                      {!readOnly && (
                        <RemoveFileButton name={item.name} className="h-7 w-7" disabled={isUploading || !capUploadAllowed} onRemove={() => handleMultiFileRemoveAt(field.fieldName, idx)} />
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>
          );
          break;
        }
        input = (
          <div className="space-y-2">
            {!readOnly && (
              <div className="flex items-center gap-2">
                <Input
                  type="file"
                  accept={uploadAccept(fileFieldRule(field.validation))}
                  ref={el => { fileInputRefs.current[field.fieldName] = el; }}
                  onChange={e => {
                    const file = e.target.files?.[0];
                    if (file) {
                      handleFileUpload(field, file);
                    }
                    // Reset input so same file can be re-selected
                    if (e.target) e.target.value = '';
                  }}
                  className="flex-1"
                  disabled={isUploading || !capUploadAllowed}
                  title={!capUploadAllowed ? "You don't have permission to upload documents in this portal" : undefined}
                />
                {isUploading && <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />}
              </div>
            )}
            {!readOnly && <UploadRuleNote field={field.fieldName} rule={fileFieldRule(field.validation)} maxSizeMB={uploadMaxSizeMB(field.validation?.maxSizeMB)} />}
              {!readOnly && <p className="text-xs text-muted-foreground">Word and Excel files are download only. Other files can be previewed or downloaded.</p>}
            {val && typeof val === 'object' && val.name && (
              <div className="flex items-center gap-2 p-2 rounded-lg border bg-muted/30">
                <FileText className="h-4 w-4 text-primary shrink-0" />
                <FileReviewActions parts={['name', 'hint']} file={formFileRef(val)} load={() => loadFormFile(val)} className="flex-1" nameClassName="font-normal" />
                <span className="text-xs text-muted-foreground shrink-0">
                  {val.size ? formatFileSize(val.size) : ''}
                </span>
                {val.version && (
                  <span className="text-[10px] uppercase tracking-wide font-medium text-muted-foreground border rounded px-1.5 py-0.5 shrink-0">
                    v{val.version}
                  </span>
                )}
                <FileReviewActions parts={['actions']} file={formFileRef(val)} load={() => loadFormFile(val)} />

                {val.groupId && (
                  <Button
                    variant="ghost"
                    size="icon"
                    className="h-7 w-7"
                    title="Version history"
                    onClick={() => setHistoryGroup({ groupId: val.groupId, name: val.name })}
                  >
                    <History className="h-3.5 w-3.5" />
                  </Button>
                )}
                {!readOnly && (
                  <RemoveFileButton name={val.name} className="h-7 w-7" disabled={isUploading || !capUploadAllowed} onRemove={() => handleFileRemove(field.fieldName)} />
                )}
              </div>
            )}
          </div>
        );
        break;
      case 'table': {
        const seriesCol = seriesColumn(field.tableColumns || []);
        const tableData = Array.isArray(val) ? val : ((!readOnly && seriesStarterRows(field.tableColumns || [])) || [{}]);
        const tableBaseline: any[] | undefined =
          baselineProvided && Array.isArray(baselineForField) ? (baselineForField as any[]) : undefined;
        const tableDiff = tableBaseline ? diffRepeatable(tableData, tableBaseline) : null;
        const tablePairByIdx = new Map<number, DiffPair<any>>();
        tableDiff?.pairs.forEach((p) => { if (p.currentIndex !== null) tablePairByIdx.set(p.currentIndex, p); });
        const tableDeleted = tableDiff?.pairs.filter((p) => p.status === 'deleted') || [];
        input = (
          <div className="space-y-2 overflow-x-auto">
            <table className="w-full text-sm border">
              <thead>
                <tr className="bg-muted">
                  {(field.tableColumns || []).map(col => (
                    <th key={col.id} className="p-2 text-left text-xs font-medium border-b">
                      {col.label}
                      {col.type === 'date' && !readOnly && isFieldRequired(field, formData, allFields)
                        && requiredTableColumnIds(field.tableColumns || [], true).includes(col.id)
                        && <span className="text-destructive ml-1" aria-hidden="true">*</span>}
                    </th>
                  ))}
                  {!readOnly && <th className="w-10 border-b" />}
                </tr>
              </thead>
              <tbody>
                {tableData.map((row: Record<string, any>, rowIdx: number) => {
                  const pair = tablePairByIdx.get(rowIdx);
                  const status: DiffStatus = pair?.status || 'unchanged';
                  const rowChanged = baselineProvided && status !== 'unchanged';
                  const rowBg =
                    status === 'added' || status === 'edited' || status === 'reordered'
                      ? 'border-b bg-yellow-50 dark:bg-yellow-950/30'
                      : 'border-b';
                  const badgeLabel =
                    status === 'added' ? 'Added'
                    : status === 'reordered' ? 'Reordered'
                    : status === 'edited' ? 'Changed'
                    : null;
                  return (
                  <tr key={rowIdx} className={rowBg}>
                    {(field.tableColumns || []).map((col, colIdx) => (
                      <td key={col.id} className={cn("p-1 align-top", errors[`${field.fieldName}__${rowIdx}__${col.id}`] && "bg-destructive/10")} data-field-name={`${field.fieldName}__${rowIdx}__${col.id}`}>
                        {rowChanged && colIdx === 0 && badgeLabel && (
                          <Badge variant="outline" className="mb-1 text-[10px] text-yellow-800 border-yellow-500 bg-yellow-100/70 dark:text-yellow-200">{badgeLabel}</Badge>
                        )}
                        {col.type === 'file' ? (
                          (() => {
                            const cellKey = `${field.fieldName}__${rowIdx}__${col.id}`;
                            const cellVal = row[col.id] as (FormFileData | undefined);
                            const uploading = !!uploadingFields[cellKey];
                            return (
                              <div>
                              <div className="flex items-center gap-1">
                                <input
                                  id={`file-${cellKey}`}
                                  type="file"
                                  className="hidden"
                                  accept={uploadAccept(fileFieldRule(col.validation))}
                                  disabled={readOnly || uploading}
                                  onChange={async (e) => {
                                    const file = e.target.files?.[0];
                                    e.target.value = '';
                                    if (!file) return;
                                    if (!user) { toast.error('You must be logged in to upload files'); return; }
                                    const colErr = await validateFileAgainstField({ validation: col.validation } as any, file, cellKey);
                                    if (colErr) { showFileProblem(colErr); return; }
                                    setUploadingFields(prev => ({ ...prev, [cellKey]: true }));
                                    if (formId) {
                                      const docType = (col as any).documentType || `${field.fieldName}.${col.id}`;
                                      const existing = row[col.id] as any;
                                      const res = await uploadVersionedDocument({
                                        file,
                                        userId: user.id,
                                        entityType: entityType || 'form_submission',
                                        entityId: entityId || applicationId || submissionId || null,
                                        documentType: docType,
                                        documentLabel: col.label || field.label || col.id,
                                        displayName: file.name,
                                        formId,
                                        fieldId: `${field.id}.${col.id}`,
                                        submissionId: submissionId || applicationId || undefined,
                                        groupId: existing?.groupId,
                                      });
                                      setUploadingFields(prev => ({ ...prev, [cellKey]: false }));
                                      if (res.success === true) {
                                        const newData = [...tableData];
                                        newData[rowIdx] = {
                                          ...newData[rowIdx],
                                          [col.id]: {
                                            name: file.name,
                                            url: '',
                                            type: file.type,
                                            size: file.size,
                                            filePath: '',
                                            uploadId: res.data.fileUploadId,
                                            groupId: res.data.groupId,
                                            versionId: res.data.versionId,
                                            version: res.data.version,
                                            documentType: docType,
                                          },
                                        };
                                        onChange(field.fieldName, newData);
                                        toast.success(`${file.name} uploaded (v${res.data.version})`);
                                      } else {
                                        toast.error((res as { success: false; error: string }).error || 'Upload failed');
                                      }
                                      return;
                                    }
                                    const result = await uploadFormFile(file, user.id, applicationId);
                                    setUploadingFields(prev => ({ ...prev, [cellKey]: false }));
                                    if (result.success && result.data) {
                                      const newData = [...tableData];
                                      newData[rowIdx] = { ...newData[rowIdx], [col.id]: result.data };
                                      onChange(field.fieldName, newData);
                                      toast.success(`${file.name} uploaded`);
                                    } else {
                                      toast.error(result.error || 'Upload failed');
                                    }
                                  }}

                                />
                                {cellVal?.name ? (
                                  <>
                                    <span className="text-xs truncate max-w-[140px]" title={cellVal.name}>{cellVal.name}</span>
                                    {!readOnly && (
                                      <RemoveFileButton name={cellVal.name} className="h-6 w-6"
                                        disabled={uploading || !capUploadAllowed}
                                        onRemove={() => {
                                          const newData = [...tableData];
                                          newData[rowIdx] = { ...newData[rowIdx], [col.id]: '' };
                                          onChange(field.fieldName, newData);
                                        }}
                                      />
                                    )}
                                  </>
                                ) : (
                                  <Button data-rbac="form_management.edit"
                                    type="button"
                                    variant="outline"
                                    size="sm"
                                    className="h-7 text-xs"
                                    disabled={readOnly || uploading}
                                    onClick={() => document.getElementById(`file-${cellKey}`)?.click()}
                                  >
                                    {uploading ? <Loader2 className="h-3 w-3 mr-1 animate-spin" /> : <Upload className="h-3 w-3 mr-1" />}
                                    Upload
                                  </Button>
                                )}
                              </div>
                              {!readOnly && <UploadRuleNote field={cellKey} rule={fileFieldRule(col.validation)} maxSizeMB={uploadMaxSizeMB(col.validation?.maxSizeMB)} className="text-[11px]" />}
                              </div>
                            );
                          })()
                        ) : col.type === 'select' ? (
                          <Select
                            value={row[col.id] || ''}
                            onValueChange={(v) => {
                              const newData = [...tableData];
                              newData[rowIdx] = { ...newData[rowIdx], [col.id]: v };
                              onChange(field.fieldName, newData);
                            }}
                            disabled={readOnly}
                          >
                            <SelectTrigger
                            aria-label={`${col.label} (row ${rowIdx + 1})`}
                            aria-invalid={!!errors[`${field.fieldName}__${rowIdx}__${col.id}`]}
                            aria-describedby={errors[`${field.fieldName}__${rowIdx}__${col.id}`] ? `${field.fieldName}__${rowIdx}__${col.id}__error` : undefined}
                            className={cn("h-8 text-xs", errors[`${field.fieldName}__${rowIdx}__${col.id}`] && "border-destructive focus:ring-destructive")}
                          ><SelectValue placeholder="Select..." /></SelectTrigger>
                            <SelectContent>
                              {(col.options || []).map((opt, i) => (
                                <SelectItem key={i} value={opt}>{opt}</SelectItem>
                              ))}
                            </SelectContent>
                          </Select>
                        ) : (
                          <Input
                            type={col.type === 'number' ? 'number' : col.type === 'date' ? 'date' : 'text'}
                            value={row[col.id] ?? ''}
                            placeholder={col.type === 'number' ? 'Number' : undefined}
                            aria-label={`${col.label} (row ${rowIdx + 1})`}
                            aria-invalid={!!errors[`${field.fieldName}__${rowIdx}__${col.id}`]}
                            aria-describedby={errors[`${field.fieldName}__${rowIdx}__${col.id}`] ? `${field.fieldName}__${rowIdx}__${col.id}__error` : undefined}
                            min={col.type === 'number' ? (allowsNegativeNumber({ type: 'number', label: col.label, validation: col.validation }) ? col.validation?.min : Math.max(0, col.validation?.min ?? 0)) : undefined}
                            onKeyDown={col.type === 'number' ? blockSignKeys(allowsNegativeNumber({ type: 'number', label: col.label, validation: col.validation })) : undefined}
                            onPaste={col.type === 'number' ? blockSignPaste(allowsNegativeNumber({ type: 'number', label: col.label, validation: col.validation })) : undefined}
                            max={col.type === 'number' ? col.validation?.max : undefined}
                            minLength={col.type === 'text' ? col.validation?.minLength : undefined}
                            maxLength={col.type === 'text' ? registrationMaxLength({ type: 'text', label: col.label, validation: col.validation }) : undefined}
                            pattern={col.type === 'text' ? col.validation?.pattern : undefined}
                            title={col.type === 'text' ? col.validation?.patternMessage : undefined}
                            onChange={e => {
                              const val = e.target.value;
                              if (!personNameInputAllowed(col, val, row[col.id])) return;
                              if (col.type === 'number' && !numberEntryAllowed(val, row[col.id], allowsNegativeNumber({ type: 'number', label: col.label, validation: col.validation }), REGISTRATION_LIMITS.numberDigits)) return;
                              if (col.type === 'text' && val && col.validation?.pattern) {
                                try {
                                  const re = new RegExp(col.validation.pattern);
                                  if (!re.test(val)) {
                                    // allow typing but mark invalid via HTML5; show toast only on blur via title
                                  }
                                } catch { /* intentionally ignored */ }
                              }
                              const newData = [...tableData];
                              newData[rowIdx] = { ...newData[rowIdx], [col.id]: val };
                              onChange(field.fieldName, newData);
                            }}
                            disabled={readOnly}
                            className={cn("h-8 text-xs", errors[`${field.fieldName}__${rowIdx}__${col.id}`] && "border-destructive focus-visible:ring-destructive")}
                          />
                        )}
                        {errors[`${field.fieldName}__${rowIdx}__${col.id}`] && <p id={`${field.fieldName}__${rowIdx}__${col.id}__error`} role="alert" className="text-xs text-destructive mt-1">{errors[`${field.fieldName}__${rowIdx}__${col.id}`]}</p>}
                      </td>
                    ))}
                    {!readOnly && (
                      <td className="p-1">
                        <Button variant="ghost" size="icon" className="h-7 w-7 text-destructive" aria-label={`Delete row ${rowIdx + 1}`} onClick={async () => {
                          if (!(await confirmRowRemoval(`row ${rowIdx + 1}`))) return;
                          const newData = tableData.filter((_: any, i: number) => i !== rowIdx);
                          onChange(field.fieldName, newData.length ? newData : [{}]);
                        }}>
                          <Trash2 className="h-3 w-3" />
                        </Button>
                      </td>
                    )}
                  </tr>
                  );
                })}
              </tbody>
            </table>
            {tableDeleted.length > 0 && (
              <div className="text-[11px] text-muted-foreground border border-dashed border-red-300 bg-red-50/40 dark:bg-red-950/20 rounded-md p-2">
                <div className="font-medium mb-1 text-red-700 dark:text-red-200">{tableDeleted.length} row(s) removed since the original application</div>
                {tableDeleted.map((p, di) => (
                  <div key={di} className="truncate">
                    {Object.values((p.original as Record<string, unknown>) || {}).slice(0, 4).map((v) => String(v ?? '')).join(' · ') || '(empty row)'}
                  </div>
                ))}
              </div>
            )}
            {seriesCol && !readOnly && (
              <p className="text-xs text-muted-foreground">Complete one row for each of {seriesCol.options!.join(', ')}. Every column is required and takes numbers only where a figure is asked for.</p>
            )}
            {!readOnly && !(seriesCol && tableData.length >= seriesCol.options!.length) && (
              <Button data-rbac="form_management.edit" variant="outline" size="sm" className="text-xs" onClick={() => onChange(field.fieldName, [...tableData, {}])}>
                <Plus className="h-3 w-3 mr-1" /> Add Row
              </Button>
            )}
          </div>
        );
        break;
      }
      case 'calculated': {
        const result = field.calculatedExpression
          ? evaluateFormula(field.calculatedExpression, data)
          : '0';
        input = <Input value={result} disabled className="bg-muted" />;
        break;
      }
      default:
        input = <Input maxLength={registrationMaxLength(field)} value={val} onChange={e => onChange(field.fieldName, e.target.value)} disabled={readOnly} />;
    }

    // Diff-highlight. When a baseline is explicitly supplied (top-level or per
    // repeatable entry), compare against it. Tables handle their own per-row
    // highlighting above; here we still mark the table-level container if any
    // row differs. Files use identity-aware compare.
    let changed = false;
    if (baselineProvided) {
      if (field.type === 'file') {
        changed = isFileFieldChanged(val, baselineForField);
      } else {
        changed = !deepEqualField(val, baselineForField);
      }
    }

    return (
      <div
        key={field.id}
        className={
          changed
            ? 'space-y-1.5 rounded-md border border-yellow-400 bg-yellow-50 dark:bg-yellow-950/30 p-2'
            : 'space-y-1.5'
        }
        data-field-name={field.fieldName}
        data-changed={changed ? 'true' : undefined}
      >
        {fieldLabel && changed ? (
          <div className="flex items-center gap-2 flex-wrap">
            {fieldLabel}
            <Badge variant="outline" className="text-yellow-800 border-yellow-500 bg-yellow-100/70 dark:text-yellow-200">
              Changed
            </Badge>
          </div>
        ) : (
          fieldLabel
        )}
        {input}
        {field.helpText && <p className="text-[10px] text-muted-foreground">{field.helpText}</p>}
        {error && <p className="text-xs text-destructive">{error}</p>}
        {!error && typingNote && <p className="text-xs text-destructive" role="alert">{typingNote}</p>}
      </div>
    );
  };

  if (!currentSection) {
    return (
      <Card>
        <CardContent className="py-12 text-center">
          <p className="text-muted-foreground">This form has no sections configured.</p>
        </CardContent>
      </Card>
    );
  }

  const isAtVeryStart = sectionGroups
    ? groupKeys.indexOf(activeGroup) === 0 && activeFormIdx === 0
    : currentStep === 0;

  const isAtVeryEnd = sectionGroups
    ? groupKeys.indexOf(activeGroup) === groupKeys.length - 1 && activeFormIdx === activeGroupForms.length - 1
    : currentStep === visibleSections.length - 1;

  // Total forms across all groups for progress
  const totalFormsCount = sectionGroups
    ? Array.from(sectionGroups.values()).reduce((sum, g) => sum + g.length, 0)
    : visibleSections.length;
  const completedFormsCount = sectionGroups
    ? groupKeys.slice(0, groupKeys.indexOf(activeGroup)).reduce((sum, k) => sum + (sectionGroups.get(k)?.length || 0), 0) + activeFormIdx + 1
    : currentStep + 1;
  const overallProgress = totalFormsCount > 0 ? (completedFormsCount / totalFormsCount) * 100 : 0;

  return (
    <div className="space-y-6">
      {/* Progress */}
      <div className="space-y-3">
        <div className="flex items-center justify-between text-xs text-muted-foreground">
          <span>{formName}</span>
          <span>Form {completedFormsCount} of {totalFormsCount}</span>
        </div>
        <Progress value={overallProgress} className="h-2" />

        {/* Two-level navigation for grouped forms */}
        {sectionGroups && (
          <div className="space-y-3">
            {/* Group tabs (A Forms, B Forms, etc.) */}
            <div className="flex flex-wrap gap-1.5">
              {groupKeys.map(key => {
                const isActive = key === activeGroup;
                const groupForms = sectionGroups.get(key) || [];
                const allCompleted = groupForms.every(s => isSectionCompleted(s));
                return (
                  <button
                    key={key}
                    onClick={() => { setActiveGroup(key); setActiveFormIdx(0); }}
                    aria-current={isActive ? 'step' : undefined}
                    className={`
                      flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-semibold transition-all border
                      ${isActive
                        ? 'bg-primary text-primary-foreground border-primary ring-2 ring-primary/40 shadow-md'
                        : allCompleted
                          ? 'bg-primary/10 text-primary border-primary/30 hover:bg-primary/20'
                          : 'bg-muted/50 text-muted-foreground border-transparent hover:bg-muted'
                      }
                    `}
                  >
                    {key} Forms
                    {allCompleted && !isActive && <CheckCircle2 className="h-3.5 w-3.5" />}
                  </button>
                );
              })}
            </div>

            {/* Sub-form buttons */}
            <div className="flex flex-wrap gap-1.5">
              {activeGroupForms.map((s, i) => {
                const isActive = i === activeFormIdx;
                const isCompleted = isSectionCompleted(s);
                return (
                  <button
                    key={s.id}
                    onClick={() => setActiveFormIdx(i)}
                    title={s.title}
                    aria-current={isActive ? 'step' : undefined}
                    className={`
                      flex items-center gap-1.5 px-3 py-1.5 rounded-md text-xs font-medium transition-all border
                      ${isActive
                        ? 'bg-primary text-primary-foreground border-primary ring-2 ring-primary/40 shadow-sm'
                        : isCompleted
                          ? 'bg-primary/10 text-primary border-primary/30 hover:bg-primary/20'
                          : 'bg-muted/50 text-muted-foreground border-transparent hover:bg-muted'
                      }
                    `}
                  >
                    <span className="truncate max-w-[200px]">{s.title}</span>
                    {isCompleted && !isActive && <CheckCircle2 className="h-3 w-3 shrink-0" />}
                  </button>
                );
              })}
            </div>

          </div>
        )}

        {/* Simple tab navigation for non-grouped multi-section forms */}
        {showTabs && (
          <div className="flex flex-wrap gap-1.5">
            {visibleSections.map((s, i) => {
              const isActive = i === currentStep;
              const isCompleted = isSectionCompleted(s);
              const letter = String.fromCharCode(65 + i);
              return (
                <button
                  key={s.id}
                  onClick={() => setCurrentStep(i)}
                  title={s.title}
                  aria-current={isActive ? 'step' : undefined}
                  className={`
                    relative flex items-center gap-1.5 px-3 py-1.5 rounded-md text-xs font-medium transition-all border
                    ${isActive
                      ? 'bg-primary text-primary-foreground border-primary ring-2 ring-primary/40 shadow-sm'
                      : isCompleted
                        ? 'bg-primary/10 text-primary border-primary/30 hover:bg-primary/20'
                        : 'bg-muted/50 text-muted-foreground border-transparent hover:bg-muted'
                    }
                  `}
                >

                  {showFullTabTitles ? (
                    <span className="max-w-[200px] truncate">{s.title}</span>
                  ) : (
                    <>
                      <span className="font-bold">{letter}</span>
                      <span className="hidden sm:inline max-w-[120px] truncate">{s.title}</span>
                    </>
                  )}
                  {isCompleted && !isActive && (
                    <CheckCircle2 className="h-3 w-3 text-primary shrink-0" />
                  )}
                </button>
              );
            })}
          </div>
        )}
      </div>

      {/* Section Content */}
      <Card>
        <CardHeader className="pb-3 px-4 sm:px-6">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
            <div>
              <CardTitle className={answerMode ? 'text-[17px] font-semibold leading-6' : 'text-base sm:text-lg'}>{currentSection.title}</CardTitle>
              {currentSection.description && (
                <p className="text-sm text-muted-foreground mt-1">{currentSection.description}</p>
              )}
            </div>
            {currentSection.isRepeatable && (
              <Badge variant="outline" className="text-xs">Repeatable</Badge>
            )}
          </div>
        </CardHeader>
        <CardContent className="space-y-4 px-4 sm:px-6">
          {!currentSection.isRepeatable ? (
            <RowsGrid
              divided={answerMode}
              rows={currentSection.rows || []}
              renderField={(field) => renderField(
                field,
                formData,
                updateField,
                originalData ? originalData[field.fieldName] : undefined,
                !!originalData,
              )}
            />
          ) : (
            <div className="space-y-4">
              {(() => {
                const entries = repeatableData[currentSection.id] || [{}];
                const pairsInfo = repeatablePairsBySection[currentSection.id];
                const baselineEntries = repeatableBaseline[currentSection.id];
                // Map currentIndex → pair so each editable entry can lookup
                // its diff status without re-running deepEqualField.
                const pairByCurrentIdx = new Map<number, DiffPair<any>>();
                pairsInfo?.pairs.forEach((p) => {
                  if (p.currentIndex !== null) pairByCurrentIdx.set(p.currentIndex, p);
                });
                const deletedPairs = pairsInfo?.pairs.filter((p) => p.status === 'deleted') || [];
                const statusBadge = (status: DiffStatus | undefined) => {
                  if (!status || status === 'unchanged') return null;
                  const label =
                    status === 'added' ? 'Added'
                    : status === 'deleted' ? 'Deleted'
                    : status === 'reordered' ? 'Reordered'
                    : 'Changed';
                  return (
                    <Badge variant="outline" className="text-[10px] text-yellow-800 border-yellow-500 bg-yellow-100/70 dark:text-yellow-200">
                      {label}
                    </Badge>
                  );
                };
                return (
                  <>
                    {entries.map((entry, entryIdx) => {
                      const pair = pairByCurrentIdx.get(entryIdx);
                      const baselineEntry = pair?.original ?? (baselineEntries ? baselineEntries[entryIdx] : undefined);
                      const status: DiffStatus = pair?.status ?? (baselineEntries ? 'unchanged' : 'unchanged');
                      const entryHighlight = status === 'added' || status === 'edited' || status === 'reordered';
                      return (
                        <Card
                          key={entryIdx}
                          className={
                            entryHighlight
                              ? 'border-dashed border-yellow-400 bg-yellow-50/40 dark:bg-yellow-950/20'
                              : 'border-dashed'
                          }
                        >
                          <CardHeader className="py-2 px-4 flex-row items-center justify-between">
                            <span className="text-xs font-medium text-muted-foreground flex items-center gap-2">
                              Entry {entryIdx + 1}
                              {statusBadge(status)}
                            </span>
                            {entryIdx > 0 && !readOnly && (
                              <Button variant="ghost" size="icon" className="h-6 w-6 text-destructive" aria-label={`Delete entry ${entryIdx + 1}`} onClick={async () => { if (await confirmRowRemoval(`entry ${entryIdx + 1}`)) removeRepeatableEntry(currentSection.id, entryIdx); }}>
                                <Trash2 className="h-3 w-3" />
                              </Button>
                            )}
                          </CardHeader>
                          <CardContent className="pb-4">
                            <RowsGrid
                              divided={answerMode}
                              rows={currentSection.rows || []}
                              renderField={(field) => renderField(
                                field,
                                entry,
                                (fn, v) => updateRepeatableField(currentSection.id, entryIdx, fn, v),
                                baselineEntry ? (baselineEntry as any)[field.fieldName] : undefined,
                                !!baselineEntries && status !== 'added',
                              )}
                            />
                          </CardContent>
                        </Card>
                      );
                    })}
                    {deletedPairs.map((p, i) => (
                      <Card key={`deleted-${i}`} className="border-dashed border-red-300 bg-red-50/40 dark:bg-red-950/20 opacity-80">
                        <CardHeader className="py-2 px-4 flex-row items-center justify-between">
                          <span className="text-xs font-medium text-muted-foreground flex items-center gap-2">
                            Removed entry
                            <Badge variant="outline" className="text-[10px] text-red-700 border-red-400 bg-red-100/70 dark:text-red-200">Deleted</Badge>
                          </span>
                        </CardHeader>
                        <CardContent className="pb-4 text-xs text-muted-foreground">
                          {Object.entries((p.original as Record<string, unknown>) || {}).slice(0, 6).map(([k, v]) => (
                            <div key={k} className="flex justify-between gap-2 border-b border-dashed py-0.5">
                              <span className="font-medium">{k}</span>
                              <span className="text-right break-all">{String(v ?? '')}</span>
                            </div>
                          ))}
                        </CardContent>
                      </Card>
                    ))}
                    {!readOnly && (
                      <Button data-rbac="form_management.edit" variant="outline" size="sm" onClick={() => addRepeatableEntry(currentSection.id)}>
                        <Plus className="h-4 w-4 mr-1" /> Add Another Entry
                      </Button>
                    )}
                  </>
                );
              })()}
            </div>
          )}
        </CardContent>
      </Card>

      <div className="flex flex-col sm:flex-row items-stretch sm:items-center justify-between gap-3">
        <Button variant="outline" onClick={handlePrev} disabled={isAtVeryStart} className="w-full sm:w-auto">
          <ArrowLeft className="h-4 w-4 mr-2" /> Previous
        </Button>
        <div className="flex flex-col sm:flex-row gap-2">
          {!hideActions && !readOnly && (
            <Button variant="outline" onClick={handleSaveDraft} disabled={saving} className="w-full sm:w-auto">
              <Save className="h-4 w-4 mr-2" /> {saving ? 'Saving...' : 'Save Draft'}
            </Button>
          )}
          {!isAtVeryEnd ? (
            <Button onClick={handleNext} className="w-full sm:w-auto">
              Next <ArrowRight className="h-4 w-4 ml-2" />
            </Button>
          ) : (
            !hideActions && !readOnly && (
              <Button data-rbac="application_management.create"
                onClick={handleSubmit}
                disabled={saving || !capSubmitAllowed}
                title={!capSubmitAllowed ? "You don't have permission to submit in this portal" : undefined}
                className="w-full sm:w-auto"
              >
                <CheckCircle2 className="h-4 w-4 mr-2" /> Submit
              </Button>
            )
          )}
        </div>
      </div>


      <DocumentVersionHistoryDialog
        open={!!historyGroup}
        onOpenChange={(o) => { if (!o) setHistoryGroup(null); }}
        groupId={historyGroup?.groupId || null}
        groupName={historyGroup?.name}
      />
    </div>
  );
}
