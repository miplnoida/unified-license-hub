import { useEffect, useState } from 'react';
import { Navigate, useSearchParams } from 'react-router-dom';
import { Loader2, ShieldCheck } from 'lucide-react';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { useSiteSettings } from '@/contexts/SiteSettingsContext';
import { LandingNav } from '@/components/landing/LandingNav';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';

interface AuthorizationDetails {
  client?: { name?: string | null } | null;
  redirect_uri?: string | null;
  scope?: string | null;
  redirect_url?: string | null;
  redirect_to?: string | null;
}
type OAuthResult = { data: AuthorizationDetails | null; error: { message: string } | null };
interface OAuthApi {
  getAuthorizationDetails(id: string): Promise<OAuthResult>;
  approveAuthorization(id: string): Promise<OAuthResult>;
  denyAuthorization(id: string): Promise<OAuthResult>;
}
// The sign-in client ships these methods; this only supplies their types where the installed typings lack them.
const oauth = (supabase.auth as unknown as { oauth: OAuthApi }).oauth;

const SCOPE_LABELS: Record<string, string> = {
  openid: 'Confirm who you are',
  email: 'Share your email address',
  profile: 'Share your basic profile',
};

function hostOf(uri?: string | null): string | null {
  if (!uri) return null;
  try { return new URL(uri).host; } catch { return null; }
}

export default function OAuthConsent() {
  const [params] = useSearchParams();
  const authorizationId = params.get('authorization_id') ?? '';
  const { loading, isFullyAuthenticated, user, session } = useAuth();
  const { branding } = useSiteSettings();
  const [details, setDetails] = useState<AuthorizationDetails | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState<'approve' | 'deny' | null>(null);

  useEffect(() => {
    if (!authorizationId || loading || !isFullyAuthenticated) return;
    let active = true;
    (async () => {
      try {
        const { data, error: err } = await oauth.getAuthorizationDetails(authorizationId);
        if (!active) return;
        if (err || !data) {
          setError('This connection request has expired or is not valid. Please start again from the assistant.');
          return;
        }
        const immediate = data.redirect_url ?? data.redirect_to;
        if (immediate && !data.client) { window.location.href = immediate; return; }
        setDetails(data);
      } catch {
        if (active) setError('The connection request could not be loaded. Please try again.');
      }
    })();
    return () => { active = false; };
  }, [authorizationId, loading, isFullyAuthenticated]);

  const decide = async (approve: boolean) => {
    setBusy(approve ? 'approve' : 'deny');
    try {
      const { data, error: err } = approve
        ? await oauth.approveAuthorization(authorizationId)
        : await oauth.denyAuthorization(authorizationId);
      const target = data?.redirect_url ?? data?.redirect_to;
      if (err || !target) {
        setBusy(null);
        setError(approve
          ? 'The connection could not be approved. Please start again from the assistant.'
          : 'The connection could not be cancelled. You can simply close this page; nothing was connected.');
        return;
      }
      window.location.href = target;
    } catch {
      setBusy(null);
      setError('Something went wrong. Please start again from the assistant.');
    }
  };

  if (!loading && !isFullyAuthenticated && authorizationId) {
    // Sign-in (and its code step) returns here with the same request.
    const back = `/.lovable/oauth/consent?authorization_id=${encodeURIComponent(authorizationId)}`;
    return <Navigate to={`/login?redirect=${encodeURIComponent(back)}`} replace />;
  }

  const clientName = details?.client?.name || 'An assistant';
  const host = hostOf(details?.redirect_uri);
  const scopes = (details?.scope ?? '').split(/\s+/).filter(Boolean);
  const account = user?.email || session?.user.email || '';

  return (
    <div className="min-h-screen flex flex-col bg-muted/40">
      <LandingNav />
      <main className="flex-1 flex items-center justify-center p-4">
        <Card className="w-full max-w-[460px] shadow-card">
          {!authorizationId ? (
            <CardHeader>
              <CardTitle className="text-lg">Connection request missing</CardTitle>
              <CardDescription>This page opens only from an assistant that is connecting to {branding.site_name}.</CardDescription>
            </CardHeader>
          ) : error ? (
            <CardHeader>
              <CardTitle className="text-lg">Connection not completed</CardTitle>
              <CardDescription role="alert">{error}</CardDescription>
            </CardHeader>
          ) : !details ? (
            <CardContent className="py-10 flex items-center justify-center gap-2 text-sm text-muted-foreground">
              <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" /> Loading connection request…
            </CardContent>
          ) : (
            <>
              <CardHeader className="space-y-2">
                <ShieldCheck className="h-8 w-8 text-primary" aria-hidden="true" />
                <CardTitle className="text-lg">Connect {clientName} to {branding.site_name}</CardTitle>
                <CardDescription>
                  {clientName} will be able to read your records in this portal while acting as you.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-4 text-sm">
                <dl className="space-y-2">
                  {account && (
                    <div className="flex justify-between gap-4"><dt className="text-muted-foreground">Signed in as</dt><dd className="font-medium text-right break-all">{account}</dd></div>
                  )}
                  {host && (
                    <div className="flex justify-between gap-4"><dt className="text-muted-foreground">Returns to</dt><dd className="font-mono text-xs text-right break-all">{host}</dd></div>
                  )}
                </dl>
                <div>
                  <p className="font-medium mb-1">What it can do</p>
                  <ul className="list-disc pl-5 space-y-1 text-muted-foreground">
                    <li>Read your account details, applications, licences and notifications</li>
                    {scopes.map((s) => (
                      <li key={s}>{SCOPE_LABELS[s] ?? `Additional permission requested: ${s}`}</li>
                    ))}
                  </ul>
                </div>
                <p className="text-xs text-muted-foreground">
                  It cannot create, change, submit or approve anything, and it never sees more than your own access allows.
                </p>
                <div className="flex flex-col-reverse sm:flex-row gap-2 pt-2">
                  <Button variant="outline" className="flex-1" disabled={busy !== null} onClick={() => decide(false)}>
                    {busy === 'deny' && <Loader2 className="h-4 w-4 mr-2 animate-spin" aria-hidden="true" />}Cancel connection
                  </Button>
                  <Button className="flex-1" disabled={busy !== null} onClick={() => decide(true)}>
                    {busy === 'approve' && <Loader2 className="h-4 w-4 mr-2 animate-spin" aria-hidden="true" />}Approve
                  </Button>
                </div>
              </CardContent>
            </>
          )}
        </Card>
      </main>
    </div>
  );
}
