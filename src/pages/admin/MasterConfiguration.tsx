import { escapeHtml } from '@/lib/licensing/decisionDocuments';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';
import { SERVICE_STAGE_OPTIONS, serviceStageLabel, serviceStagePayload, serviceStageValue } from '@/lib/serviceStage';
import { useState, useEffect } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { DataTableShell, Column } from '@/components/shared/DataTableShell';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Plus, Edit, Trash2, Upload, FileSpreadsheet } from 'lucide-react';
import { useToast } from '@/hooks/use-toast';
import Swal from 'sweetalert2';
import { useRegulator } from '@/contexts/RegulatorContext';
import { GuardedButton } from '@/components/auth/GuardedButton';
import { useCan } from '@/hooks/useCan';
import {
  useSectors, useSubSectors, useCategories, useServices, useMasterMutations, useSectorRegulators,
  type SectorRow, type SubSectorRow, type CategoryRow, type ServiceRow,
} from '@/hooks/useMasterConfig';
import { MasterDataImportDialog, downloadSampleExcel, type ImportEntity, type ParsedRow } from '@/components/admin/MasterDataImportDialog';

type EntityType = 'sectors' | 'sub-sectors' | 'categories' | 'services';

export default function MasterConfiguration() {
  const location = useLocation();
  const navigate = useNavigate();
  const pathTab = location.pathname.split('/admin/masters/')[1] as EntityType || 'sectors';
  const [activeTab, setActiveTab] = useState<EntityType>(pathTab);
  const { toast } = useToast();
  const { activeRegulatorId, managedRegulatorsFor } = useRegulator();
  const managedRegulators = managedRegulatorsFor?.('settings') ?? [];
  const regulatorsQuery = useSectorRegulators();
  const regulators = regulatorsQuery.data ?? [];
  const canEdit = useCan('settings', 'edit');

  useEffect(() => { setActiveTab(pathTab); }, [pathTab]);

  const handleTabChange = (v: string) => {
    setActiveTab(v as EntityType);
    navigate(`/admin/masters/${v}`);
  };

  // Lists follow the working regulator shown at the top of the screen.
  const sectorsQuery = useSectors(activeRegulatorId);
  const subSectorsQuery = useSubSectors(activeRegulatorId);
  const categoriesQuery = useCategories(activeRegulatorId);
  const servicesQuery = useServices(activeRegulatorId);
  const sectors = sectorsQuery.data ?? [];
  const subSectors = subSectorsQuery.data ?? [];
  const categories = categoriesQuery.data ?? [];
  const services = servicesQuery.data ?? [];
  const mutations = useMasterMutations();

  // Dialog state
  const [dialogOpen, setDialogOpen] = useState(false);
  const [dialogEntity, setDialogEntity] = useState<EntityType>('sectors');
  const [editId, setEditId] = useState<string | null>(null);
  const [formName, setFormName] = useState('');
  const [formStatus, setFormStatus] = useState('active');
  const [formSectorId, setFormSectorId] = useState('');
  const [formRegulatorId, setFormRegulatorId] = useState('');
  const [formSubSectorId, setFormSubSectorId] = useState('');
  const [formStage, setFormStage] = useState('none');

  // Import dialog state
  const [importOpen, setImportOpen] = useState(false);
  const [importEntity, setImportEntity] = useState<ImportEntity>('sectors');

  const openImport = (entity: ImportEntity) => { if (!canEdit) return; setImportEntity(entity); setImportOpen(true); };

  const handleImportRows = async (rows: ParsedRow[]) => {
    if (!canEdit) {
      return { success: 0, failed: rows.length, errors: ['You do not have permission to change master configuration.'] };
    }
    let success = 0; let failed = 0; const errors: string[] = [];
    for (const r of rows) {
      try {
        if (importEntity === 'sectors') {
          await mutations.upsertSector.mutateAsync({ name: r.name, status: r.status, regulator_id: activeRegulatorId });
        } else if (importEntity === 'sub-sectors') {
          await mutations.upsertSubSector.mutateAsync({ sector_id: r.sector_id!, name: r.name, status: r.status });
        } else if (importEntity === 'categories') {
          await mutations.upsertCategory.mutateAsync({ sector_id: r.sector_id!, sub_sector_id: r.sub_sector_id!, name: r.name, status: r.status });
        } else {
          await mutations.upsertService.mutateAsync({ sector_id: r.sector_id!, sub_sector_id: r.sub_sector_id!, name: r.name, status: r.status });
        }
        success++;
      } catch (e: any) {
        failed++; errors.push(`Row ${r.rowNumber}: ${e.message}`);
      }
    }
    return { success, failed, errors };
  };


  const openAdd = (entity: EntityType) => {
    if (!canEdit) return;
    setDialogEntity(entity);
    setEditId(null);
    setFormName('');
    setFormStatus('active');
    setFormRegulatorId(activeRegulatorId || '');
    setFormSectorId('');
    setFormSubSectorId('');
    setFormStage('none');
    setDialogOpen(true);
  };

  const openEdit = (entity: EntityType, row: any) => {
    if (!canEdit) return;
    setDialogEntity(entity);
    setEditId(row.id);
    setFormName(row.name);
    setFormStatus(row.status);
    setFormRegulatorId(row.regulator_id || '');
    setFormSectorId(row.sector_id || '');
    setFormSubSectorId(row.sub_sector_id || '');
    setFormStage(serviceStageValue(row.lifecycle_stage));
    setDialogOpen(true);
  };

  const handleDelete = async (entity: EntityType, id: string) => {
    if (!canEdit) return;
    const singular: Record<EntityType, string> = {
      'sectors': 'sector', 'sub-sectors': 'sub-sector', 'categories': 'category', 'services': 'service',
    };
    const list: any[] = entity === 'sectors' ? sectors : entity === 'sub-sectors' ? subSectors : entity === 'categories' ? categories : services;
    const name = list.find((r: any) => r.id === id)?.name ?? `this ${singular[entity]}`;
    const res = await Swal.fire({
      title: `Delete ${singular[entity]}?`,
      html: `<div style="text-align:left"><b>${escapeHtml(name)}</b> will be permanently removed.<br/><br/>This action cannot be undone.</div>`,
      icon: 'warning',
      showCancelButton: true,
      confirmButtonText: 'Yes, delete',
      cancelButtonText: 'Cancel',
      confirmButtonColor: 'hsl(0 84% 60%)',
      focusCancel: true,
    });
    if (!res.isConfirmed) return;
    try {
      if (entity === 'sectors') await mutations.deleteSector.mutateAsync(id);
      else if (entity === 'sub-sectors') await mutations.deleteSubSector.mutateAsync(id);
      else if (entity === 'categories') await mutations.deleteCategory.mutateAsync(id);
      else await mutations.deleteService.mutateAsync(id);
      toast({ title: 'Deleted successfully' });
    } catch (e: any) {
      toast({ title: 'Error', description: e.message, variant: 'destructive' });
    }
  };

  const checkDuplicate = (): string | null => {
    const name = formName.trim().toLowerCase();
    if (dialogEntity === 'sectors') {
      const dup = sectors.find(s => s.name.toLowerCase() === name && s.id !== editId);
      if (dup) return 'A sector with this name already exists.';
    } else if (dialogEntity === 'sub-sectors') {
      const dup = subSectors.find(s => s.sector_id === formSectorId && s.name.toLowerCase() === name && s.id !== editId);
      if (dup) return 'A sub-sector with this name already exists in the selected sector.';
    } else if (dialogEntity === 'categories') {
      const dup = categories.find(c => c.sector_id === formSectorId && c.sub_sector_id === formSubSectorId && c.name.toLowerCase() === name && c.id !== editId);
      if (dup) return 'A category with this name already exists for this sector and sub-sector.';
    } else {
      const dup = services.find(s => s.sector_id === formSectorId && s.sub_sector_id === formSubSectorId && s.name.toLowerCase() === name && s.id !== editId);
      if (dup) return 'A service with this name already exists for this sector and sub-sector.';
    }
    return null;
  };

  const handleSave = async () => {
    if (!canEdit) return;
    if (!formName.trim()) {
      toast({ title: 'Name is required', variant: 'destructive' });
      return;
    }
    const dupError = checkDuplicate();
    if (dupError) {
      toast({ title: 'Duplicate Entry', description: dupError, variant: 'destructive' });
      return;
    }
    try {
      if (dialogEntity === 'sectors') {
        if (!editId && !formRegulatorId) { toast({ title: 'Regulator is required', variant: 'destructive' }); return; }
        await mutations.upsertSector.mutateAsync({ id: editId || undefined, name: formName.trim(), status: formStatus, regulator_id: formRegulatorId || null });
      } else if (dialogEntity === 'sub-sectors') {
        if (!formSectorId) { toast({ title: 'Sector is required', variant: 'destructive' }); return; }
        await mutations.upsertSubSector.mutateAsync({ id: editId || undefined, sector_id: formSectorId, name: formName.trim(), status: formStatus });
      } else if (dialogEntity === 'categories') {
        if (!formSectorId || !formSubSectorId) { toast({ title: 'Sector & Sub-Sector are required', variant: 'destructive' }); return; }
        await mutations.upsertCategory.mutateAsync({ id: editId || undefined, sector_id: formSectorId, sub_sector_id: formSubSectorId, name: formName.trim(), status: formStatus });
      } else {
        if (!formSectorId || !formSubSectorId) { toast({ title: 'Sector & Sub-Sector are required', variant: 'destructive' }); return; }
        await mutations.upsertService.mutateAsync({ id: editId || undefined, sector_id: formSectorId, sub_sector_id: formSubSectorId, name: formName.trim(), status: formStatus, lifecycle_stage: serviceStagePayload(formStage) });
      }
      toast({ title: editId ? 'Updated successfully' : 'Created successfully' });
      setDialogOpen(false);
    } catch (e: any) {
      toast({ title: 'Duplicate Entry', description: e.message, variant: 'destructive' });
    }
  };

  const filteredSubSectors = formSectorId ? subSectors.filter(s => s.sector_id === formSectorId) : subSectors;

  const entityLabel: Record<EntityType, string> = { sectors: 'Sector', 'sub-sectors': 'Sub-Sector', categories: 'Category', services: 'Service' };

  // Column helpers
  const actionCol = (entity: EntityType): Column<any> => ({
    key: 'actions', label: '', render: (r: any) => canEdit ? (
      <div className="flex gap-1">
        <GuardedButton module="settings" action="edit" variant="ghost" size="icon" className="h-8 w-8" aria-label="Edit" onClick={() => openEdit(entity, r)}><Edit className="h-4 w-4" /></GuardedButton>
        <GuardedButton module="settings" action="edit" variant="ghost" size="icon" className="h-8 w-8 text-destructive" aria-label="Delete" onClick={() => handleDelete(entity, r.id)}><Trash2 className="h-4 w-4" /></GuardedButton>
      </div>
    ) : null,
  });

  const statusCol: Column<any> = {
    key: 'status', label: 'Status', render: (r: any) => (
      <Badge variant={r.status === 'active' ? 'default' : 'secondary'} className="capitalize">{r.status}</Badge>
    ),
  };

  const sectorColumns: Column<SectorRow>[] = [
    { key: 'name', label: 'Sector Name', render: (r) => <span className="font-medium text-foreground">{r.name}</span> },
    { key: 'regulator_id', label: 'Regulator', render: (r) => <span className="text-muted-foreground">{regulators.find(x => x.id === r.regulator_id)?.name ?? '—'}</span> },
    statusCol,
    actionCol('sectors'),
  ];

  const subSectorColumns: Column<SubSectorRow>[] = [
    { key: 'sector_name', label: 'Sector', render: (r) => <Badge variant="outline">{r.sector_name}</Badge> },
    { key: 'name', label: 'Sub-Sector Name', render: (r) => <span className="font-medium text-foreground">{r.name}</span> },
    statusCol,
    actionCol('sub-sectors'),
  ];

  const categoryColumns: Column<CategoryRow>[] = [
    { key: 'sector_name', label: 'Sector', render: (r) => <Badge variant="outline">{r.sector_name}</Badge> },
    { key: 'sub_sector_name', label: 'Sub-Sector', render: (r) => <Badge variant="outline">{r.sub_sector_name}</Badge> },
    { key: 'name', label: 'Category Name', render: (r) => <span className="font-medium text-foreground">{r.name}</span> },
    statusCol,
    actionCol('categories'),
  ];

  const serviceColumns: Column<ServiceRow>[] = [
    { key: 'sector_name', label: 'Sector', render: (r) => <Badge variant="outline">{r.sector_name}</Badge> },
    { key: 'sub_sector_name', label: 'Sub-Sector', render: (r) => <Badge variant="outline">{r.sub_sector_name}</Badge> },
    { key: 'name', label: 'Service Name', render: (r) => <span className="font-medium text-foreground">{r.name}</span> },
    { key: 'lifecycle_stage', label: 'Used for', render: (r) => <span className="text-muted-foreground">{serviceStageLabel(r.lifecycle_stage)}</span> },
    statusCol,
    actionCol('services'),
  ];

  const needsSector = dialogEntity !== 'sectors';
  const needsSubSector = dialogEntity === 'categories' || dialogEntity === 'services';

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <WorkingRegulatorBar module="settings" />
        <PageHeader title="Master Configuration" description="Manage sectors, sub-sectors, categories, and services." />

        <Tabs value={activeTab} onValueChange={handleTabChange} className="animate-slide-up delay-100">
          <TabsList>
            <TabsTrigger value="sectors">Sectors</TabsTrigger>
            <TabsTrigger value="sub-sectors">Sub-Sectors</TabsTrigger>
            <TabsTrigger value="categories">Categories</TabsTrigger>
            <TabsTrigger value="services">Services</TabsTrigger>
          </TabsList>

          {(['sectors','sub-sectors','categories','services'] as EntityType[]).map(ent => {
            const cfg = {
              'sectors': { cols: sectorColumns, data: sectors, ph: 'Search sectors...', label: 'Sector', query: sectorsQuery },
              'sub-sectors': { cols: subSectorColumns, data: subSectors, ph: 'Search sub-sectors...', label: 'Sub-Sector', query: subSectorsQuery },
              'categories': { cols: categoryColumns, data: categories, ph: 'Search categories...', label: 'Category', query: categoriesQuery },
              'services': { cols: serviceColumns, data: services, ph: 'Search services...', label: 'Service', query: servicesQuery },
            }[ent] as any;
            return (
              <TabsContent key={ent} value={ent}>
                {cfg.query.isLoading ? (
                  <p role="status" className="py-8 text-center text-sm text-muted-foreground">Loading {cfg.label.toLowerCase()} data…</p>
                ) : cfg.query.error ? (
                  <div role="alert" className="flex items-center justify-between gap-4 rounded-md border border-destructive/40 bg-destructive/5 p-4 text-sm">
                    <span>Unable to load {cfg.label.toLowerCase()} data.</span>
                    <Button variant="outline" size="sm" onClick={() => void cfg.query.refetch()}>Retry</Button>
                  </div>
                ) : (
                <DataTableShell columns={cfg.cols} data={cfg.data} searchPlaceholder={cfg.ph}
                  actions={
                    <div className="flex gap-2">
                      <Button data-rbac="settings.view" variant="outline" onClick={() => downloadSampleExcel(ent)}>
                        <FileSpreadsheet className="h-4 w-4 mr-2" />Sample Excel
                      </Button>
                      <GuardedButton module="settings" action="edit" variant="outline" onClick={() => openImport(ent)}>
                        <Upload className="h-4 w-4 mr-2" />Import Excel
                      </GuardedButton>
                      <GuardedButton module="settings" action="edit" onClick={() => openAdd(ent)}><Plus className="h-4 w-4 mr-2" />Add {cfg.label}</GuardedButton>
                    </div>
                  } />
                )}
              </TabsContent>
            );
          })}
        </Tabs>
      </div>

      {/* Add / Edit Dialog */}
      <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>{editId ? 'Edit' : 'Add'} {entityLabel[dialogEntity]}</DialogTitle>
          </DialogHeader>
          <div className="space-y-4 py-2">
            {dialogEntity === 'sectors' && (
              <div className="space-y-2">
                <Label htmlFor="sector-regulator">Regulator *</Label>
                <Select value={formRegulatorId || 'none'} onValueChange={(v) => setFormRegulatorId(v === 'none' ? '' : v)} disabled={regulatorsQuery.isLoading || !!regulatorsQuery.error || regulators.length === 0}>
                  <SelectTrigger id="sector-regulator"><SelectValue placeholder="Select regulator..." /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none" disabled>Select regulator...</SelectItem>
                    {(managedRegulators.length ? managedRegulators : regulators.filter(r => r.id === formRegulatorId)).map(r => (
                      <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                {regulatorsQuery.isLoading ? (
                  <p role="status" className="text-sm text-muted-foreground">Loading regulators…</p>
                ) : regulatorsQuery.error ? (
                  <div role="alert" className="text-sm text-destructive">
                    Unable to load regulators.
                    <Button variant="link" size="sm" onClick={() => void regulatorsQuery.refetch()}>Retry</Button>
                  </div>
                ) : regulators.length === 0 ? (
                  <p role="status" className="text-sm text-muted-foreground">No active regulators are available to your account.</p>
                ) : null}
              </div>
            )}
            {needsSector && (
              <div className="space-y-2">
                <Label>Sector *</Label>
                <Select value={formSectorId} onValueChange={(v) => { setFormSectorId(v); setFormSubSectorId(''); }}>
                  <SelectTrigger><SelectValue placeholder="Select sector..." /></SelectTrigger>
                  <SelectContent>
                    {sectors.filter(s => s.status === 'active').map(s => (
                      <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            )}
            {needsSubSector && (
              <div className="space-y-2">
                <Label>Sub-Sector *</Label>
                <Select value={formSubSectorId} onValueChange={setFormSubSectorId} disabled={!formSectorId}>
                  <SelectTrigger><SelectValue placeholder="Select sub-sector..." /></SelectTrigger>
                  <SelectContent>
                    {filteredSubSectors.filter(s => s.status === 'active').map(s => (
                      <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            )}
            <div className="space-y-2">
              <Label>{entityLabel[dialogEntity]} Name *</Label>
              <Input value={formName} onChange={e => setFormName(e.target.value)} placeholder={`Enter ${entityLabel[dialogEntity].toLowerCase()} name...`} />
            </div>
            {dialogEntity === 'services' && (
              <div className="space-y-2">
                <Label id="service-used-for-label">Used for</Label>
                <Select value={formStage} onValueChange={setFormStage}>
                  <SelectTrigger aria-labelledby="service-used-for-label"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    {SERVICE_STAGE_OPTIONS.map(o => (
                      <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                <p className="text-xs text-muted-foreground">
                  Only services marked Post-licence request or Renewal can be requested by a licensed institution.
                </p>
              </div>
            )}
            <div className="space-y-2">
              <Label>Status</Label>
              <Select value={formStatus} onValueChange={setFormStatus}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="active">Active</SelectItem>
                  <SelectItem value="inactive">Inactive</SelectItem>
                </SelectContent>
              </Select>
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setDialogOpen(false)}>Cancel</Button>
            <GuardedButton module="settings" action="edit" onClick={handleSave}>{editId ? 'Update' : 'Create'}</GuardedButton>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <MasterDataImportDialog
        open={importOpen}
        onOpenChange={setImportOpen}
        entity={importEntity}
        sectors={sectors}
        subSectors={subSectors}
        categories={categories}
        services={services}
        onImport={handleImportRows}
      />
    </DashboardLayout>
  );
}
