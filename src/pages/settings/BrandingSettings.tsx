import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { reportUploadError, uploadAccept, uploadFileError } from '@/lib/uploadRules';
import { useEffect, useState, useRef } from 'react';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Save, ArrowLeft, Upload, Loader2, Plus, Trash2, ImageIcon, X } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useSiteSettings, BrandingSettings as BrandingType, FooterSettings, HeaderMenuItem } from '@/contexts/SiteSettingsContext';
import { supabase } from '@/integrations/supabase/client';
import { siteSettingSave } from '@/lib/configWriter';
import { toast } from 'sonner';

const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL;

export default function BrandingSettingsPage() {
  const navigate = useNavigate();
  const { branding, footer, header_menu, refreshSettings } = useSiteSettings();

  const [brand, setBrand] = useState<BrandingType>(branding);
  const [foot, setFoot] = useState<FooterSettings>(footer);
  const [menu, setMenu] = useState<HeaderMenuItem[]>(header_menu);
  const [saving, setSaving] = useState(false);
  const [uploadingLogo, setUploadingLogo] = useState(false);
  const [uploadingFavicon, setUploadingFavicon] = useState(false);
  const logoInputRef = useRef<HTMLInputElement>(null);
  const faviconInputRef = useRef<HTMLInputElement>(null);

  const uploadFile = async (file: File, folder: string): Promise<string> => {
    const ext = file.name.split('.').pop();
    const path = `${folder}/${Date.now()}.${ext}`;
    const { error } = await supabase.storage.from('branding-assets').upload(path, file, { upsert: true });
    if (error) throw error;
    return `${SUPABASE_URL}/storage/v1/object/public/branding-assets/${path}`;
  };

  const handleLogoUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    {
      const formatError = await uploadFileError(file, 'image');
      reportUploadError('branding-logo', formatError);
      if (formatError) { if (logoInputRef.current) logoInputRef.current.value = ''; return; }
    }
    if (file.size > 5 * 1024 * 1024) { toast.error('File must be under 5MB'); return; }
    setUploadingLogo(true);
    try {
      const url = await uploadFile(file, 'logo');
      setBrand(prev => ({ ...prev, logo_url: url }));
      toast.success('Logo uploaded');
    } catch (err: any) { toast.error('Upload failed: ' + err.message); }
    finally { setUploadingLogo(false); if (logoInputRef.current) logoInputRef.current.value = ''; }
  };

  const handleFaviconUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    {
      const formatError = await uploadFileError(file, 'image');
      reportUploadError('branding-favicon', formatError);
      if (formatError) { if (faviconInputRef.current) faviconInputRef.current.value = ''; return; }
    }
    if (file.size > 2 * 1024 * 1024) { toast.error('File must be under 2MB'); return; }
    setUploadingFavicon(true);
    try {
      const url = await uploadFile(file, 'favicon');
      setBrand(prev => ({ ...prev, favicon_url: url }));
      toast.success('Favicon uploaded');
    } catch (err: any) { toast.error('Upload failed: ' + err.message); }
    finally { setUploadingFavicon(false); if (faviconInputRef.current) faviconInputRef.current.value = ''; }
  };
  // Sync when context loads
  useEffect(() => {
    setBrand(branding);
    setFoot(footer);
    setMenu(header_menu);
  }, [branding, footer, header_menu]);

  const upsert = async (key: string, value: any) => {
    // GAP-F1-03: governed writer (settings.edit + audit).
    await siteSettingSave(key, value);
  };

  const handleSave = async () => {
    setSaving(true);
    try {
      await Promise.all([
        upsert('branding', brand),
        upsert('footer', foot),
        upsert('header_menu', menu),
      ]);
      sessionStorage.removeItem('site_settings_cache');
      await refreshSettings();
      toast.success('Branding settings saved successfully');
    } catch (err: any) {
      console.error(err);
      toast.error('Failed to save: ' + (err.message || 'Unknown error'));
    } finally {
      setSaving(false);
    }
  };

  const addMenuItem = () => setMenu([...menu, { label: '', href: '#' }]);
  const removeMenuItem = (i: number) => setMenu(menu.filter((_, idx) => idx !== i));
  const updateMenuItem = (i: number, field: 'label' | 'href', val: string) => {
    const copy = [...menu];
    copy[i] = { ...copy[i], [field]: val };
    setMenu(copy);
  };

  const addFooterLink = () => setFoot({ ...foot, links: [...foot.links, { label: '', href: '#' }] });
  const removeFooterLink = (i: number) => setFoot({ ...foot, links: foot.links.filter((_, idx) => idx !== i) });

  const addSocial = () => setFoot({ ...foot, social: [...(foot.social || []), { icon: 'website', href: '', label: '' }] });
  const removeSocial = (i: number) => setFoot({ ...foot, social: foot.social.filter((_, idx) => idx !== i) });

  return (
    <DashboardLayout>
      <div className="space-y-6 max-w-4xl">
        <PageHeader
          title="Branding Settings"
          description="Customize the look and feel of the platform. Changes apply globally."
          actions={
            <div className="flex gap-2">
              <Button variant="outline" onClick={() => navigate('/settings')}><ArrowLeft className="h-4 w-4 mr-2" />Back</Button>
              <PermissionGate module="settings" action="edit"><Button data-rbac="settings.edit" onClick={handleSave} disabled={saving}>
                {saving ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <Save className="h-4 w-4 mr-2" />}
                Save Changes
              </Button></PermissionGate>
            </div>
          }
        />

        {/* Logo & Identity */}
        <Card className="animate-slide-up delay-100">
          <CardHeader>
            <CardTitle className="text-lg">Logo & Identity</CardTitle>
            <CardDescription>Set your platform name, tagline, and logo URLs.</CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="grid md:grid-cols-2 gap-4">
              <div className="space-y-2">
                <Label>Site Name</Label>
                <Input value={brand.site_name} onChange={e => setBrand({ ...brand, site_name: e.target.value })} />
              </div>
              <div className="space-y-2">
                <Label>Tagline</Label>
                <Input value={brand.tagline} onChange={e => setBrand({ ...brand, tagline: e.target.value })} />
              </div>
            </div>
            <div className="grid md:grid-cols-2 gap-6">
              {/* Logo Upload */}
              <div className="space-y-3">
                <Label>Primary Logo</Label>
                <input type="file" ref={logoInputRef} accept={uploadAccept('image')} className="hidden" onChange={handleLogoUpload} />
                {brand.logo_url ? (
                  <div className="relative inline-block">
                    <img src={brand.logo_url} alt="Logo preview" className="h-40 max-w-md rounded-lg border bg-muted/50 object-contain p-2" />
                    <PermissionGate module="settings" action="edit"><button onClick={() => setBrand(prev => ({ ...prev, logo_url: '' }))}
                      className="absolute -top-2 -right-2 rounded-full bg-destructive p-1 text-destructive-foreground shadow-sm hover:bg-destructive/90">
                      <X className="h-3 w-3" />
                    </button></PermissionGate>
                  </div>
                ) : (
                  <div className="flex h-40 items-center justify-center rounded-lg border-2 border-dashed border-muted-foreground/25 bg-muted/50">
                    <ImageIcon className="h-8 w-8 text-muted-foreground/40" />
                  </div>
                )}
                <div className="flex gap-2">
                  <PermissionGate module="settings" action="edit"><Button data-rbac="settings.edit" variant="outline" size="sm" disabled={uploadingLogo} onClick={() => logoInputRef.current?.click()}>
                    {uploadingLogo ? <Loader2 className="h-4 w-4 mr-1 animate-spin" /> : <Upload className="h-4 w-4 mr-1" />}
                    Upload
                  </Button></PermissionGate>
                </div>
                <div className="space-y-1">
                  <Label className="text-xs text-muted-foreground">Or enter URL</Label>
                  <Input placeholder="https://example.com/logo.png" value={brand.logo_url} onChange={e => setBrand({ ...brand, logo_url: e.target.value })} className="text-xs" />
                </div>
                <p className="text-xs text-muted-foreground">Recommended: 200×60px, max 5MB</p>
                <UploadRuleNote field="branding-logo" rule="image" />
              </div>

              {/* Favicon Upload */}
              <div className="space-y-3">
                <Label>Favicon</Label>
                <input type="file" ref={faviconInputRef} accept={uploadAccept('image')} className="hidden" onChange={handleFaviconUpload} />
                {brand.favicon_url ? (
                  <div className="relative inline-block">
                    <img src={brand.favicon_url} alt="Favicon preview" className="h-24 w-24 rounded-lg border bg-muted/50 object-contain p-2" />
                    <PermissionGate module="settings" action="edit"><button onClick={() => setBrand(prev => ({ ...prev, favicon_url: '' }))}
                      className="absolute -top-2 -right-2 rounded-full bg-destructive p-1 text-destructive-foreground shadow-sm hover:bg-destructive/90">
                      <X className="h-3 w-3" />
                    </button></PermissionGate>
                  </div>
                ) : (
                  <div className="flex h-28 w-28 items-center justify-center rounded-lg border-2 border-dashed border-muted-foreground/25 bg-muted/50">
                    <ImageIcon className="h-8 w-8 text-muted-foreground/40" />
                  </div>
                )}
                <div className="flex gap-2">
                  <PermissionGate module="settings" action="edit"><Button data-rbac="settings.edit" variant="outline" size="sm" disabled={uploadingFavicon} onClick={() => faviconInputRef.current?.click()}>
                    {uploadingFavicon ? <Loader2 className="h-4 w-4 mr-1 animate-spin" /> : <Upload className="h-4 w-4 mr-1" />}
                    Upload
                  </Button></PermissionGate>
                </div>
                <div className="space-y-1">
                  <Label className="text-xs text-muted-foreground">Or enter URL</Label>
                  <Input placeholder="https://example.com/favicon.ico" value={brand.favicon_url} onChange={e => setBrand({ ...brand, favicon_url: e.target.value })} className="text-xs" />
                </div>
                <p className="text-xs text-muted-foreground">Recommended: 32×32px, max 2MB</p>
                <UploadRuleNote field="branding-favicon" rule="image" />
              </div>
            </div>
          </CardContent>
        </Card>

        {/* Header Menu */}
        <Card className="animate-slide-up delay-200">
          <CardHeader>
            <CardTitle className="text-lg">Header Navigation Menu</CardTitle>
            <CardDescription>Configure the links shown in the landing page header.</CardDescription>
          </CardHeader>
          <CardContent className="space-y-3">
            {menu.map((item, i) => (
              <div key={i} className="flex gap-2 items-center">
                <Input className="flex-1" placeholder="Label" value={item.label} onChange={e => updateMenuItem(i, 'label', e.target.value)} />
                <Input className="flex-1" placeholder="href" value={item.href} onChange={e => updateMenuItem(i, 'href', e.target.value)} />
                <PermissionGate module="settings" action="edit"><Button variant="ghost" size="icon" onClick={() => removeMenuItem(i)}><Trash2 className="h-4 w-4 text-destructive" /></Button></PermissionGate>
              </div>
            ))}
            <PermissionGate module="settings" action="edit"><Button data-rbac="settings.edit" variant="outline" size="sm" onClick={addMenuItem}><Plus className="h-4 w-4 mr-1" />Add Link</Button></PermissionGate>
          </CardContent>
        </Card>

        {/* Footer */}
        <Card className="animate-slide-up delay-300">
          <CardHeader>
            <CardTitle className="text-lg">Footer Settings</CardTitle>
            <CardDescription>Copyright text, links, helpdesk info, and social media.</CardDescription>
          </CardHeader>
          <CardContent className="space-y-6">
            <div className="space-y-2">
              <Label>Footer Copyright Text</Label>
              <Textarea value={foot.text} onChange={e => setFoot({ ...foot, text: e.target.value })} />
            </div>

            {/* Helpdesk */}
            <div>
              <Label className="text-sm font-semibold mb-2 block">Helpdesk</Label>
              <div className="grid md:grid-cols-3 gap-3">
                <div className="space-y-1">
                  <Label className="text-xs">Phone</Label>
                  <Input value={foot.helpdesk.phone} onChange={e => setFoot({ ...foot, helpdesk: { ...foot.helpdesk, phone: e.target.value } })} />
                </div>
                <div className="space-y-1">
                  <Label className="text-xs">Email</Label>
                  <Input value={foot.helpdesk.email} onChange={e => setFoot({ ...foot, helpdesk: { ...foot.helpdesk, email: e.target.value } })} />
                </div>
                <div className="space-y-1">
                  <Label className="text-xs">Address</Label>
                  <Input value={foot.helpdesk.address} onChange={e => setFoot({ ...foot, helpdesk: { ...foot.helpdesk, address: e.target.value } })} />
                </div>
              </div>
            </div>

            {/* Footer Links */}
            <div>
              <Label className="text-sm font-semibold mb-2 block">Footer Links</Label>
              {foot.links.map((link, i) => (
                <div key={i} className="flex gap-2 items-center mb-2">
                  <Input className="flex-1" placeholder="Label" value={link.label} onChange={e => {
                    const copy = [...foot.links]; copy[i] = { ...copy[i], label: e.target.value }; setFoot({ ...foot, links: copy });
                  }} />
                  <Input className="flex-1" placeholder="URL" value={link.href} onChange={e => {
                    const copy = [...foot.links]; copy[i] = { ...copy[i], href: e.target.value }; setFoot({ ...foot, links: copy });
                  }} />
                  <PermissionGate module="settings" action="edit"><Button variant="ghost" size="icon" onClick={() => removeFooterLink(i)}><Trash2 className="h-4 w-4 text-destructive" /></Button></PermissionGate>
                </div>
              ))}
              <PermissionGate module="settings" action="edit"><Button data-rbac="settings.edit" variant="outline" size="sm" onClick={addFooterLink}><Plus className="h-4 w-4 mr-1" />Add Link</Button></PermissionGate>
            </div>

            {/* Social Icons */}
            <div>
              <Label className="text-sm font-semibold mb-2 block">Social Media</Label>
              {(foot.social || []).map((s, i) => (
                <div key={i} className="flex gap-2 items-center mb-2">
                  <select className="border rounded px-2 py-1.5 text-sm bg-background" value={s.icon} onChange={e => {
                    const copy = [...foot.social]; copy[i] = { ...copy[i], icon: e.target.value }; setFoot({ ...foot, social: copy });
                  }}>
                    <option value="facebook">Facebook</option>
                    <option value="twitter">Twitter</option>
                    <option value="instagram">Instagram</option>
                    <option value="linkedin">LinkedIn</option>
                    <option value="website">Website</option>
                  </select>
                  <Input className="flex-1" placeholder="URL" value={s.href} onChange={e => {
                    const copy = [...foot.social]; copy[i] = { ...copy[i], href: e.target.value }; setFoot({ ...foot, social: copy });
                  }} />
                  <Input className="w-28" placeholder="Label" value={s.label} onChange={e => {
                    const copy = [...foot.social]; copy[i] = { ...copy[i], label: e.target.value }; setFoot({ ...foot, social: copy });
                  }} />
                  <PermissionGate module="settings" action="edit"><Button variant="ghost" size="icon" onClick={() => removeSocial(i)}><Trash2 className="h-4 w-4 text-destructive" /></Button></PermissionGate>
                </div>
              ))}
              <PermissionGate module="settings" action="edit"><Button data-rbac="settings.edit" variant="outline" size="sm" onClick={addSocial}><Plus className="h-4 w-4 mr-1" />Add Social</Button></PermissionGate>
            </div>
          </CardContent>
        </Card>
      </div>
    </DashboardLayout>
  );
}
