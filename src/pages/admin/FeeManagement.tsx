import { useState, useEffect, useCallback, useMemo } from 'react';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { MultiSelect } from '@/components/ui/multi-select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { Switch } from '@/components/ui/switch';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { FeeOperationsPanel } from '@/components/fees/FeeOperationsPanel';
import { FeeArrearsPanel } from '@/components/fees/FeeArrearsPanel';
import { supabase } from '@/integrations/supabase/client';
import { configRetire, configSave } from '@/lib/configWriter';
import { useSectors, useSubSectors, useCategories, useServices } from '@/hooks/useMasterConfig';
import { useFormTemplates, type FormTemplate } from '@/hooks/useFormTemplates';
import { useRegulator } from '@/contexts/RegulatorContext';

import { toast } from 'sonner';
import Swal from 'sweetalert2';
import { CALCULATION_TYPE_LABELS, CalculationType, FEE_RULE_TYPE_LABELS, FeeRuleType } from '@/types/platform';
import { PlusCircle, Pencil, Trash2, Loader2, Calculator, ShieldOff, Percent, DollarSign, Info } from 'lucide-react';
import { RowActionsMenu } from '@/components/common/RowActionsMenu';
import { useGovernedCurrencies } from '@/hooks/useGovernedCurrencies';
import { formatMoney } from '@/lib/money';


interface FeeConfig {
  id: string;
  regulator_id: string | null;
  sector_id: string | null;
  sub_sector_id: string | null;
  category_id: string | null;
  service_id: string | null;
  form_id: string | null;
  fee_type: string;
  name: string;
  amount: number;
  currency: string;
  is_active: boolean;
  calculation_type: CalculationType;
  calculation_expression: string | null;
  min_amount: number;
  max_amount: number | null;
  created_at: string;
}


interface FeeRule {
  id: string;
  fee_configuration_id: string;
  rule_type: FeeRuleType;
  name: string;
  description: string | null;
  condition: any;
  expression: string | null;
  discount_percent: number;
  discount_amount: number;
  priority: number;
  is_active: boolean;
  created_at: string;
}

interface FeeTypeAmountRow {
  calculationType: 'fixed' | 'percentage';
  amount: string;
  minAmount: string;
  maxAmount: string;
  error?: string;
}

async function confirmRetire(label: string): Promise<boolean> {
  const res = await Swal.fire({
    title: `Retire ${label}?`,
    text: `This ${label} will be retired and no longer used. Existing history is kept.`,
    icon: 'warning',
    showCancelButton: true,
    confirmButtonText: 'Yes, retire',
    cancelButtonText: 'Cancel',
    focusCancel: true,
  });
  return res.isConfirmed;
}

export default function FeeManagement() {
  const { activeRegulatorId } = useRegulator();
  const [fees, setFees] = useState<FeeConfig[]>([]);
  const [rules, setRules] = useState<FeeRule[]>([]);
  const [loading, setLoading] = useState(true);
  const [dialogOpen, setDialogOpen] = useState(false);
  const [ruleDialogOpen, setRuleDialogOpen] = useState(false);
  const [editing, setEditing] = useState<FeeConfig | null>(null);
  const [editingRule, setEditingRule] = useState<FeeRule | null>(null);
  const [saving, setSaving] = useState(false);
  const [activeTab, setActiveTab] = useState('configurations');
  const [legacyNote, setLegacyNote] = useState(false);

  // Fee Types master state
  const [feeTypesData, setFeeTypesData] = useState<{ id: string; name: string; code: string | null; status: string; created_at: string }[]>([]);
  const [ftDialogOpen, setFtDialogOpen] = useState(false);
  const [ftEditing, setFtEditing] = useState<{ id: string; name: string; code: string | null; status: string } | null>(null);
  const [ftName, setFtName] = useState('');
  const [ftCode, setFtCode] = useState('');
  const [ftStatus, setFtStatus] = useState('active');

  // Governed currency authority (currency master + monetary configuration)
  const governedCurrencies = useGovernedCurrencies();

  // Fee form state

  const [name, setName] = useState('');
  const [feeTypes, setFeeTypesSelected] = useState<string[]>([]);
  const [feeTypeAmounts, setFeeTypeAmounts] = useState<Record<string, FeeTypeAmountRow>>({});
  const [currency, setCurrency] = useState('');
  // The default currency is server-authoritative (configured base currency).
  useEffect(() => {
    if (!currency && governedCurrencies.baseCurrency) setCurrency(governedCurrencies.baseCurrency);
  }, [currency, governedCurrencies.baseCurrency]);

  const [sectorId, setSectorId] = useState('');
  const [subSectorId, setSubSectorId] = useState('');
  const [categoryId, setCategoryId] = useState('');
  const [serviceIds, setServiceIds] = useState<string[]>([]);
  const [formIds, setFormIds] = useState<string[]>([]);
  const [feeScope, setFeeScope] = useState<'category' | 'services' | 'form'>('category');
  const [isActive, setIsActive] = useState(true);
  const [isPaid, setIsPaid] = useState(true);


  // Rule form state
  const [ruleName, setRuleName] = useState('');
  const [ruleType, setRuleType] = useState<FeeRuleType>('calculation');
  const [ruleDescription, setRuleDescription] = useState('');
  const [ruleFeeId, setRuleFeeId] = useState('');
  const [ruleExpression, setRuleExpression] = useState('');
  const [ruleDiscountPercent, setRuleDiscountPercent] = useState('');
  const [ruleDiscountAmount, setRuleDiscountAmount] = useState('');
  const [rulePriority, setRulePriority] = useState('0');
  const [ruleConditionField, setRuleConditionField] = useState('');
  const [ruleConditionOperator, setRuleConditionOperator] = useState('gte');
  const [ruleConditionValue, setRuleConditionValue] = useState('');
  const [ruleActive, setRuleActive] = useState(true);

  const { data: sectors = [] } = useSectors(activeRegulatorId);
  const { data: subSectors = [] } = useSubSectors(activeRegulatorId);
  const { data: categories = [] } = useCategories(activeRegulatorId);
  const { data: services = [] } = useServices(activeRegulatorId);
  const { data: formTemplates = [] } = useFormTemplates(undefined, activeRegulatorId);


  const loadFees = async () => {
    setLoading(true);
    let query = supabase.from('fee_configurations' as any).select('*').order('created_at', { ascending: false });
    if (activeRegulatorId) query = query.or(`regulator_id.eq.${activeRegulatorId},regulator_id.is.null`);
    const { data, error } = await query;
    if (!error) setFees((data || []) as any);
    setLoading(false);
  };

  const loadRules = async () => {
    const { data, error } = await supabase.from('fee_rules' as any).select('*').order('priority', { ascending: true });
    if (!error) setRules((data || []) as any);
  };

  const loadFeeTypes = async () => {
    const { data } = await supabase.from('fee_types' as any).select('*').order('name');
    if (data) setFeeTypesData(data as any);
  };

  useEffect(() => { loadFees(); loadRules(); loadFeeTypes(); }, [activeRegulatorId]);

  const resetFtForm = () => { setFtName(''); setFtCode(''); setFtStatus('active'); setFtEditing(null); };

  const openEditFt = (ft: any) => {
    setFtEditing(ft); setFtName(ft.name); setFtCode(ft.code || ''); setFtStatus(ft.status); setFtDialogOpen(true);
  };

  const handleSaveFt = async () => {
    if (!ftName.trim()) { toast.error('Name is required'); return; }
    setSaving(true);
    const payload: any = { name: ftName.trim(), code: ftCode.trim() || null, status: ftStatus };
    // GAP-F1-03: governed configuration writer (fee_management + audit).
    try {
      await configSave('fee_types', payload, { id: ftEditing?.id ?? null, entityLabel: 'fee type' });
      toast.success(ftEditing ? 'Fee type updated' : 'Fee type created');
    } catch (error: any) {
      toast.error(error?.message ?? 'Could not save fee type'); setSaving(false); return;
    }
    setSaving(false); setFtDialogOpen(false); resetFtForm(); loadFeeTypes();
  };

  const handleDeleteFt = async (id: string) => {
    if (!(await confirmRetire('fee type'))) return;
    // Fee types are referenced by assessed fees — retire instead of deleting.
    try {
      await configRetire('fee_types', id, { entityLabel: 'fee type' });
    } catch (error: any) { toast.error(error?.message ?? 'Could not retire fee type'); return; }
    toast.success('Fee type retired'); loadFeeTypes();
  };

  const resetForm = () => {
    setName(''); setFeeTypesSelected([]); setFeeTypeAmounts({}); setCurrency(governedCurrencies.baseCurrency);
    setSectorId(''); setSubSectorId(''); setCategoryId(''); setServiceIds([]); setFormIds([]);
    setFeeScope('category');
    setIsActive(true); setIsPaid(true); setEditing(null); setLegacyNote(false);
  };


  const handleFeeTypesChange = useCallback((selected: string[]) => {
    setFeeTypesSelected(selected);
    setFeeTypeAmounts(prev => {
      const next: Record<string, FeeTypeAmountRow> = {};
      selected.forEach(ft => {
        next[ft] = prev[ft] || { calculationType: 'fixed', amount: '', minAmount: '', maxAmount: '' };
      });
      return next;
    });
  }, []);

  const updateFeeTypeRow = useCallback((ft: string, field: keyof FeeTypeAmountRow, value: string) => {
    setFeeTypeAmounts(prev => ({
      ...prev,
      [ft]: { ...prev[ft], [field]: value, error: undefined },
    }));
  }, []);

  const removeFeeTypeRow = useCallback((ft: string) => {
    setFeeTypesSelected(prev => prev.filter(t => t !== ft));
    setFeeTypeAmounts(prev => {
      const next = { ...prev };
      delete next[ft];
      return next;
    });
  }, []);
  const resetRuleForm = () => {
    setRuleName(''); setRuleType('calculation'); setRuleDescription('');
    setRuleFeeId(''); setRuleExpression(''); setRuleDiscountPercent('');
    setRuleDiscountAmount(''); setRulePriority('0'); setRuleConditionField('');
    setRuleConditionOperator('gte'); setRuleConditionValue(''); setRuleActive(true);
    setEditingRule(null);
  };

  const openEdit = (fee: FeeConfig) => {
    setEditing(fee);
    const free = fee.fee_type === 'free';
    setIsPaid(!free);
    setName(fee.name); setFeeTypesSelected(free ? [] : [fee.fee_type]);
    const row: FeeTypeAmountRow = {
      calculationType: (fee.calculation_type === 'percentage' ? 'percentage' : 'fixed') as 'fixed' | 'percentage',
      amount: String(fee.amount),
      minAmount: '',
      maxAmount: '',
    };
    setFeeTypeAmounts(free ? {} : { [fee.fee_type]: row });
    setLegacyNote(false);
    setCurrency(fee.currency);
    // Seed sector/sub-sector first so filtered lists recompute before scope-specific
    // dropdowns paint.
    setSectorId(fee.sector_id || '');
    setSubSectorId(fee.sub_sector_id || '');
    // Derive scope with explicit fallback: form_id → 'form'; else service_id →
    // 'services'; else 'category' (default even when category_id is null so the
    // Category dropdown is always visible by default in edit).
    const scope: 'category' | 'services' | 'form' =
      fee.form_id ? 'form' : fee.service_id ? 'services' : 'category';
    setFeeScope(scope);
    setCategoryId(fee.category_id || '');
    setServiceIds(fee.service_id ? [fee.service_id] : []);
    setFormIds(fee.form_id ? [fee.form_id] : []);
    setIsActive(fee.is_active);
    // Defer dialog open so memos (filteredCategories/filteredServices) recompute
    // against the freshly-set sector/sub-sector before the dropdowns mount.
    setTimeout(() => setDialogOpen(true), 0);
  };


  const openEditRule = (rule: FeeRule) => {
    setEditingRule(rule);
    setRuleName(rule.name); setRuleType(rule.rule_type as FeeRuleType);
    setRuleDescription(rule.description || ''); setRuleFeeId(rule.fee_configuration_id);
    setRuleExpression(rule.expression || '');
    setRuleDiscountPercent(String(rule.discount_percent || ''));
    setRuleDiscountAmount(String(rule.discount_amount || ''));
    setRulePriority(String(rule.priority));
    const cond = rule.condition || {};
    setRuleConditionField(cond.field || ''); setRuleConditionOperator(cond.operator || 'gte');
    setRuleConditionValue(cond.value || ''); setRuleActive(rule.is_active);
    setRuleDialogOpen(true);
  };

  const validateRows = (): boolean => {
    let valid = true;
    const updated = { ...feeTypeAmounts };
    for (const ft of feeTypes) {
      const row = updated[ft];
      if (!row) continue;
      const amt = parseFloat(row.amount);
      if (isNaN(amt) || amt <= 0) { updated[ft] = { ...row, error: 'Amount required and > 0' }; valid = false; continue; }
      if (row.calculationType === 'percentage' && (amt < 0 || amt > 100)) { updated[ft] = { ...row, error: 'Percentage must be 0–100' }; valid = false; continue; }
      updated[ft] = { ...row, error: undefined };
    }
    setFeeTypeAmounts(updated);
    return valid;
  };

  const handleSave = async () => {
    if (isPaid && (!name.trim() || feeTypes.length === 0)) { toast.error('Name and at least one fee type are required'); return; }
    if (feeScope === 'category' && !categoryId) { toast.error('Category is required'); return; }
    if (feeScope === 'services' && serviceIds.length === 0) { toast.error('At least one service is required'); return; }
    if (feeScope === 'form' && formIds.length === 0) { toast.error('At least one form is required'); return; }
    if (isPaid && !validateRows()) { toast.error('Fix amount errors before saving'); return; }
    setSaving(true);
    const effectiveFeeTypes = isPaid ? feeTypes : ['free'];
    const effectiveCategoryId = feeScope === 'category' ? (categoryId || null) : null;
    const effectiveServiceIds = feeScope === 'services' ? serviceIds : [];
    const effectiveFormIds = feeScope === 'form' ? formIds : [];

    // Duplicate guard: no two fee configurations may share the same scope
    // (regulator + sector + sub-sector + category/service/form) and fee type.
    {
      let dupQuery = supabase
        .from('fee_configurations' as any)
        .select('id, fee_type, category_id, service_id, form_id');
      dupQuery = activeRegulatorId
        ? dupQuery.eq('regulator_id', activeRegulatorId)
        : dupQuery.is('regulator_id', null);
      dupQuery = sectorId ? dupQuery.eq('sector_id', sectorId) : dupQuery.is('sector_id', null);
      dupQuery = subSectorId ? dupQuery.eq('sub_sector_id', subSectorId) : dupQuery.is('sub_sector_id', null);
      if (editing?.id) dupQuery = dupQuery.neq('id', editing.id);
      const { data: existing, error: dupErr } = await dupQuery;
      if (dupErr) { toast.error(dupErr.message); setSaving(false); return; }
      const rows = ((existing || []) as unknown) as Array<{ fee_type: string; category_id: string | null; service_id: string | null; form_id: string | null }>;
      for (const ft of effectiveFeeTypes) {
        if (feeScope === 'category') {
          const hit = rows.find(r => r.fee_type === ft && r.category_id === effectiveCategoryId && !r.service_id && !r.form_id);
          if (hit) { toast.error(`A fee already exists for this category and fee type "${ft}"`); setSaving(false); return; }
        } else if (feeScope === 'services') {
          const hit = rows.find(r => r.fee_type === ft && r.service_id && effectiveServiceIds.includes(r.service_id));
          if (hit) { toast.error(`A fee already exists for one of the selected services and fee type "${ft}"`); setSaving(false); return; }
        } else if (feeScope === 'form') {
          const hit = rows.find(r => r.fee_type === ft && r.form_id && effectiveFormIds.includes(r.form_id));
          if (hit) { toast.error(`A fee already exists for one of the selected forms and fee type "${ft}"`); setSaving(false); return; }
        }
      }
    }

    const basePayload: any = {
      currency,
      sector_id: sectorId || null, sub_sector_id: subSectorId || null,
      category_id: effectiveCategoryId, is_active: isActive,
      regulator_id: activeRegulatorId || null,
      calculation_expression: null,
    };

    const buildRow = (ft: string, svcId: string | null, formId: string | null) => {
      if (!isPaid) {
        return {
          ...basePayload, name: (name.trim() || 'Free'), fee_type: 'free', service_id: svcId, form_id: formId,
          amount: 0, calculation_type: 'fixed', min_amount: 0, max_amount: null,
        };
      }
      const row = feeTypeAmounts[ft];
      return {
        ...basePayload, name: name.trim(), fee_type: ft, service_id: svcId, form_id: formId,
        amount: parseFloat(row.amount), calculation_type: row.calculationType,
        min_amount: parseFloat(row.minAmount) || 0,
        max_amount: row.maxAmount ? parseFloat(row.maxAmount) : null,
      };
    };

    // Expand fee types × services × forms. When none selected, write a single
    // row with the corresponding id=null (applies to all in that dimension).
    const serviceTargets: (string | null)[] = effectiveServiceIds.length > 0 ? effectiveServiceIds : [null];
    const formTargets: (string | null)[] = effectiveFormIds.length > 0 ? effectiveFormIds : [null];
    const allRows: any[] = [];
    effectiveFeeTypes.forEach(ft => {
      serviceTargets.forEach(svc => {
        formTargets.forEach(fid => allRows.push(buildRow(ft, svc, fid)));
      });
    });


    // GAP-F1-03: every fee row is written through the governed writer so each
    // create/update carries before/after audit evidence.
    try {
      if (editing) {
        const [firstRow, ...rest] = allRows;
        await configSave('fee_configurations', firstRow, { id: editing.id, entityLabel: 'fee configuration' });
        for (const row of rest) {
          await configSave('fee_configurations', row, { entityLabel: 'fee configuration' });
        }
        toast.success(`${allRows.length} fee configuration(s) saved`);
      } else {
        for (const row of allRows) {
          await configSave('fee_configurations', row, { entityLabel: 'fee configuration' });
        }
        toast.success(`${allRows.length} fee configuration(s) created`);
      }
    } catch (error: any) {
      toast.error(error?.message ?? 'Could not save fee configuration'); setSaving(false); return;
    }
    setSaving(false); setDialogOpen(false); resetForm(); loadFees();
  };

  const handleSaveRule = async () => {
    if (!ruleName.trim() || !ruleFeeId) { toast.error('Name and fee configuration are required'); return; }
    if (ruleType === 'calculation' && !ruleExpression.trim()) { toast.error('Expression is required for a calculation rule'); return; }
    setSaving(true);
    const payload: any = {
      fee_configuration_id: ruleFeeId, rule_type: ruleType, name: ruleName.trim(),
      description: ruleDescription || null,
      condition: { field: ruleConditionField, operator: ruleConditionOperator, value: ruleConditionValue },
      expression: ruleExpression || null,
      discount_percent: parseFloat(ruleDiscountPercent) || 0,
      discount_amount: parseFloat(ruleDiscountAmount) || 0,
      priority: parseInt(rulePriority) || 0, is_active: ruleActive,
    };
    try {
      await configSave('fee_rules', payload, { id: editingRule?.id ?? null, entityLabel: 'fee rule' });
      toast.success(editingRule ? 'Rule updated' : 'Rule created');
    } catch (error: any) {
      toast.error(error?.message ?? 'Could not save fee rule'); setSaving(false); return;
    }
    setSaving(false); setRuleDialogOpen(false); resetRuleForm(); loadRules();
  };

  const handleDelete = async (id: string) => {
    if (!(await confirmRetire('fee configuration'))) return;
    try {
      await configRetire('fee_configurations', id, { entityLabel: 'fee configuration' });
    } catch (error: any) { toast.error(error?.message ?? 'Could not retire fee'); return; }
    toast.success('Fee configuration retired'); loadFees();
  };

  const handleDeleteRule = async (id: string) => {
    if (!(await confirmRetire('fee rule'))) return;
    try {
      await configRetire('fee_rules', id, { entityLabel: 'fee rule' });
    } catch (error: any) { toast.error(error?.message ?? 'Could not retire rule'); return; }
    toast.success('Rule retired'); loadRules();
  };

  const getSectorName = (id: string | null) => sectors.find(s => s.id === id)?.name || '—';
  const getSubSectorName = (id: string | null) => subSectors.find(s => s.id === id)?.name || '—';
  const getCategoryName = (id: string | null) => categories.find(c => c.id === id)?.name || '—';
  const getServiceName = (id: string | null) => services.find(s => s.id === id)?.name || '—';
  const getFeeName = (id: string) => fees.find(f => f.id === id)?.name || '—';
  const getFormName = (id: string | null) => formTemplates.find(f => f.id === id)?.name || '—';
  const filteredSubSectors = subSectors.filter(s => s.sector_id === sectorId);
  const filteredCategories = subSectorId
    ? categories.filter(c => c.sub_sector_id === subSectorId)
    : categories;
  const filteredServices = (!sectorId && !subSectorId)
    ? services
    : services.filter(s => (!sectorId || s.sector_id === sectorId) && (!subSectorId || s.sub_sector_id === subSectorId));
  const filteredForms = useMemo(() => formTemplates.filter((f: FormTemplate) => {
    if (!sectorId && !subSectorId && !categoryId && serviceIds.length === 0) return false;
    if (sectorId && f.sector_id !== sectorId) return false;
    if (subSectorId && f.sub_sector_id !== subSectorId) return false;
    if (categoryId && f.category_id !== categoryId) return false;
    if (serviceIds.length > 0 && !serviceIds.includes(f.service_id || '')) return false;
    return true;
  }), [formTemplates, sectorId, subSectorId, categoryId, serviceIds]);

  useEffect(() => {
    const availableFormIds = new Set(filteredForms.map(f => f.id));
    setFormIds(prev => prev.filter(id => availableFormIds.has(id)));
  }, [filteredForms]);


  const ruleTypeIcon = (type: string) => {
    switch (type) {
      case 'calculation': return <Calculator className="h-4 w-4" />;
      case 'exemption': return <ShieldOff className="h-4 w-4" />;
      case 'discount': return <Percent className="h-4 w-4" />;
      default: return null;
    }
  };

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <WorkingRegulatorBar module="fee_management" />
        <PageHeader
          title="Fee Management"
          description="Configure fees, dynamic calculation rules, exemptions, and discounts."
        />

        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          <Card>
            <CardContent className="pt-6">
              <div className="flex items-center gap-3">
                <div className="p-2 rounded-lg bg-primary/10"><DollarSign className="h-5 w-5 text-primary" /></div>
                <div>
                  <p className="text-2xl font-bold">{fees.length}</p>
                  <p className="text-sm text-muted-foreground">Fee Configs</p>
                </div>
              </div>
            </CardContent>
          </Card>
          <Card>
            <CardContent className="pt-6">
              <div className="flex items-center gap-3">
                <div className="p-2 rounded-lg bg-primary/10"><Calculator className="h-5 w-5 text-primary" /></div>
                <div>
                  <p className="text-2xl font-bold">{rules.filter(r => r.rule_type === 'calculation').length}</p>
                  <p className="text-sm text-muted-foreground">Calc Rules</p>
                </div>
              </div>
            </CardContent>
          </Card>
          <Card>
            <CardContent className="pt-6">
              <div className="flex items-center gap-3">
                <div className="p-2 rounded-lg bg-primary/10"><ShieldOff className="h-5 w-5 text-primary" /></div>
                <div>
                  <p className="text-2xl font-bold">{rules.filter(r => r.rule_type === 'exemption').length}</p>
                  <p className="text-sm text-muted-foreground">Exemptions</p>
                </div>
              </div>
            </CardContent>
          </Card>
          <Card>
            <CardContent className="pt-6">
              <div className="flex items-center gap-3">
                <div className="p-2 rounded-lg bg-primary/10"><Percent className="h-5 w-5 text-primary" /></div>
                <div>
                  <p className="text-2xl font-bold">{rules.filter(r => r.rule_type === 'discount').length}</p>
                  <p className="text-sm text-muted-foreground">Discounts</p>
                </div>
              </div>
            </CardContent>
          </Card>
        </div>

        <Tabs value={activeTab} onValueChange={setActiveTab}>
          <TabsList>
            <TabsTrigger value="configurations">Fee Configurations</TabsTrigger>
            <TabsTrigger value="rules">Rules & Exemptions</TabsTrigger>
            <TabsTrigger value="fee-types">Fee Types</TabsTrigger>
            <TabsTrigger value="operations">Financial Operations</TabsTrigger>
            <TabsTrigger value="arrears">Unpaid Fees &amp; Collections</TabsTrigger>
          </TabsList>

          <TabsContent value="configurations" className="space-y-4">
            <div className="flex justify-end">
              <Dialog open={dialogOpen} onOpenChange={(v) => { setDialogOpen(v); if (!v) { resetForm(); setTimeout(() => { document.body.style.pointerEvents = ''; }, 100); } }}>
                <DialogTrigger asChild>
                  <Button data-rbac="fee_management.create"><PlusCircle className="h-4 w-4 mr-2" />Add Fee</Button>
                </DialogTrigger>
                <DialogContent className="max-w-2xl max-h-[85vh] overflow-y-auto">
                  <DialogHeader><DialogTitle>{editing ? 'Edit Fee' : 'New Fee Configuration'}</DialogTitle></DialogHeader>
                  <div className="space-y-4">
                    {/* Scope selector (visible in both add and edit modes) */}
                    <div className="grid grid-cols-1 gap-4">
                      <div className="space-y-2">
                        <Label>Fee Scope *</Label>
                        <Select
                          value={feeScope}
                          onValueChange={(v: 'category' | 'services' | 'form') => {
                            setFeeScope(v);
                            if (v === 'category') { setServiceIds([]); setFormIds([]); }
                            else if (v === 'services') { setCategoryId(''); setFormIds([]); }
                            else { setCategoryId(''); setServiceIds([]); }
                          }}
                        >
                          <SelectTrigger><SelectValue /></SelectTrigger>
                          <SelectContent>
                            <SelectItem value="category">Category</SelectItem>
                            <SelectItem value="services">Services</SelectItem>
                            <SelectItem value="form">Individual Form</SelectItem>
                          </SelectContent>
                        </Select>
                      </div>
                    </div>
                    <div className="grid grid-cols-2 gap-4">
                      <div className="space-y-2">
                        <Label>Sector</Label>
                        <Select value={sectorId} onValueChange={v => { setSectorId(v); setSubSectorId(''); setCategoryId(''); setServiceIds([]); setFormIds([]); }}>
                          <SelectTrigger><SelectValue placeholder="All sectors" /></SelectTrigger>
                          <SelectContent>
                            {sectors.map(s => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                          </SelectContent>
                        </Select>
                      </div>
                      <div className="space-y-2">
                        <Label>Sub-Sector</Label>
                        <Select value={subSectorId} onValueChange={v => { setSubSectorId(v); setCategoryId(''); setServiceIds([]); setFormIds([]); }} disabled={!sectorId}>
                          <SelectTrigger><SelectValue placeholder="All sub-sectors" /></SelectTrigger>
                          <SelectContent>
                            {filteredSubSectors.map(s => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                          </SelectContent>
                        </Select>
                      </div>
                    </div>
                    {feeScope === 'category' && (
                      <div className="grid grid-cols-1 gap-4">
                        <div className="space-y-2">
                          <Label>Category *</Label>
                          <Select value={categoryId} onValueChange={v => { setCategoryId(v); setFormIds([]); }}>
                            <SelectTrigger><SelectValue placeholder="Select a category" /></SelectTrigger>
                            <SelectContent>
                              {filteredCategories.map(c => <SelectItem key={c.id} value={c.id}>{c.name}</SelectItem>)}
                            </SelectContent>
                          </Select>
                        </div>
                      </div>
                    )}
                    {feeScope === 'services' && (
                      <div className="grid grid-cols-1 gap-4">
                        <div className="space-y-2">
                          <Label>Services *</Label>
                          <MultiSelect
                            options={filteredServices.map(s => ({ value: s.id, label: s.name }))}
                            selected={serviceIds}
                            onChange={selected => { setServiceIds(selected); setFormIds([]); }}
                            placeholder="Select one or more services"
                            withinDialog
                          />
                        </div>
                      </div>
                    )}
                    {feeScope === 'form' && (
                      <div className="grid grid-cols-1 gap-4">
                        <div className="space-y-2">
                          <Label>Form *</Label>
                          <MultiSelect
                            options={filteredForms.map(f => ({ value: f.id, label: f.name + (f.form_type ? ` (${f.form_type})` : '') }))}
                            selected={formIds}
                            onChange={setFormIds}
                            placeholder={filteredForms.length === 0 ? "No form present for selected sector/sub-sector" : "Select one or more forms"}
                            emptyMessage="No form present"
                            withinDialog
                          />
                          <p className="text-xs text-muted-foreground">Forms are filtered by the selected sector and sub-sector.</p>
                        </div>
                      </div>
                    )}

                    {/* Paid / Free toggle */}
                    <div className="flex items-center justify-between rounded-lg border p-3 bg-muted/20">
                      <div>
                        <Label className="text-sm font-medium">{isPaid ? 'Paid' : 'Free'}</Label>
                        <p className="text-xs text-muted-foreground">
                          {isPaid
                            ? 'This scope requires payment. Configure fee name, type, and amount below.'
                            : 'This scope is free. No payment will be collected.'}
                        </p>
                      </div>
                      <Switch checked={isPaid} onCheckedChange={setIsPaid} />
                    </div>

                    {isPaid && (
                      <>
                        <div className="grid grid-cols-2 gap-4">
                          <div className="space-y-2">
                            <Label>Fee Name *</Label>
                            <Input value={name} onChange={e => setName(e.target.value)} placeholder="e.g. Application Fee" />
                          </div>
                          <div className="space-y-2">
                            <Label>Fee Type(s) *</Label>
                            <MultiSelect
                              options={feeTypesData
                                .filter(ft => ft.status === 'active')
                                .map(ft => ({ value: ft.name, label: ft.name + (ft.code ? ` (${ft.code})` : '') }))}
                              selected={feeTypes}
                              onChange={handleFeeTypesChange}
                              placeholder="Select fee types..."
                              withinDialog
                            />
                          </div>
                        </div>

                        <div className="grid grid-cols-2 gap-4">
                          <div className="space-y-2">
                            <Label>Currency</Label>
                            <Select value={currency} onValueChange={setCurrency}>
                              <SelectTrigger><SelectValue placeholder={governedCurrencies.isLoading ? 'Loading currencies…' : 'Select currency'} /></SelectTrigger>
                              <SelectContent>
                                {governedCurrencies.supportedCurrencies.map(c => (
                                  <SelectItem key={c.code} value={c.code}>
                                    {c.code}{c.name ? ` — ${c.name}` : ''}
                                  </SelectItem>
                                ))}
                              </SelectContent>

                            </Select>
                          </div>
                        </div>

                        <div className="space-y-2">
                          <Label className="text-sm font-medium">Fee Type Amounts</Label>
                          {legacyNote && (
                            <div className="flex items-start gap-2 p-2 rounded-md bg-accent/50 border border-border text-xs text-muted-foreground">
                              <Info className="h-3.5 w-3.5 mt-0.5 shrink-0" />
                              <span>Legacy record: values were copied to all rows. Adjust each row individually as needed.</span>
                            </div>
                          )}
                          {feeTypes.length === 0 ? (
                            <p className="text-sm text-muted-foreground text-center py-4 border rounded-md bg-muted/20">
                              Select one or more fee types above to enter amounts.
                            </p>
                          ) : (
                            <div className="space-y-2">
                              {feeTypes.map(ft => {
                                const row = feeTypeAmounts[ft];
                                if (!row) return null;
                                const ftData = feeTypesData.find(d => d.name === ft);
                                const label = ftData ? ftData.name + (ftData.code ? ` (${ftData.code})` : '') : ft;
                                return (
                                  <div key={ft} className={`border rounded-lg p-3 space-y-2 ${row.error ? 'border-destructive bg-destructive/5' : 'bg-muted/20'}`}>
                                    <div className="flex items-center justify-between">
                                      <span className="text-sm font-medium">{label}</span>
                                      <Button variant="ghost" size="icon" className="h-6 w-6 text-muted-foreground hover:text-destructive" onClick={() => removeFeeTypeRow(ft)}>
                                        <Trash2 className="h-3.5 w-3.5" />
                                      </Button>
                                    </div>
                                    <div className="grid grid-cols-2 gap-2">
                                      <div className="space-y-1">
                                        <Label className="text-xs">Calc Type</Label>
                                        <Select value={row.calculationType} onValueChange={v => updateFeeTypeRow(ft, 'calculationType', v)}>
                                          <SelectTrigger className="h-8 text-xs"><SelectValue /></SelectTrigger>
                                          <SelectContent>
                                            <SelectItem value="fixed">Fixed</SelectItem>
                                            <SelectItem value="percentage">Percentage</SelectItem>
                                          </SelectContent>
                                        </Select>
                                      </div>
                                      <div className="space-y-1">
                                        <Label className="text-xs">{row.calculationType === 'percentage' ? '% *' : 'Amount *'}</Label>
                                        <Input className="h-8 text-xs" type="number" step="0.01" value={row.amount}
                                          onChange={e => updateFeeTypeRow(ft, 'amount', e.target.value)} placeholder="0.00" />
                                      </div>
                                    </div>
                                    {row.error && <p className="text-xs text-destructive">{row.error}</p>}
                                  </div>
                                );
                              })}
                            </div>
                          )}
                        </div>
                      </>
                    )}




                    <div className="flex items-center gap-2">
                      <Switch checked={isActive} onCheckedChange={setIsActive} />
                      <Label>Active</Label>
                    </div>
                    <Button onClick={handleSave} disabled={saving} className="w-full">
                      {saving ? 'Saving...' : editing ? 'Update Fee' : 'Create Fee'}
                    </Button>
                  </div>
                </DialogContent>
              </Dialog>
            </div>

            <Card>
              <CardContent className="p-0">
                {loading ? (
                  <div className="flex items-center justify-center py-12"><Loader2 className="h-6 w-6 animate-spin text-muted-foreground" /></div>
                ) : (
                  <div className="overflow-x-auto">
                    <Table>
                      <TableHeader>
                        <TableRow>
                          <TableHead>Name</TableHead>
                          <TableHead>Type</TableHead>
                          <TableHead>Calculation</TableHead>
                          <TableHead>Amount</TableHead>
                          <TableHead>Sector</TableHead>
                          <TableHead>Sub-Sector</TableHead>
                          <TableHead>Category</TableHead>
                          <TableHead>Service</TableHead>
                          <TableHead>Form</TableHead>
                          <TableHead>Status</TableHead>
                          <TableHead className="text-right">Actions</TableHead>
                        </TableRow>
                      </TableHeader>
                      <TableBody>
                        {fees.length === 0 ? (
                          <TableRow><TableCell colSpan={11} className="text-center py-8 text-muted-foreground">No fees configured</TableCell></TableRow>

                        ) : fees.map(fee => (
                          <TableRow key={fee.id}>
                            <TableCell className="font-medium">{fee.name}</TableCell>
                            <TableCell><Badge variant="outline">{fee.fee_type}</Badge></TableCell>
                            <TableCell><Badge variant="secondary" className="text-xs">{CALCULATION_TYPE_LABELS[fee.calculation_type] || 'Fixed'}</Badge></TableCell>
                            <TableCell className="font-mono">
                              {fee.calculation_type === 'percentage' ? `${fee.amount}%` : formatMoney(fee.amount, fee.currency)}
                            </TableCell>
                            <TableCell className="text-sm text-muted-foreground">{getSectorName(fee.sector_id)}</TableCell>
                            <TableCell className="text-sm text-muted-foreground">{getSubSectorName(fee.sub_sector_id)}</TableCell>
                            <TableCell className="text-sm text-muted-foreground">{getCategoryName(fee.category_id)}</TableCell>
                            <TableCell className="text-sm text-muted-foreground">{getServiceName(fee.service_id)}</TableCell>
                            <TableCell className="text-sm text-muted-foreground">{getFormName(fee.form_id)}</TableCell>
                            <TableCell><Badge variant={fee.is_active ? 'default' : 'secondary'}>{fee.is_active ? 'Active' : 'Inactive'}</Badge></TableCell>

                            <TableCell className="text-right">
                              <RowActionsMenu dropdownModal={false} actions={[
                                { label: 'Edit', icon: Pencil, onClick: () => openEdit(fee) },
                                { label: 'Delete', icon: Trash2, onClick: () => handleDelete(fee.id), destructive: true, separator: true },
                              ]} />
                            </TableCell>
                          </TableRow>
                        ))}
                      </TableBody>
                    </Table>
                  </div>
                )}
              </CardContent>
            </Card>
          </TabsContent>

          <TabsContent value="rules" className="space-y-4">
            <div className="flex justify-end">
              <Dialog open={ruleDialogOpen} onOpenChange={(v) => { setRuleDialogOpen(v); if (!v) { resetRuleForm(); setTimeout(() => { document.body.style.pointerEvents = ''; }, 100); } }}>
                <DialogTrigger asChild>
                  <Button data-rbac="fee_management.create"><PlusCircle className="h-4 w-4 mr-2" />Add Rule</Button>
                </DialogTrigger>
                <DialogContent className="max-w-lg max-h-[85vh] overflow-y-auto">
                  <DialogHeader><DialogTitle>{editingRule ? 'Edit Rule' : 'New Fee Rule'}</DialogTitle></DialogHeader>
                  <div className="space-y-4">
                    <div className="space-y-2">
                      <Label>Fee Configuration *</Label>
                      <Select value={ruleFeeId} onValueChange={setRuleFeeId}>
                        <SelectTrigger><SelectValue placeholder="Select fee..." /></SelectTrigger>
                        <SelectContent>
                          {fees.map(f => <SelectItem key={f.id} value={f.id}>{f.name}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                    <div className="grid grid-cols-2 gap-4">
                      <div className="space-y-2">
                        <Label>Rule Name *</Label>
                        <Input value={ruleName} onChange={e => setRuleName(e.target.value)} placeholder="e.g. High turnover surcharge" />
                      </div>
                      <div className="space-y-2">
                        <Label>Rule Type</Label>
                        <Select value={ruleType} onValueChange={v => setRuleType(v as FeeRuleType)}>
                          <SelectTrigger><SelectValue /></SelectTrigger>
                          <SelectContent>
                            {Object.entries(FEE_RULE_TYPE_LABELS).map(([k, v]) => (
                              <SelectItem key={k} value={k}>{v}</SelectItem>
                            ))}
                          </SelectContent>
                        </Select>
                      </div>
                    </div>
                    <div className="space-y-2">
                      <Label>Description</Label>
                      <Textarea value={ruleDescription} onChange={e => setRuleDescription(e.target.value)} placeholder="When this rule applies..." />
                    </div>

                    <Card className="border-dashed">
                      <CardHeader className="pb-2"><CardTitle className="text-sm">Condition</CardTitle><CardDescription className="text-xs">When should this rule trigger?</CardDescription></CardHeader>
                      <CardContent className="space-y-3">
                        <div className="grid grid-cols-3 gap-2">
                          <Input placeholder="Field name" value={ruleConditionField} onChange={e => setRuleConditionField(e.target.value)} />
                          <Select value={ruleConditionOperator} onValueChange={setRuleConditionOperator}>
                            <SelectTrigger><SelectValue /></SelectTrigger>
                            <SelectContent>
                              <SelectItem value="eq">Equals</SelectItem>
                              <SelectItem value="gte">≥</SelectItem>
                              <SelectItem value="lte">≤</SelectItem>
                              <SelectItem value="gt">&gt;</SelectItem>
                              <SelectItem value="lt">&lt;</SelectItem>
                              <SelectItem value="in">In list</SelectItem>
                            </SelectContent>
                          </Select>
                          <Input placeholder="Value" value={ruleConditionValue} onChange={e => setRuleConditionValue(e.target.value)} />
                        </div>
                      </CardContent>
                    </Card>

                    {ruleType === 'calculation' && (
                      <div className="space-y-2">
                        <Label>Expression *</Label>
                        <Input value={ruleExpression} onChange={e => setRuleExpression(e.target.value)} placeholder="{turnover} * 0.005" className="font-mono" />
                      </div>
                    )}
                    {(ruleType === 'discount' || ruleType === 'exemption') && (
                      <div className="grid grid-cols-2 gap-4">
                        <div className="space-y-2">
                          <Label>Discount %</Label>
                          <Input type="number" value={ruleDiscountPercent} onChange={e => setRuleDiscountPercent(e.target.value)} placeholder="0" />
                        </div>
                        <div className="space-y-2">
                          <Label>Discount Amount</Label>
                          <Input type="number" value={ruleDiscountAmount} onChange={e => setRuleDiscountAmount(e.target.value)} placeholder="0" />
                        </div>
                      </div>
                    )}

                    <div className="grid grid-cols-2 gap-4">
                      <div className="space-y-2">
                        <Label>Priority</Label>
                        <Input type="number" value={rulePriority} onChange={e => setRulePriority(e.target.value)} />
                      </div>
                      <div className="flex items-center gap-2 pt-6">
                        <Switch checked={ruleActive} onCheckedChange={setRuleActive} />
                        <Label>Active</Label>
                      </div>
                    </div>
                    <Button onClick={handleSaveRule} disabled={saving} className="w-full">
                      {saving ? 'Saving...' : editingRule ? 'Update Rule' : 'Create Rule'}
                    </Button>
                  </div>
                </DialogContent>
              </Dialog>
            </div>

            <Card>
              <CardContent className="p-0">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Rule</TableHead>
                      <TableHead>Type</TableHead>
                      <TableHead>Fee</TableHead>
                      <TableHead>Condition</TableHead>
                      <TableHead>Effect</TableHead>
                      <TableHead>Priority</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead className="text-right">Actions</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {rules.length === 0 ? (
                      <TableRow><TableCell colSpan={8} className="text-center py-8 text-muted-foreground">No rules configured</TableCell></TableRow>
                    ) : rules.map(rule => (
                      <TableRow key={rule.id}>
                        <TableCell className="font-medium">{rule.name}</TableCell>
                        <TableCell>
                          <Badge variant="outline" className="gap-1">
                            {ruleTypeIcon(rule.rule_type)}
                            {FEE_RULE_TYPE_LABELS[rule.rule_type as FeeRuleType] || rule.rule_type}
                          </Badge>
                        </TableCell>
                        <TableCell className="text-sm">{getFeeName(rule.fee_configuration_id)}</TableCell>
                        <TableCell className="text-xs font-mono text-muted-foreground">
                          {rule.condition?.field ? `${rule.condition.field} ${rule.condition.operator} ${rule.condition.value}` : '—'}
                        </TableCell>
                        <TableCell className="text-sm">
                          {rule.rule_type === 'calculation' && rule.expression ? <span className="font-mono text-xs">{rule.expression}</span> : null}
                          {rule.discount_percent > 0 && <span>{rule.discount_percent}% off</span>}
                          {rule.discount_amount > 0 && <span>-{rule.discount_amount}</span>}
                          {rule.rule_type === 'exemption' && rule.discount_percent === 100 ? <span className="text-destructive">Full exemption</span> : null}
                        </TableCell>
                        <TableCell>{rule.priority}</TableCell>
                        <TableCell><Badge variant={rule.is_active ? 'default' : 'secondary'}>{rule.is_active ? 'Active' : 'Inactive'}</Badge></TableCell>
                        <TableCell className="text-right">
                          <RowActionsMenu actions={[
                            { label: 'Edit', icon: Pencil, onClick: () => openEditRule(rule) },
                            { label: 'Delete', icon: Trash2, onClick: () => handleDeleteRule(rule.id), destructive: true, separator: true },
                          ]} />
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </CardContent>
            </Card>
          </TabsContent>

          <TabsContent value="fee-types" className="space-y-4">
            <div className="flex justify-end">
              <Dialog open={ftDialogOpen} onOpenChange={(v) => { setFtDialogOpen(v); if (!v) { resetFtForm(); setTimeout(() => { document.body.style.pointerEvents = ''; }, 100); } }}>
                <DialogTrigger asChild>
                  <Button data-rbac="fee_management.create"><PlusCircle className="h-4 w-4 mr-2" />Add Fee Type</Button>
                </DialogTrigger>
                <DialogContent className="max-w-md">
                  <DialogHeader><DialogTitle>{ftEditing ? 'Edit Fee Type' : 'New Fee Type'}</DialogTitle></DialogHeader>
                  <div className="space-y-4">
                    <div className="space-y-2">
                      <Label>Name *</Label>
                      <Input value={ftName} onChange={e => setFtName(e.target.value)} placeholder="e.g. Application Fee" />
                    </div>
                    <div className="space-y-2">
                      <Label>Code</Label>
                      <Input value={ftCode} onChange={e => setFtCode(e.target.value)} placeholder="e.g. APP_FEE (optional)" />
                    </div>
                    <div className="space-y-2">
                      <Label>Status</Label>
                      <Select value={ftStatus} onValueChange={setFtStatus}>
                        <SelectTrigger><SelectValue /></SelectTrigger>
                        <SelectContent>
                          <SelectItem value="active">Active</SelectItem>
                          <SelectItem value="inactive">Inactive</SelectItem>
                        </SelectContent>
                      </Select>
                    </div>
                    <Button onClick={handleSaveFt} disabled={saving} className="w-full">
                      {saving ? 'Saving...' : ftEditing ? 'Update' : 'Create'}
                    </Button>
                  </div>
                </DialogContent>
              </Dialog>
            </div>

            <Card>
              <CardContent className="p-0">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Name</TableHead>
                      <TableHead>Code</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead className="text-right">Actions</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {feeTypesData.length === 0 ? (
                      <TableRow><TableCell colSpan={4} className="text-center py-8 text-muted-foreground">No fee types configured</TableCell></TableRow>
                    ) : feeTypesData.map(ft => (
                      <TableRow key={ft.id}>
                        <TableCell className="font-medium">{ft.name}</TableCell>
                        <TableCell className="font-mono text-sm text-muted-foreground">{ft.code || '—'}</TableCell>
                        <TableCell><Badge variant={ft.status === 'active' ? 'default' : 'secondary'}>{ft.status === 'active' ? 'Active' : 'Inactive'}</Badge></TableCell>
                        <TableCell className="text-right">
                          <RowActionsMenu actions={[
                            { label: 'Edit', icon: Pencil, onClick: () => openEditFt(ft) },
                            { label: 'Delete', icon: Trash2, onClick: () => handleDeleteFt(ft.id), destructive: true, separator: true },
                          ]} />
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </CardContent>
            </Card>
          </TabsContent>
          <TabsContent value="operations" className="space-y-4">
            <FeeOperationsPanel />
          </TabsContent>
          <TabsContent value="arrears" className="space-y-4">
            <FeeArrearsPanel />
          </TabsContent>

        </Tabs>
      </div>
    </DashboardLayout>
  );
}

