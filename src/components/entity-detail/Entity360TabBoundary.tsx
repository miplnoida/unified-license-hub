import { useState, type ReactNode } from 'react';
import { AlertTriangle, RotateCcw } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Card, CardContent } from '@/components/ui/card';
import { ErrorBoundary } from '@/components/shared/ErrorBoundary';

/**
 * Keeps a failure inside one Entity 360 tab: the heading, the tab list and the
 * other tabs stay usable. Switching tab or pressing Retry mounts the tab afresh.
 */
export function Entity360TabBoundary({ tab, children }: { tab: string; children: ReactNode }) {
  const [attempt, setAttempt] = useState(0);
  return (
    <ErrorBoundary
      key={`${tab}:${attempt}`}
      context={`Entity 360 · ${tab}`}
      fallback={
        <Card>
          <CardContent className="flex flex-col items-center gap-3 py-10 text-center" role="alert">
            <AlertTriangle className="h-6 w-6 text-destructive" />
            <p className="text-sm font-medium text-foreground">This section could not be displayed</p>
            <p className="text-sm text-muted-foreground">The other sections of this page are still available.</p>
            <Button variant="outline" size="sm" onClick={() => setAttempt((n) => n + 1)}>
              <RotateCcw className="mr-1.5 h-4 w-4" /> Retry
            </Button>
          </CardContent>
        </Card>
      }
    >
      {children}
    </ErrorBoundary>
  );
}
