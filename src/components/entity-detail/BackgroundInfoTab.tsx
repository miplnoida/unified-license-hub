import { useState, useEffect } from 'react';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Separator } from '@/components/ui/separator';
import { Badge } from '@/components/ui/badge';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { Building2, MapPin, Save, Loader2, CheckCircle2, XCircle, User, FileText, Paperclip, ShieldCheck } from 'lucide-react';
import { AttachmentDisplay, isAttachmentValue, normalizeAttachments } from '@/components/registration/AttachmentDisplay';
import { useInternalUsers } from '@/hooks/useInternalUsers';
import { EmployeeCombobox } from '@/components/entity-detail/EmployeeCombobox';
import { registrationAddressDisplay } from '@/lib/registrationAddressDisplay';

interface BackgroundInfoTabProps {
  entity: any;
  sectors: Record<string, string>;
  subSectors: Record<string, string>;
  categories: Record<string, string>;
  onUpdate: () => void;
  onDirtyChange: (dirty: boolean) => void;
}

const normalizeKey = (value: string) =>
  value
    .replace(/([a-z])([A-Z])/g, '$1_$2')
    .replace(/[\s-]+/g, '_')
    .toLowerCase();

const normalizeText = (value: unknown) => String(value ?? '').trim().toLowerCase();

const humanizeKey = (value: string) =>
  value
    .replace(/([a-z])([A-Z])/g, '$1 $2')
    .replace(/[_-]+/g, ' ')
    .replace(/\b\w/g, char => char.toUpperCase());

const isEmptyValue = (value: any): boolean => {
  if (value === null || value === undefined) return true;
  if (typeof value === 'string') return value.trim() === '';
  if (Array.isArray(value)) return value.length === 0 || value.every(isEmptyValue);
  if (typeof value === 'object') {
    const objectValues = Object.values(value);
    return objectValues.length === 0 || objectValues.every(isEmptyValue);
  }
  return false;
};

const pickFirstValue = (...values: any[]) => {
  for (const value of values) {
    if (!isEmptyValue(value)) return value;
  }
  return null;
};

const getRecordValue = (record: Record<string, unknown> | null | undefined, keys: string[]) => {
  if (!record) return null;
  const normalizedEntries = new Map(
    Object.entries(record).map(([key, value]) => [normalizeKey(key), value])
  );

  for (const key of keys) {
    const value = normalizedEntries.get(normalizeKey(key));
    if (!isEmptyValue(value)) return value;
  }

  return null;
};

const buildAddressFromDynamicFields = (record: Record<string, unknown> | null | undefined, prefix: 'mailing' | 'physical') => {
  if (!record) return null;

  const directAddress = getRecordValue(record, [
    `${prefix}_address`,
    `${prefix}Address`,
    `${prefix}_location`,
  ]);

  if (!isEmptyValue(directAddress)) return directAddress;

  const address = {
    street: getRecordValue(record, [`${prefix}_street`, `${prefix}_address_line_1`, `${prefix}_line_1`, `${prefix}_line1`, `${prefix}_address1`]),
    address_line_2: getRecordValue(record, [`${prefix}_address_line_2`, `${prefix}_line_2`, `${prefix}_line2`, `${prefix}_address2`]),
    city: getRecordValue(record, [`${prefix}_city`, `${prefix}_town`, `${prefix}_district`]),
    state: getRecordValue(record, [`${prefix}_state`, `${prefix}_province`, `${prefix}_county`]),
    postal_code: getRecordValue(record, [`${prefix}_postal_code`, `${prefix}_postcode`, `${prefix}_zip`, `${prefix}_zip_code`]),
    country: getRecordValue(record, [`${prefix}_country`]),
  };

  return Object.values(address).some((value) => !isEmptyValue(value)) ? address : null;
};

const ADDRESS_KEY_ORDER = [
  'street',
  'address_line_1',
  'address_line1',
  'line1',
  'address1',
  'address',
  'street_address',
  'address_line_2',
  'address_line2',
  'line2',
  'address2',
  'city',
  'town',
  'district',
  'state',
  'parish',
  'province',
  'county',
  'postal_code',
  'postcode',
  'zip',
  'zip_code',
  'country',
];

const FIXED_DYNAMIC_KEYS = new Set([
  'registration_reference',
  'registration_number',
  'email',
  'username',
  'first_name',
  'last_name',
  'applicant_name',
  'applicant_name_alt',
  'telephone',
  'mailing_address',
  'physical_address',
  'same_as_mailing',
  'email_verified',
  'terms_accepted',
  'status',
  'created_at',
  'updated_at',
  'sector',
  'sub_sector',
  'category',
  'sector_id',
  'sub_sector_id',
  'category_id',
  'documents_metadata',
]);

const SENSITIVE_DYNAMIC_KEYS = new Set([
  'password',
  'confirm_password',
  'password_confirmation',
  'confirm_password_value',
  'otp',
  'otp_code',
  'otp_token',
  'otp_verified',
  'pin',
  'secret',
  'captcha',
  'captcha_token',
  'recaptcha',
  'recaptcha_token',
  'hcaptcha',
  'token',
  'access_token',
  'refresh_token',
  'csrf',
  'csrf_token',
  'verification_token',
  'verification_code',
  'session_id',
  'ip_address',
  'user_agent',
]);

const isUuid = (value: string) =>
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value.trim());

const isTechnicalKey = (normalized: string) => {
  if (normalized === 'id' || normalized.endsWith('_id') || normalized.endsWith('_uuid')) return true;
  if (normalized.includes('password')) return true;
  if (normalized.includes('captcha')) return true;
  if (normalized.includes('token')) return true;
  if (normalized.includes('otp')) return true;
  if (normalized.endsWith('_at') || normalized === 'created_at' || normalized === 'updated_at') return true;
  if (['storage_path', 'bucket', 'bucket_name', 'mime_type', 'size', 'size_bytes', 'file_size', 'checksum', 'hash', 'etag'].includes(normalized)) return true;
  return false;
};

const formatDateTime = (value: unknown): string => {
  if (!value) return 'Not provided';
  const date = new Date(String(value));
  if (Number.isNaN(date.getTime())) return String(value);
  return date.toLocaleString();
};

const formatAddress = (value: any, lookup?: Record<string, string>): string => {
  if (value === null || value === undefined) return '';
  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (lookup && isUuid(trimmed) && lookup[trimmed]) return lookup[trimmed];
    return trimmed;
  }
  if (Array.isArray(value)) {
    return value.map(v => formatAddress(v, lookup)).filter(Boolean).join(', ');
  }
  if (typeof value !== 'object') return String(value);

  const entries = Object.entries(registrationAddressDisplay(value as Record<string, unknown>));
  if (entries.length === 0) return '';

  const normalizedEntries = new Map(entries.map(([key, entryValue]) => [normalizeKey(key), entryValue]));
  const usedKeys = new Set<string>();
  const resolvePart = (entryValue: unknown): string => {
    if (typeof entryValue === 'string') {
      const trimmed = entryValue.trim();
      if (lookup && isUuid(trimmed) && lookup[trimmed]) return lookup[trimmed];
      return trimmed;
    }
    if (entryValue && typeof entryValue === 'object') return formatAddress(entryValue, lookup);
    return String(entryValue);
  };

  const orderedParts = ADDRESS_KEY_ORDER
    .map((key) => {
      const entryValue = normalizedEntries.get(key);
      if (isEmptyValue(entryValue)) return null;
      usedKeys.add(key);
      return resolvePart(entryValue);
    })
    .filter(Boolean) as string[];

  const extraParts = entries
    .filter(([key, entryValue]) => !usedKeys.has(normalizeKey(key)) && !isEmptyValue(entryValue))
    .map(([key, entryValue]) => `${humanizeKey(key)}: ${resolvePart(entryValue)}`);

  return [...orderedParts, ...extraParts].join(', ');
};

const renderValue = (value: any, lookup?: Record<string, string>): string => {
  if (value === null || value === undefined || value === '') return '—';
  if (typeof value === 'boolean') return value ? 'Yes' : 'No';
  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (lookup && isUuid(trimmed) && lookup[trimmed]) return lookup[trimmed];
    return value;
  }
  if (Array.isArray(value)) return value.length ? value.map(v => renderValue(v, lookup)).join(', ') : '—';
  if (typeof value === 'object') {
    const address = formatAddress(value, lookup);
    if (address) return address;
    const objectEntries = Object.entries(value as Record<string, unknown>)
      .filter(([, entryValue]) => !isEmptyValue(entryValue))
      .map(([key, entryValue]) => `${humanizeKey(key)}: ${renderValue(entryValue, lookup)}`);
    return objectEntries.length ? objectEntries.join(', ') : '—';
  }
  return String(value);
};

const scoreApplicationMatch = (applicationData: any, entity: any) => {
  if (!applicationData || typeof applicationData !== 'object') return 0;

  const entityName = normalizeText(entity?.name);
  const candidateNames = [applicationData?.entity_name, applicationData?.applicant_name].map(normalizeText);

  let score = 0;
  if (entityName && candidateNames.some(name => name && name === entityName)) score += 8;
  if (entity?.sector_id && applicationData?.sector_id === entity.sector_id) score += 2;
  if (entity?.sub_sector_id && applicationData?.sub_sector_id === entity.sub_sector_id) score += 3;
  if (entity?.category_id && applicationData?.category_id === entity.category_id) score += 4;

  return score;
};

const resolveMappedValue = (id: string | null | undefined, options: Record<string, string>) => {
  if (!id) return 'Not provided';
  return options[id] || id;
};

export default function BackgroundInfoTab({ entity, sectors, subSectors, categories, onUpdate, onDirtyChange }: BackgroundInfoTabProps) {
  const [form, setForm] = useState({
    name: entity.name || '',
    status: entity.status || 'active',
    sector_id: entity.sector_id || '',
    sub_sector_id: entity.sub_sector_id || '',
    category_id: entity.category_id || '',
    lead_regulator_id: entity.lead_regulator_id || '',
    regulator_officer_id: entity.regulator_officer_id || '',
    alternate_regulator_id: entity.alternate_regulator_id || '',
  });
  const legacyRegulatorIds = [
    entity.lead_regulator_id,
    entity.regulator_officer_id,
    entity.alternate_regulator_id,
  ].filter((v): v is string => typeof v === 'string' && !!v);
  const { data: internalUsers = [] } = useInternalUsers(undefined, {
    alwaysIncludeIds: legacyRegulatorIds,
  });
  const [saving, setSaving] = useState(false);
  const [nameStatus, setNameStatus] = useState<'idle' | 'checking' | 'available' | 'taken'>('idle');
  const [registration, setRegistration] = useState<any>(null);
  const [applicant, setApplicant] = useState<any>(null);
  const [appData, setAppData] = useState<any>(null);
  const [regLoading, setRegLoading] = useState(true);
  const [idLookup, setIdLookup] = useState<Record<string, string>>({});

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const [countriesRes, statesRes, mdRes] = await Promise.all([
          supabase.from('countries' as any).select('id,name'),
          supabase.from('states' as any).select('id,name'),
          supabase.from('master_data_items' as any).select('id,name'),
        ]);
        if (cancelled) return;
        const map: Record<string, string> = {};
        for (const row of (countriesRes.data || []) as any[]) if (row?.id && row?.name) map[String(row.id)] = String(row.name);
        for (const row of (statesRes.data || []) as any[]) if (row?.id && row?.name) map[String(row.id)] = String(row.name);
        for (const row of (mdRes.data || []) as any[]) if (row?.id && row?.name) map[String(row.id)] = String(row.name);
        setIdLookup(map);
      } catch (e) {
        console.warn('[BackgroundInfoTab] lookup fetch failed', e);
      }
    })();
    return () => { cancelled = true; };
  }, []);

  useEffect(() => {
    let cancelled = false;

    const load = async () => {
      setRegLoading(true);
      setRegistration(null);
      setApplicant(null);
      setAppData(null);

      try {
        const { data, error } = await supabase.functions.invoke('get-licensee-registration', {
          body: {
            entity_id: entity?.id || null,
            license_id: entity?.license_id || null,
            name: entity?.name || '',
            sector_id: entity?.sector_id || null,
            sub_sector_id: entity?.sub_sector_id || null,
            category_id: entity?.category_id || null,
          },
        });

        if (error) throw error;
        if (data?.error) throw new Error(data.error);

        if (cancelled) return;
        setApplicant(data?.applicant || null);
        setAppData(data?.application?.data && typeof data.application.data === 'object' ? data.application.data : null);
        setRegistration(data?.registration || null);

        // Replace the stored licensees.name (which may contain a
        // sector-subsector-category slug) with the resolved applicant/entity
        // name from the registration so the editable field shows the right value.
        const regRow = data?.registration || {};
        const adRow = (data?.application?.data && typeof data.application.data === 'object') ? data.application.data : {};
        const apRow = data?.applicant || {};
        const resolvedName = String(
          regRow.applicant_name ||
          adRow.applicant_name ||
          adRow.entity_name ||
          apRow.entity_name ||
          apRow.full_name ||
          ''
        ).trim();
        if (resolvedName) {
          setForm(prev => (prev.name === resolvedName ? prev : { ...prev, name: resolvedName }));
        }

      } catch (error: any) {
        console.error('[BackgroundInfoTab] Failed to load registration details:', error);
      } finally {
        if (!cancelled) setRegLoading(false);
      }
    };

    load();
    return () => {
      cancelled = true;
    };
  }, [entity?.id, entity?.license_id, entity?.name, entity?.sector_id, entity?.sub_sector_id, entity?.category_id]);

  const handleChange = (key: string, value: string) => {
    setForm(prev => ({ ...prev, [key]: value }));
    onDirtyChange(true);
    if (key === 'name') setNameStatus('idle');
  };

  const checkNameUnique = async () => {
    const trimmed = form.name.trim();
    if (!trimmed || trimmed.toLowerCase() === (entity.name || '').toLowerCase()) {
      setNameStatus('idle');
      return;
    }
    setNameStatus('checking');
    const { data, error } = await supabase
      .from('licensees')
      .select('id')
      .ilike('name', trimmed)
      .neq('id', entity.id)
      .limit(1);
    if (error) {
      setNameStatus('idle');
      return;
    }
    setNameStatus(data && data.length > 0 ? 'taken' : 'available');
  };

  const handleSave = async () => {
    if (nameStatus === 'taken') {
      toast.error('Entity name already exists');
      return;
    }
    const regs = [form.lead_regulator_id, form.regulator_officer_id, form.alternate_regulator_id]
      .map(v => (v && v !== 'none' ? v : null))
      .filter(Boolean) as string[];
    if (new Set(regs).size !== regs.length) {
      toast.error('The same employee cannot be assigned to more than one regulator role.');
      return;
    }
    setSaving(true);
    const { error } = await supabase.from('licensees').update({
      name: form.name,
      status: form.status,
      sector_id: form.sector_id || null,
      sub_sector_id: form.sub_sector_id || null,
      category_id: form.category_id || null,
      lead_regulator_id: form.lead_regulator_id && form.lead_regulator_id !== 'none' ? form.lead_regulator_id : null,
      regulator_officer_id: form.regulator_officer_id && form.regulator_officer_id !== 'none' ? form.regulator_officer_id : null,
      alternate_regulator_id: form.alternate_regulator_id && form.alternate_regulator_id !== 'none' ? form.alternate_regulator_id : null,
    } as any).eq('id', entity.id);

    if (error) {
      toast.error('Failed to save: ' + error.message);
    } else {
      toast.success('Entity information updated');
      onDirtyChange(false);
      onUpdate();
    }
    setSaving(false);
  };

  const employeeOptions = internalUsers.map(u => ({
    id: u.id,
    label: u.full_name || u.email || u.id,
    sublabel: u.full_name && u.email ? u.email : null,
    inactive: !u.is_active,
  }));
  const employeeName = (id?: string | null) => {
    if (!id) return '—';
    const found = internalUsers.find(u => u.id === id);
    const label = found?.full_name || found?.email || id;
    return found && !found.is_active ? `${label} (Inactive)` : label;
  };
  const renderRegulatorSelect = (key: 'lead_regulator_id' | 'regulator_officer_id' | 'alternate_regulator_id') => {
    const otherSelected = new Set(
      (['lead_regulator_id', 'regulator_officer_id', 'alternate_regulator_id'] as const)
        .filter(k => k !== key)
        .map(k => form[k])
        .filter((v): v is string => !!v && v !== 'none')
    );
    // Prevent re-selecting inactive employees (legacy assignees stay visible
    // as the current label, but cannot be picked for a different slot).
    const currentValue = form[key] && form[key] !== 'none' ? form[key] : null;
    const inactiveNotCurrent = new Set(
      employeeOptions.filter(o => o.inactive && o.id !== currentValue).map(o => o.id),
    );
    const disabledIds = new Set<string>([...otherSelected, ...inactiveNotCurrent]);
    return (
      <EmployeeCombobox
        testId={`regulator-${key}`}
        value={currentValue}
        options={employeeOptions}
        disabledIds={disabledIds}
        onChange={(id) => handleChange(key, id || 'none')}
      />
    );
  };

  const sectorList = Object.entries(sectors).sort((a, b) => a[1].localeCompare(b[1]));
  const subSectorList = Object.entries(subSectors).sort((a, b) => a[1].localeCompare(b[1]));
  const categoryList = Object.entries(categories).sort((a, b) => a[1].localeCompare(b[1]));

  const reg = registration || null;
  const ap = applicant || {};
  const ad = appData || {};
  const entitySpecificData = reg?.entity_specific_data && typeof reg.entity_specific_data === 'object'
    ? reg.entity_specific_data as Record<string, unknown>
    : null;
  const hasRegistration = Boolean(reg?.id);

  const showVal = (value: any) => {
    const rendered = renderValue(value, idLookup);
    return rendered && rendered !== '—' ? rendered : 'Not provided';
  };

  const resolvedSectorId = reg?.sector_id || ad?.sector_id || entity?.sector_id;
  const resolvedSubSectorId = reg?.sub_sector_id || ad?.sub_sector_id || entity?.sub_sector_id;
  const resolvedCategoryId = reg?.category_id || ad?.category_id || entity?.category_id;
  const mailingAddressValue = pickFirstValue(
    reg?.mailing_address,
    buildAddressFromDynamicFields(entitySpecificData, 'mailing')
  );
  const physicalAddressValue = pickFirstValue(
    reg?.physical_address,
    buildAddressFromDynamicFields(entitySpecificData, 'physical'),
    reg?.same_as_mailing ? mailingAddressValue : null
  );

  const detailRows: Array<{ label: string; value: string }> = hasRegistration
    ? [
        { label: 'Registration Number', value: showVal(pickFirstValue(reg.registration_number, getRecordValue(entitySpecificData, ['registration_number']))) },
        { label: 'Applicant / Entity Name', value: showVal(pickFirstValue(reg.applicant_name, getRecordValue(entitySpecificData, ['applicant_name']), ad.applicant_name, ad.entity_name, ap.entity_name)) },
        { label: 'Alternate Name', value: showVal(pickFirstValue(reg.applicant_name_alt, getRecordValue(entitySpecificData, ['applicant_name_alt']))) },
        { label: 'First Name', value: showVal(pickFirstValue(reg.first_name, getRecordValue(entitySpecificData, ['first_name']))) },
        { label: 'Last Name', value: showVal(pickFirstValue(reg.last_name, getRecordValue(entitySpecificData, ['last_name']))) },
        { label: 'Username', value: showVal(pickFirstValue(reg.username, getRecordValue(entitySpecificData, ['username']))) },
        { label: 'Email', value: showVal(pickFirstValue(reg.email, getRecordValue(entitySpecificData, ['email']), ap.email, ad.email)) },
        { label: 'Telephone', value: showVal(pickFirstValue(reg.telephone, getRecordValue(entitySpecificData, ['telephone', 'phone']), ap.phone)) },
        { label: 'Mailing Address', value: showVal(mailingAddressValue) },
        { label: 'Physical Address', value: showVal(physicalAddressValue) },
      ].filter(row => row.value && row.value !== 'Not provided')
    : [];

  const entitySpecific: Array<[string, any]> = hasRegistration && reg?.entity_specific_data && typeof reg.entity_specific_data === 'object'
    ? Object.entries(reg.entity_specific_data as Record<string, unknown>).filter(([key, value]) => {
        const normalized = normalizeKey(key);
        if (FIXED_DYNAMIC_KEYS.has(normalized)) return false;
        if (SENSITIVE_DYNAMIC_KEYS.has(normalized)) return false;
        if (isTechnicalKey(normalized)) return false;
        if (isEmptyValue(value)) return false;
        if (typeof value === 'string' && isUuid(value) && !idLookup[value.trim()]) return false;
        return true;
      })
    : [];

  const documents: any[] = hasRegistration && Array.isArray(reg?.documents_metadata)
    ? reg.documents_metadata
    : [];

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-lg">
              <Building2 className="h-5 w-5 text-primary" />
              Entity Information
            </CardTitle>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="space-y-2">
              <Label htmlFor="name">Entity Name *</Label>
              <div className="relative">
                <Input
                  id="name"
                  value={form.name}
                  onChange={e => handleChange('name', e.target.value)}
                  onBlur={checkNameUnique}
                  className={nameStatus === 'taken' ? 'border-destructive pr-10' : 'pr-10'}
                />
                <div className="absolute right-3 top-1/2 -translate-y-1/2">
                  {nameStatus === 'checking' && <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />}
                  {nameStatus === 'available' && <CheckCircle2 className="h-4 w-4 text-primary" />}
                  {nameStatus === 'taken' && <XCircle className="h-4 w-4 text-destructive" />}
                </div>
              </div>
              {nameStatus === 'taken' && (
                <p className="text-sm text-destructive">An entity with this name already exists</p>
              )}
            </div>
            <div className="space-y-2">
              <Label htmlFor="status">Status</Label>
              <Select value={form.status} onValueChange={v => handleChange('status', v)}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="active">Active</SelectItem>
                  <SelectItem value="inactive">Inactive</SelectItem>
                  <SelectItem value="suspended">Suspended</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <Separator />
            <div className="space-y-2">
              <Label>Sector</Label>
              <Select value={form.sector_id} onValueChange={v => handleChange('sector_id', v)}>
                <SelectTrigger><SelectValue placeholder="Select sector" /></SelectTrigger>
                <SelectContent>
                  {sectorList.map(([id, name]) => <SelectItem key={id} value={id}>{name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label>Sub-Sector</Label>
              <Select value={form.sub_sector_id} onValueChange={v => handleChange('sub_sector_id', v)}>
                <SelectTrigger><SelectValue placeholder="Select sub-sector" /></SelectTrigger>
                <SelectContent>
                  {subSectorList.map(([id, name]) => <SelectItem key={id} value={id}>{name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label>Category</Label>
              <Select value={form.category_id} onValueChange={v => handleChange('category_id', v)}>
                <SelectTrigger><SelectValue placeholder="Select category" /></SelectTrigger>
                <SelectContent>
                  {categoryList.map(([id, name]) => <SelectItem key={id} value={id}>{name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-lg">
              <MapPin className="h-5 w-5 text-primary" />
              Registration Summary
            </CardTitle>
          </CardHeader>
          <CardContent className="space-y-3">
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Entity ID</span>
              <span className="font-mono text-sm">{entity.id?.slice(0, 8)}...</span>
            </div>
            <Separator />
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Created</span>
              <span className="text-sm">{new Date(entity.created_at).toLocaleDateString()}</span>
            </div>
            <Separator />
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Last Updated</span>
              <span className="text-sm">{new Date(entity.updated_at).toLocaleDateString()}</span>
            </div>
            <Separator />
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Status</span>
              <Badge variant="outline" className={`capitalize ${entity.status === 'active' ? 'bg-emerald-500/10 text-emerald-700 border-emerald-200' : 'bg-muted text-muted-foreground'}`}>
                {entity.status}
              </Badge>
            </div>
            <Separator />
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Sector</span>
              <span className="text-sm">{entity.sector_id ? sectors[entity.sector_id] || '—' : '—'}</span>
            </div>
            <Separator />
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Sub-Sector</span>
              <span className="text-sm">{entity.sub_sector_id ? subSectors[entity.sub_sector_id] || '—' : '—'}</span>
            </div>
            <Separator />
            <div className="flex items-center justify-between py-2">
              <span className="text-sm text-muted-foreground">Category</span>
              <span className="text-sm">{entity.category_id ? categories[entity.category_id] || '—' : '—'}</span>
            </div>
          </CardContent>
        </Card>
      </div>

      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2 text-lg">
            <ShieldCheck className="h-5 w-5 text-primary" />
            Regulatory Oversight
          </CardTitle>
        </CardHeader>
        <CardContent className="space-y-4">
          <p className="text-xs text-muted-foreground">
            Assign internal employees responsible for supervising this entity. Assignments control who can view submitted returns for this entity. All three fields are optional and the same employee cannot be assigned to more than one role.
          </p>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div className="space-y-2">
              <Label>Lead Regulator</Label>
              {renderRegulatorSelect('lead_regulator_id')}
              <p className="text-xs text-muted-foreground">Current: {employeeName(entity.lead_regulator_id)}</p>
            </div>
            <div className="space-y-2">
              <Label>Regulator</Label>
              {renderRegulatorSelect('regulator_officer_id')}
              <p className="text-xs text-muted-foreground">Current: {employeeName(entity.regulator_officer_id)}</p>
            </div>
            <div className="space-y-2">
              <Label>Alternate Regulator</Label>
              {renderRegulatorSelect('alternate_regulator_id')}
              <p className="text-xs text-muted-foreground">Current: {employeeName(entity.alternate_regulator_id)}</p>
            </div>
          </div>
        </CardContent>
      </Card>


      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2 text-lg">
            <User className="h-5 w-5 text-primary" />
            Registration Details
          </CardTitle>
        </CardHeader>
        <CardContent>
          {regLoading ? (
            <div className="flex items-center justify-center py-8">
              <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" />
            </div>
          ) : !hasRegistration ? (
            <p className="text-sm text-muted-foreground py-4">No linked registration record found for this entity.</p>
          ) : (
            <div className="space-y-6">
              <div className="grid grid-cols-1 md:grid-cols-2 gap-x-6 gap-y-3">
                {detailRows.map(row => (
                  <div key={row.label} className="flex flex-col gap-0.5 py-1.5 border-b border-border/50">
                    <span className="text-xs uppercase tracking-wide text-muted-foreground">{row.label}</span>
                    <span className="text-sm text-foreground break-words">{row.value}</span>
                  </div>
                ))}
              </div>

              {entitySpecific.length > 0 && (
                <div>
                  <h4 className="text-sm font-semibold mb-3 flex items-center gap-2">
                    <FileText className="h-4 w-4 text-primary" />
                    Entity-Specific Information
                  </h4>
                  <div className="grid grid-cols-1 md:grid-cols-2 gap-x-6 gap-y-3">
                    {entitySpecific.map(([key, value]) => (
                      <div key={key} className="flex flex-col gap-1 py-1.5 border-b border-border/50">
                        <span className="text-xs uppercase tracking-wide text-muted-foreground">{humanizeKey(key)}</span>
                        {isAttachmentValue(value) ? (
                          <AttachmentDisplay value={value} />
                        ) : (
                          <span className="text-sm text-foreground break-words">{renderValue(value, idLookup)}</span>
                        )}
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {documents.length > 0 && (
                <div>
                  <h4 className="text-sm font-semibold mb-3 flex items-center gap-2">
                    <Paperclip className="h-4 w-4 text-primary" />
                    Uploaded Documents ({documents.length})
                  </h4>
                  <AttachmentDisplay value={documents} />
                </div>
              )}
            </div>
          )}
        </CardContent>
      </Card>

      <div className="flex justify-end">
        <Button data-rbac="license_management.edit" onClick={handleSave} disabled={saving}>
          {saving ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <Save className="h-4 w-4 mr-2" />}
          Save Changes
        </Button>
      </div>
    </div>
  );
}
