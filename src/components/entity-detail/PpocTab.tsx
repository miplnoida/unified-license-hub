import { useEffect, useState } from 'react';
import { AlertTriangle, Loader2, RotateCcw, UserRound } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { supabase } from '@/integrations/supabase/client';
import { registrationPpocDetails, type RegistrationPpocDetails } from '@/lib/registrationPpoc';

interface PpocTabProps {
  entityId: string;
  entityName?: string;
}

type LoadResult =
  | { status: 'ready'; details: RegistrationPpocDetails }
  | { status: 'unavailable' }
  | { status: 'error'; message: string };

export default function PpocTab({ entityId, entityName }: PpocTabProps) {
  const [loading, setLoading] = useState(true);
  const [result, setResult] = useState<LoadResult | null>(null);
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let cancelled = false;
    setLoading(true);
    setResult(null);

    (async () => {
      try {
        const { data, error } = await supabase.functions.invoke('get-licensee-registration', {
          body: { entity_id: entityId, name: entityName || '' },
        });
        if (error) throw error;
        if (data?.error) throw new Error(String(data.error));

        const details = registrationPpocDetails(data?.registration);
        if (!cancelled) setResult(details ? { status: 'ready', details } : { status: 'unavailable' });
      } catch (error: unknown) {
        if (!cancelled) {
          setResult({
            status: 'error',
            message: error instanceof Error ? error.message : 'The registration details could not be loaded.',
          });
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    })();

    return () => { cancelled = true; };
  }, [entityId, entityName, attempt]);

  if (loading) {
    return (
      <div className="flex justify-center py-16" aria-label="Loading PPOC details">
        <Loader2 className="h-6 w-6 animate-spin text-muted-foreground" />
      </div>
    );
  }

  if (result?.status === 'error') {
    return (
      <Card>
        <CardContent className="flex flex-col items-center gap-3 py-10 text-center" role="alert">
          <AlertTriangle className="h-6 w-6 text-destructive" />
          <p className="font-medium text-foreground">PPOC details could not be loaded.</p>
          <p className="text-sm text-muted-foreground">{result.message}</p>
          <Button variant="outline" size="sm" onClick={() => setAttempt((value) => value + 1)}>
            <RotateCcw className="mr-1.5 h-4 w-4" />Try again
          </Button>
        </CardContent>
      </Card>
    );
  }

  if (result?.status !== 'ready') {
    return (
      <Card>
        <CardContent className="py-10 text-center">
          <UserRound className="mx-auto mb-3 h-8 w-8 text-muted-foreground" />
          <p className="font-medium text-foreground">No registration is linked to this institution.</p>
          <p className="mt-1 text-sm text-muted-foreground">PPOC details become available here from the applicant registration.</p>
        </CardContent>
      </Card>
    );
  }

  const { details } = result;
  const rows = [
    ['First Name', details.firstName],
    ['Last Name', details.lastName],
    ['Email Address', details.email],
    ['Telephone', details.telephone],
    ['Registration Reference', details.registrationReference],
  ] as const;

  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2 text-lg">
          <UserRound className="h-5 w-5 text-primary" />Principal Point of Contact
        </CardTitle>
        <CardDescription>Read-only details captured during applicant registration.</CardDescription>
      </CardHeader>
      <CardContent>
        <dl className="grid gap-x-8 gap-y-5 sm:grid-cols-2">
          {rows.map(([label, value]) => (
            <div key={label} className="space-y-1">
              <dt className="text-sm text-muted-foreground">{label}</dt>
              <dd className={`break-words font-medium text-foreground ${label === 'Registration Reference' ? 'font-mono' : ''}`}>
                {value || '—'}
              </dd>
            </div>
          ))}
        </dl>
      </CardContent>
    </Card>
  );
}
