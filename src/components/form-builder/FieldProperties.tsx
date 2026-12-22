import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import {
  Card, CardContent, CardDescription, CardHeader, CardTitle,
} from '@/components/ui/card';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import { Switch } from '@/components/ui/switch';
import { allowsNegativeNumber } from '@/lib/numberSign';
import { Checkbox } from '@/components/ui/checkbox';
import { Separator } from '@/components/ui/separator';
import { Settings, Plus, X, Zap, Trash2, Database } from 'lucide-react';
import { fieldTypes } from './FieldPalette';
import type { FormField, FieldType, ValidationRules, ConditionalRule, TableColumn } from '@/types/formBuilder';
import { useMasterDataTypes } from '@/hooks/useMasterData';
import { buildTypeChangePatch, isDestructiveTypeChange } from '@/lib/fieldTypeChange';
import { toast } from '@/hooks/use-toast';

const COMMON_FILE_TYPES = [
  { value: '.pdf', label: 'PDF' },
  { value: '.doc,.docx', label: 'Word' },
  { value: '.xls,.xlsx', label: 'Excel' },
  { value: '.jpg,.jpeg', label: 'JPEG' },
  { value: '.png', label: 'PNG' },
];
// CSV and archives are no longer offered: the application-wide upload rule
// (`uploadRules.ts`) refuses them whatever an older form version lists.

interface Props {
  selectedField: FormField | null;
  allFields: FormField[];
  rowColumns: 1 | 2 | 3 | 4;
  onUpdateField: (id: string, updates: Partial<FormField>) => void;
  onDeleteField?: () => void;
}

export function FormBuilderFieldProperties({ selectedField, allFields, rowColumns, onUpdateField, onDeleteField }: Props) {
  const { data: masterDataTypes = [] } = useMasterDataTypes();
  if (!selectedField) {
    return (
      <Card className="sticky top-6">
        <CardHeader>
          <CardTitle className="text-sm">Field Properties</CardTitle>
          <CardDescription className="text-xs">Select a field to edit</CardDescription>
        </CardHeader>
        <CardContent>
          <div className="text-center py-8">
            <Settings className="h-10 w-10 text-muted-foreground/30 mx-auto mb-3" />
            <p className="text-xs text-muted-foreground">Click on a field to configure it</p>
          </div>
        </CardContent>
      </Card>
    );
  }

  const f = selectedField;
  const isParagraph = f.type === 'paragraph';
  const isHeading = f.type === 'heading';
  const hasOptions = ['radio', 'select', 'checkbox', 'multi_select'].includes(f.type);
  const isFile = f.type === 'file';
  const isTable = f.type === 'table';
  const isCalculated = f.type === 'calculated';

  const updateValidation = (updates: Partial<ValidationRules>) => {
    onUpdateField(f.id, { validation: { ...f.validation, ...updates } });
  };

  const handleAddOption = () => {
    const opts = f.options || [];
    onUpdateField(f.id, { options: [...opts, `Option ${opts.length + 1}`] });
  };

  const handleRemoveOption = (i: number) => {
    const opts = [...(f.options || [])];
    opts.splice(i, 1);
    onUpdateField(f.id, { options: opts });
  };

  const handleUpdateOption = (i: number, val: string) => {
    const opts = [...(f.options || [])];
    opts[i] = val;
    onUpdateField(f.id, { options: opts });
  };

  // Conditional logic
  const addCondition = () => {
    const rules = f.conditionalLogic || [];
    onUpdateField(f.id, {
      conditionalLogic: [...rules, { fieldId: '', operator: 'equals', value: '', action: 'show' }],
    });
  };

  const updateCondition = (idx: number, updates: Partial<ConditionalRule>) => {
    const rules = [...(f.conditionalLogic || [])];
    rules[idx] = { ...rules[idx], ...updates };
    onUpdateField(f.id, { conditionalLogic: rules });
  };

  const removeCondition = (idx: number) => {
    const rules = [...(f.conditionalLogic || [])];
    rules.splice(idx, 1);
    onUpdateField(f.id, { conditionalLogic: rules });
  };

  // Table columns
  const addTableColumn = () => {
    const cols = f.tableColumns || [];
    onUpdateField(f.id, {
      tableColumns: [...cols, { id: crypto.randomUUID(), label: `Column ${cols.length + 1}`, type: 'text' }],
    });
  };

  const updateTableColumn = (idx: number, updates: Partial<TableColumn>) => {
    const cols = [...(f.tableColumns || [])];
    cols[idx] = { ...cols[idx], ...updates };
    onUpdateField(f.id, { tableColumns: cols });
  };

  const removeTableColumn = (idx: number) => {
    const cols = [...(f.tableColumns || [])];
    cols.splice(idx, 1);
    onUpdateField(f.id, { tableColumns: cols });
  };

  const otherFields = allFields.filter(of => of.id !== f.id);

  return (
    <Card className="sticky top-6 max-h-[calc(100vh-6rem)] overflow-y-auto">
      <CardHeader className="pb-3">
        <CardTitle className="text-sm">Field Properties</CardTitle>
        <CardDescription className="text-xs truncate">Editing: {f.label}</CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        {/* Label */}
        <div className="space-y-1.5">
          <Label className="text-xs">Label</Label>
          <Input value={f.label} onChange={e => onUpdateField(f.id, { label: e.target.value })} className="h-8 text-sm" />
        </div>

        {/* Field Name */}
        <div className="space-y-1.5">
          <Label className="text-xs">Field Name (system key)</Label>
          <Input
            value={f.fieldName}
            onChange={e => onUpdateField(f.id, { fieldName: e.target.value.replace(/[^a-z0-9_]/gi, '_').toLowerCase() })}
            className="h-8 text-sm font-mono"
            placeholder="e.g. business_name"
          />
        </div>

        {/* Field Type */}
        <div className="space-y-1.5">
          <Label className="text-xs">Type</Label>
          <Select
            value={f.type}
            onValueChange={(val: FieldType) => {
              if (val === f.type) return;
              if (isDestructiveTypeChange(f.type, val)) {
                const ok = window.confirm(
                  'Changing the field type may affect how existing responses are displayed or validated, and incompatible settings (options, validation, defaults) will be reset. Continue?'
                );
                if (!ok) return;
              }
              const patch = buildTypeChangePatch(f as any, val);
              onUpdateField(f.id, patch as Partial<FormField>);
              toast({ title: 'Field type updated', description: `Now: ${val}` });
            }}
          >
            <SelectTrigger className="h-8 text-sm"><SelectValue /></SelectTrigger>
            <SelectContent>
              {fieldTypes.map(ft => (
                <SelectItem key={ft.type} value={ft.type}>
                  <div className="flex items-center gap-2">{ft.icon}<span>{ft.label}</span></div>
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>

        {isFile && (
          <div className="flex items-center justify-between gap-2">
            <Label htmlFor={`required-${f.id}`} className="text-xs">Required</Label>
            <Switch
              id={`required-${f.id}`}
              checked={f.required}
              onCheckedChange={required => onUpdateField(f.id, { required })}
            />
          </div>
        )}

        {/* Row Layout: rows own field width; colSpan is retained only for old saved schemas. */}
        <div className="grid grid-cols-2 gap-2">
          <div className="space-y-1.5">
            <Label htmlFor={`field-width-${f.id}`} className="text-xs">Width</Label>
            <Input
              id={`field-width-${f.id}`}
              value={rowColumns === 1 ? 'Full (1 per row)' : `1/${rowColumns} (${rowColumns} per row)`}
              readOnly
              className="h-8 text-sm bg-muted/30"
            />
            <p className="text-[10px] text-muted-foreground">Set by Columns on this field's row.</p>
          </div>
          <div className="space-y-1.5">
            <Label className="text-xs">Start New Row</Label>
            <div className="h-8 flex items-center">
              <Switch
                checked={!!f.newRow}
                onCheckedChange={v => onUpdateField(f.id, { newRow: v })}
              />
            </div>
          </div>
        </div>

        {/* Paragraph content */}
        {isParagraph && (
          <div className="space-y-1.5">
            <Label className="text-xs">Content</Label>
            <Textarea value={f.content || ''} onChange={e => onUpdateField(f.id, { content: e.target.value })} rows={3} className="text-sm" />
          </div>
        )}

        {/* Heading content + level */}
        {isHeading && (
          <>
            <div className="space-y-1.5">
              <Label className="text-xs">Heading Text</Label>
              <Input value={f.content || ''} onChange={e => onUpdateField(f.id, { content: e.target.value })} className="h-8 text-sm" placeholder="Section heading" />
            </div>
            <div className="space-y-1.5">
              <Label className="text-xs">Heading Level</Label>
              <Select
                value={String(f.headingLevel || 2)}
                onValueChange={v => onUpdateField(f.id, { headingLevel: Number(v) as 1|2|3|4|5|6 })}
              >
                <SelectTrigger className="h-8 text-sm"><SelectValue /></SelectTrigger>
                <SelectContent>
                  {[1,2,3,4,5,6].map(n => (
                    <SelectItem key={n} value={String(n)}>H{n}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
          </>
        )}

        {/* Data Source & Options */}
        {hasOptions && (
          <div className="space-y-3">
            <div className="space-y-1.5">
              <Label className="text-xs flex items-center gap-1"><Database className="h-3 w-3" /> Data Source</Label>
              <Select
                value={f.optionSource || 'manual'}
                onValueChange={(v: 'manual' | 'master_data') => {
                  onUpdateField(f.id, {
                    optionSource: v,
                    ...(v === 'manual' ? { masterDataTypeCode: undefined, masterDataParentField: undefined } : {}),
                  });
                }}
              >
                <SelectTrigger className="h-8 text-xs"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="manual">Manual Options</SelectItem>
                  <SelectItem value="master_data">Master Data</SelectItem>
                </SelectContent>
              </Select>
            </div>

            {f.optionSource === 'master_data' ? (
              <div className="space-y-2">
                <div className="space-y-1.5">
                  <Label className="text-[10px] text-muted-foreground">Master Data Type</Label>
                  <Select
                    value={f.masterDataTypeCode || ''}
                    onValueChange={v => onUpdateField(f.id, { masterDataTypeCode: v })}
                  >
                    <SelectTrigger className="h-7 text-xs"><SelectValue placeholder="Select master data..." /></SelectTrigger>
                    <SelectContent>
                      {masterDataTypes.filter(t => t.status === 'active').map(t => (
                        <SelectItem key={t.id} value={t.code || t.name}>{t.name}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                <div className="space-y-1.5">
                  <Label className="text-[10px] text-muted-foreground">Parent Field (for cascading)</Label>
                  <Select
                    value={f.masterDataParentField || '__none__'}
                    onValueChange={v => onUpdateField(f.id, { masterDataParentField: v === '__none__' ? undefined : v })}
                  >
                    <SelectTrigger className="h-7 text-xs"><SelectValue placeholder="None" /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="__none__">None</SelectItem>
                      {otherFields.filter(of => of.optionSource === 'master_data').map(of => (
                        <SelectItem key={of.id} value={of.fieldName}>{of.label}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                  <p className="text-[10px] text-muted-foreground">Filter this list by parent field selection</p>
                </div>
              </div>
            ) : (
              <div className="space-y-2">
                <Label className="text-xs">Options</Label>
                {(f.options || []).map((opt, i) => (
                  <div key={i} className="flex gap-1">
                    <Input value={opt} onChange={e => handleUpdateOption(i, e.target.value)} className="h-7 text-xs" />
                    <Button variant="ghost" size="icon" className="h-7 w-7 shrink-0 text-destructive" onClick={() => handleRemoveOption(i)}>
                      <X className="h-3 w-3" />
                    </Button>
                  </div>
                ))}
                <Button data-rbac="form_management.edit" variant="outline" size="sm" className="w-full text-xs" onClick={handleAddOption}>
                  <Plus className="h-3 w-3 mr-1" /> Add Option
                </Button>
              </div>
            )}
          </div>
        )}

        {/* Table columns */}
        {isTable && (
          <div className="space-y-2">
            <Label className="text-xs">Table Columns</Label>
            {(f.tableColumns || []).map((col, i) => {
              const cv = col.validation || {};
              const updateColValidation = (patch: Partial<ValidationRules>) =>
                updateTableColumn(i, { validation: { ...cv, ...patch } });
              const PRESETS: Record<string, { pattern?: string; msg?: string }> = {
                any: {},
                numeric: { pattern: '^[0-9]+$', msg: 'Only numbers are allowed' },
                alpha: { pattern: '^[A-Za-z\\s]+$', msg: 'Only letters are allowed' },
                alphanumeric: { pattern: '^[A-Za-z0-9\\s]+$', msg: 'Only letters and numbers are allowed' },
                decimal: { pattern: '^-?\\d+(\\.\\d+)?$', msg: 'Only decimal numbers are allowed' },
                no_special: { pattern: '^[A-Za-z0-9_\\-\\s]+$', msg: 'Special characters are not allowed' },
              };
              const current = cv.pattern;
              const preset =
                !current ? 'any' :
                current === PRESETS.numeric.pattern ? 'numeric' :
                current === PRESETS.alpha.pattern ? 'alpha' :
                current === PRESETS.alphanumeric.pattern ? 'alphanumeric' :
                current === PRESETS.decimal.pattern ? 'decimal' :
                current === PRESETS.no_special.pattern ? 'no_special' :
                'custom';
              return (
                <div key={col.id} className="space-y-1.5 p-2 rounded border bg-muted/30">
                  <div className="flex gap-1">
                    <Input aria-label={`Table column ${i + 1} label`} value={col.label} onChange={e => updateTableColumn(i, { label: e.target.value })} className="h-7 text-xs flex-1" placeholder="Column label" />
                    <Select value={col.type} onValueChange={(v: any) => updateTableColumn(i, { type: v })}>
                      <SelectTrigger aria-label={`${col.label} column type`} className="h-7 w-20 text-xs"><SelectValue /></SelectTrigger>
                      <SelectContent>
                        <SelectItem value="text">Text</SelectItem>
                        <SelectItem value="number">Number</SelectItem>
                        <SelectItem value="date">Date</SelectItem>
                        <SelectItem value="select">Select</SelectItem>
                        <SelectItem value="file">File</SelectItem>
                      </SelectContent>
                    </Select>
                    <Button variant="ghost" size="icon" className="h-7 w-7 text-destructive" onClick={() => removeTableColumn(i)}>
                      <X className="h-3 w-3" />
                    </Button>
                  </div>

                  <div className="space-y-1">
                    <Label htmlFor={`column-register-${col.id}`} className="text-[10px] text-muted-foreground">Appointment register field (optional)</Label>
                    <Select value={col.dataKey || 'none'} onValueChange={(v) => updateTableColumn(i, { dataKey: v === 'none' ? undefined : v as TableColumn['dataKey'] })}>
                      <SelectTrigger id={`column-register-${col.id}`} className="h-7 text-xs"><SelectValue /></SelectTrigger>
                      <SelectContent>
                        <SelectItem value="none">Not mapped</SelectItem>
                        <SelectItem value="full_name">Person name</SelectItem>
                        <SelectItem value="person_party_id">Person record identifier</SelectItem>
                        <SelectItem value="fp_individual_id">Fit &amp; Proper individual identifier</SelectItem>
                        <SelectItem value="role_type_key">Position</SelectItem>
                        <SelectItem value="appointment_date">Appointment date</SelectItem>
                        <SelectItem value="is_executive">Executive position</SelectItem>
                      </SelectContent>
                    </Select>
                  </div>

                  {col.type === 'select' && (
                    <div className="space-y-1">
                      <Label className="text-[10px] text-muted-foreground">Options (one per line)</Label>
                      <Textarea
                        aria-label={`${col.label} choices`}
                        value={(col.options || []).join('\n')}
                        onChange={e => updateTableColumn(i, { options: e.target.value.split('\n').filter(Boolean) })}
                        rows={2}
                        className="text-xs"
                      />
                    </div>
                  )}

                  {col.type === 'text' && (
                    <>
                      <div className="grid grid-cols-2 gap-1">
                        <div className="space-y-0.5">
                          <Label className="text-[10px] text-muted-foreground">Min Length</Label>
                          <Input type="number" className="h-7 text-xs" value={cv.minLength ?? ''} onChange={e => updateColValidation({ minLength: e.target.value ? Number(e.target.value) : undefined })} />
                        </div>
                        <div className="space-y-0.5">
                          <Label className="text-[10px] text-muted-foreground">Max Length</Label>
                          <Input type="number" className="h-7 text-xs" value={cv.maxLength ?? ''} onChange={e => updateColValidation({ maxLength: e.target.value ? Number(e.target.value) : undefined })} />
                        </div>
                      </div>
                      <div className="space-y-0.5">
                        <Label className="text-[10px] text-muted-foreground">Accepts</Label>
                        <Select
                          value={preset}
                          onValueChange={(v) => {
                            if (v === 'any') updateColValidation({ pattern: undefined, patternMessage: undefined });
                            else if (v === 'custom') updateColValidation({ pattern: cv.pattern || '', patternMessage: cv.patternMessage });
                            else { const p = PRESETS[v]; updateColValidation({ pattern: p.pattern, patternMessage: p.msg }); }
                          }}
                        >
                          <SelectTrigger className="h-7 text-xs"><SelectValue /></SelectTrigger>
                          <SelectContent>
                            <SelectItem value="any">Any characters</SelectItem>
                            <SelectItem value="numeric">Only numbers</SelectItem>
                            <SelectItem value="decimal">Only decimal numbers</SelectItem>
                            <SelectItem value="alpha">Only letters</SelectItem>
                            <SelectItem value="alphanumeric">Letters & numbers</SelectItem>
                            <SelectItem value="no_special">No special characters</SelectItem>
                            <SelectItem value="custom">Custom pattern (regex)</SelectItem>
                          </SelectContent>
                        </Select>
                      </div>
                      {preset === 'custom' && (
                        <div className="grid grid-cols-2 gap-1">
                          <Input className="h-7 text-xs font-mono" value={cv.pattern || ''} onChange={e => updateColValidation({ pattern: e.target.value || undefined })} placeholder="Regex" />
                          <Input className="h-7 text-xs" value={cv.patternMessage || ''} onChange={e => updateColValidation({ patternMessage: e.target.value || undefined })} placeholder="Error message" />
                        </div>
                      )}
                    </>
                  )}

                  {col.type === 'number' && (
                    <div className="grid grid-cols-2 gap-1">
                      <div className="space-y-0.5">
                        <Label className="text-[10px] text-muted-foreground">Min Value</Label>
                        <Input type="number" className="h-7 text-xs" value={cv.min ?? ''} onChange={e => updateColValidation({ min: e.target.value ? Number(e.target.value) : undefined })} />
                      </div>
                      <div className="space-y-0.5">
                        <Label className="text-[10px] text-muted-foreground">Max Value</Label>
                        <Input type="number" className="h-7 text-xs" value={cv.max ?? ''} onChange={e => updateColValidation({ max: e.target.value ? Number(e.target.value) : undefined })} />
                      </div>
                    </div>
                  )}

                  {col.type === 'file' && (
                    <div className="space-y-1">
                      <Label className="text-[10px] text-muted-foreground">Allowed File Types</Label>
                      <div className="grid grid-cols-2 gap-0.5">
                        {COMMON_FILE_TYPES.map(ft => {
                          const cur = cv.allowedTypes || [];
                          return (
                            <label key={ft.value} className="flex items-center gap-1.5 text-[11px] cursor-pointer">
                              <Checkbox
                                checked={cur.includes(ft.value)}
                                onCheckedChange={val => {
                                  const updated = val ? [...cur, ft.value] : cur.filter(t => t !== ft.value);
                                  updateColValidation({ allowedTypes: updated });
                                }}
                              />
                              {ft.label}
                            </label>
                          );
                        })}
                      </div>
                      <div className="grid grid-cols-2 gap-1">
                        <div className="space-y-0.5">
                          <Label className="text-[10px] text-muted-foreground">Min (KB)</Label>
                          <Input type="number" className="h-7 text-xs" value={cv.minSizeKB ?? ''} onChange={e => updateColValidation({ minSizeKB: e.target.value ? Number(e.target.value) : undefined })} />
                        </div>
                        <div className="space-y-0.5">
                          <Label className="text-[10px] text-muted-foreground">Max (MB)</Label>
                          <Input type="number" className="h-7 text-xs" value={cv.maxSizeMB ?? ''} onChange={e => updateColValidation({ maxSizeMB: e.target.value ? Number(e.target.value) : undefined })} />
                        </div>
                      </div>
                    </div>
                  )}
                </div>
              );
            })}
            <Button data-rbac="form_management.edit" variant="outline" size="sm" className="w-full text-xs" onClick={addTableColumn}>
              <Plus className="h-3 w-3 mr-1" /> Add Column
            </Button>
          </div>
        )}


        {/* Calculated expression */}
        {isCalculated && (
          <div className="space-y-1.5">
            <Label className="text-xs">Expression</Label>
            <Input
              value={f.calculatedExpression || ''}
              onChange={e => onUpdateField(f.id, { calculatedExpression: e.target.value })}
              className="h-8 text-xs font-mono"
              placeholder="{field_a} + {field_b}"
            />
            <p className="text-[10px] text-muted-foreground">Use {'{field_name}'} to reference other fields</p>
          </div>
        )}

        {/* Placeholder, Default, Help */}
        {!isParagraph && !isTable && (
          <>
            <div className="space-y-1.5">
              <Label className="text-xs">Placeholder</Label>
              <Input value={f.placeholder || ''} onChange={e => onUpdateField(f.id, { placeholder: e.target.value })} className="h-8 text-sm" />
            </div>
            <div className="space-y-1.5">
              <Label className="text-xs">Default Value</Label>
              <Input value={f.defaultValue || ''} onChange={e => onUpdateField(f.id, { defaultValue: e.target.value })} className="h-8 text-sm" />
            </div>
            <div className="space-y-1.5">
              <Label className="text-xs">Help Text</Label>
              <Input value={f.helpText || ''} onChange={e => onUpdateField(f.id, { helpText: e.target.value })} className="h-8 text-sm" placeholder="Guidance for the user" />
            </div>
          </>
        )}

        {/* Required */}
        {!isParagraph && !isFile && (
          <div className="flex items-center justify-between">
            <Label className="text-xs">Required</Label>
            <Switch checked={f.required} onCheckedChange={val => onUpdateField(f.id, { required: val })} />
          </div>
        )}

        <Separator />

        {/* Validation Rules */}
        {!isParagraph && !isTable && (
          <div className="space-y-2">
            <Label className="text-xs font-semibold">Validation</Label>
            {f.type === 'email' && (
              <div className="space-y-2 p-2 rounded border bg-muted/30">
                <Label className="text-[11px] font-semibold">Email Field Configuration</Label>
                <div className="flex items-center gap-2">
                  <Switch
                    checked={f.validation?.requireEmailVerification === true}
                    onCheckedChange={v => updateValidation({ requireEmailVerification: v || undefined })}
                  />
                  <div className="flex-1">
                    <Label className="text-xs">Email Verification Required</Label>
                    <p className="text-[10px] text-muted-foreground">
                      Yes = user must verify this address with a one-time code before submitting.
                    </p>
                  </div>
                </div>
                <div className="flex items-center gap-2">
                  <Switch
                    checked={f.validation?.uniqueEmail === true}
                    onCheckedChange={v => updateValidation({ uniqueEmail: v || undefined })}
                  />
                  <div className="flex-1">
                    <Label className="text-xs">Uniqueness Check</Label>
                    <p className="text-[10px] text-muted-foreground">
                      Yes = block the address when it already belongs to another account.
                    </p>
                  </div>
                </div>
              </div>
            )}
            {['text', 'textarea', 'email', 'phone'].includes(f.type) && (

              <>
                <div className="grid grid-cols-2 gap-2">
                  <div className="space-y-1">
                    <Label className="text-[10px] text-muted-foreground">Min Length</Label>
                    <Input type="number" className="h-7 text-xs" value={f.validation?.minLength ?? ''} onChange={e => updateValidation({ minLength: e.target.value ? Number(e.target.value) : undefined })} />
                  </div>
                  <div className="space-y-1">
                    <Label className="text-[10px] text-muted-foreground">Max Length</Label>
                    <Input type="number" className="h-7 text-xs" value={f.validation?.maxLength ?? ''} onChange={e => updateValidation({ maxLength: e.target.value ? Number(e.target.value) : undefined })} />
                  </div>
                </div>
                {['text', 'textarea'].includes(f.type) && (() => {
                  const PRESETS: Record<string, { pattern?: string; msg?: string }> = {
                    any: {},
                    numeric: { pattern: '^[0-9]+$', msg: 'Only numbers are allowed' },
                    alpha: { pattern: '^[A-Za-z\\s]+$', msg: 'Only letters are allowed' },
                    alphanumeric: { pattern: '^[A-Za-z0-9\\s]+$', msg: 'Only letters and numbers are allowed' },
                    decimal: { pattern: '^-?\\d+(\\.\\d+)?$', msg: 'Only decimal numbers are allowed' },
                    no_special: { pattern: '^[A-Za-z0-9_\\-\\s]+$', msg: 'Special characters are not allowed' },
                  };
                  const current = f.validation?.pattern;
                  const preset =
                    !current ? 'any' :
                    current === PRESETS.numeric.pattern ? 'numeric' :
                    current === PRESETS.alpha.pattern ? 'alpha' :
                    current === PRESETS.alphanumeric.pattern ? 'alphanumeric' :
                    current === PRESETS.decimal.pattern ? 'decimal' :
                    current === PRESETS.no_special.pattern ? 'no_special' :
                    'custom';
                  return (
                    <>
                      <div className="space-y-1">
                        <Label className="text-[10px] text-muted-foreground">Accepts</Label>
                        <Select
                          value={preset}
                          onValueChange={(v) => {
                            if (v === 'any') {
                              updateValidation({ pattern: undefined, patternMessage: undefined });
                            } else if (v === 'custom') {
                              updateValidation({ pattern: f.validation?.pattern || '', patternMessage: f.validation?.patternMessage });
                            } else {
                              const p = PRESETS[v];
                              updateValidation({ pattern: p.pattern, patternMessage: p.msg });
                            }
                          }}
                        >
                          <SelectTrigger className="h-7 text-xs"><SelectValue /></SelectTrigger>
                          <SelectContent>
                            <SelectItem value="any">Any characters</SelectItem>
                            <SelectItem value="numeric">Only numbers</SelectItem>
                            <SelectItem value="decimal">Only decimal numbers</SelectItem>
                            <SelectItem value="alpha">Only letters</SelectItem>
                            <SelectItem value="alphanumeric">Letters & numbers</SelectItem>
                            <SelectItem value="no_special">No special characters</SelectItem>
                            <SelectItem value="custom">Custom pattern (regex)</SelectItem>
                          </SelectContent>
                        </Select>
                      </div>
                      {preset === 'custom' && (
                        <>
                          <div className="space-y-1">
                            <Label className="text-[10px] text-muted-foreground">Regex Pattern</Label>
                            <Input className="h-7 text-xs font-mono" value={f.validation?.pattern || ''} onChange={e => updateValidation({ pattern: e.target.value || undefined })} placeholder="^[A-Z]{3}-\d+$" />
                          </div>
                          <div className="space-y-1">
                            <Label className="text-[10px] text-muted-foreground">Error Message</Label>
                            <Input className="h-7 text-xs" value={f.validation?.patternMessage || ''} onChange={e => updateValidation({ patternMessage: e.target.value || undefined })} placeholder="Invalid format" />
                          </div>
                        </>
                      )}
                    </>
                  );
                })()}
              </>
            )}
            {['number', 'decimal'].includes(f.type) && (
              <div className="grid grid-cols-2 gap-2">
                <div className="space-y-1">
                  <Label className="text-[10px] text-muted-foreground">Min Value</Label>
                  <Input type="number" className="h-7 text-xs" value={f.validation?.min ?? ''} onChange={e => updateValidation({ min: e.target.value ? Number(e.target.value) : undefined })} />
                </div>
                <div className="space-y-1">
                  <Label className="text-[10px] text-muted-foreground">Max Value</Label>
                  <Input type="number" className="h-7 text-xs" value={f.validation?.max ?? ''} onChange={e => updateValidation({ max: e.target.value ? Number(e.target.value) : undefined })} />
                </div>
                <div className="col-span-2 flex items-center justify-between">
                  <Label className="text-[10px] text-muted-foreground">Allow negative values</Label>
                  <Switch checked={allowsNegativeNumber(f)} onCheckedChange={val => updateValidation({ allowNegative: val })} />
                </div>
              </div>
            )}
            {isFile && (
              <div className="space-y-2">
                <div className="flex items-start justify-between gap-2 rounded-md border bg-muted/30 p-2">
                  <div className="space-y-0.5">
                    <Label className="text-xs">Allow multiple files</Label>
                    <p className="text-[10px] text-muted-foreground leading-snug">
                      When on, applicants can upload many files in this field. Each file is stored with its own version history.
                    </p>
                  </div>
                  <Switch
                    checked={!!f.allowMultiple}
                    onCheckedChange={(v) => onUpdateField(f.id, { allowMultiple: v })}
                  />
                </div>
                <Label className="text-[10px] text-muted-foreground">Allowed File Types</Label>
                <div className="space-y-1">
                  {COMMON_FILE_TYPES.map(ft => {
                    const current = f.validation?.allowedTypes || [];
                    return (
                      <label key={ft.value} className="flex items-center gap-2 text-xs cursor-pointer">
                        <Checkbox
                          checked={current.includes(ft.value)}
                          onCheckedChange={val => {
                            const updated = val ? [...current, ft.value] : current.filter(t => t !== ft.value);
                            updateValidation({ allowedTypes: updated });
                          }}
                        />
                        {ft.label}
                      </label>
                    );
                  })}
                </div>
                <div className="grid grid-cols-2 gap-2">
                  <div className="space-y-1">
                    <Label className="text-[10px] text-muted-foreground">Min Size (KB)</Label>
                    <Input type="number" className="h-7 text-xs" value={f.validation?.minSizeKB ?? ''} onChange={e => updateValidation({ minSizeKB: e.target.value ? Number(e.target.value) : undefined })} />
                  </div>
                  <div className="space-y-1">
                    <Label className="text-[10px] text-muted-foreground">Max Size (MB)</Label>
                    <Input type="number" className="h-7 text-xs" value={f.validation?.maxSizeMB ?? ''} onChange={e => updateValidation({ maxSizeMB: e.target.value ? Number(e.target.value) : undefined })} />
                  </div>
                </div>
              </div>
            )}
          </div>
        )}

        <Separator />

        {/* Conditional Logic */}
        <div className="space-y-2">
          <div className="flex items-center justify-between">
            <Label className="text-xs font-semibold flex items-center gap-1">
              <Zap className="h-3 w-3" /> Conditional Logic
            </Label>
            <Button data-rbac="form_management.edit" variant="outline" size="sm" className="h-6 text-[10px]" onClick={addCondition}>
              <Plus className="h-3 w-3 mr-1" /> Add Rule
            </Button>
          </div>
          {(f.conditionalLogic || []).map((rule, idx) => (
            <div key={idx} className="space-y-1.5 p-2 rounded-lg border bg-muted/30">
              <div className="flex gap-1">
                <Select value={rule.fieldId} onValueChange={v => updateCondition(idx, { fieldId: v })}>
                  <SelectTrigger className="h-7 text-[10px] flex-1"><SelectValue placeholder="Watch field..." /></SelectTrigger>
                  <SelectContent>
                    {otherFields.map(of => (
                      <SelectItem key={of.id} value={of.id} className="text-xs">{of.label}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                <Button variant="ghost" size="icon" className="h-7 w-7 text-destructive" onClick={() => removeCondition(idx)}>
                  <X className="h-3 w-3" />
                </Button>
              </div>
              <div className="flex gap-1">
                <Select value={rule.operator} onValueChange={(v: any) => updateCondition(idx, { operator: v })}>
                  <SelectTrigger className="h-7 text-[10px] flex-1"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="equals">Equals</SelectItem>
                    <SelectItem value="not_equals">Not Equals</SelectItem>
                    <SelectItem value="contains">Contains</SelectItem>
                    <SelectItem value="is_empty">Is Empty</SelectItem>
                    <SelectItem value="is_not_empty">Not Empty</SelectItem>
                  </SelectContent>
                </Select>
                {!['is_empty', 'is_not_empty'].includes(rule.operator) && (
                  <Input value={rule.value || ''} onChange={e => updateCondition(idx, { value: e.target.value })} className="h-7 text-[10px] flex-1" placeholder="Value..." />
                )}
              </div>
              <Select value={rule.action} onValueChange={(v: any) => updateCondition(idx, { action: v })}>
                <SelectTrigger className="h-7 text-[10px]"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="show">Show this field</SelectItem>
                  <SelectItem value="hide">Hide this field</SelectItem>
                  <SelectItem value="require">Make required</SelectItem>
                  <SelectItem value="unrequire">Make optional</SelectItem>
                </SelectContent>
              </Select>
            </div>
          ))}
        </div>

        {onDeleteField && (
          <>
            <Separator className="my-4" />
            <Button data-rbac="form_management.edit" variant="destructive" size="sm" className="w-full" onClick={onDeleteField}>
              <Trash2 className="h-4 w-4 mr-2" />
              Remove Field
            </Button>
          </>
        )}
      </CardContent>
    </Card>
  );
}
