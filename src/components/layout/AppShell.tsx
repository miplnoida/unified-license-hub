import { Suspense, useEffect, useState } from 'react';
import { Navigate, Outlet, useLocation } from 'react-router-dom';
import { useSubscriptionPackage } from '@/hooks/useSubscriptionPackage';
import { getModuleForPath } from '@/lib/permissionModules';
import { Sidebar } from './Sidebar';
import { Header } from './Header';
import { ActingOnBehalfOfBanner } from '@/components/shared/ActingOnBehalfOfBanner';
import { LicenseeSwitcher } from '@/components/ppoc/LicenseeSwitcher';
import { useIsMobile } from '@/hooks/use-mobile';
import { RouteContentSkeleton } from '@/components/shared/RouteContentSkeleton';
import { ErrorBoundary } from '@/components/shared/ErrorBoundary';
import { AppShellContext } from './AppShellContext';
import { ApplicationBreadcrumbs } from './ApplicationBreadcrumbs';
import { BreadcrumbLabelProvider } from './BreadcrumbLabelContext';
import { markRouteMounted, markNavigationStart } from '@/lib/navPerf';
import { useAuth } from '@/contexts/AuthContext';
import { loginRedirectPath } from '@/lib/auth/loginRedirect';
import { forcedPasswordGate, FORCED_PASSWORD_PATH } from '@/lib/forcedPasswordGate';


const COLLAPSED_KEY = 'sidebar-collapsed';

/**
 * Persistent authenticated application shell.
 *
 * Sidebar, Header, LicenseeSwitcher and the acting-on-behalf banner mount once
 * and stay mounted for the whole authenticated session. Only the content area
 * is wrapped in `Suspense`, so lazy route chunks can never blank the app or
 * flash the auth loading screen.
 */
export function AppShell() {
  const isMobile = useIsMobile();
  const location = useLocation();
  const [collapsed, setCollapsed] = useState(() => {
    try {
      const stored = sessionStorage.getItem(COLLAPSED_KEY);
      return stored ? JSON.parse(stored) : false;
    } catch {
      return false;
    }
  });

  useEffect(() => {
    const sync = () => {
      try {
        const stored = sessionStorage.getItem(COLLAPSED_KEY);
        setCollapsed(stored ? JSON.parse(stored) : false);
      } catch {
        setCollapsed(false);
      }
    };
    window.addEventListener('sidebar-toggle', sync);
    return () => window.removeEventListener('sidebar-toggle', sync);
  }, []);

  useEffect(() => {
    markNavigationStart(location.pathname);
  }, [location.pathname]);

  const sidebarWidth = isMobile ? '0px' : collapsed ? '4rem' : '16rem';
  const { isModuleEnabled, status: packageStatus, retry: retryPackage } = useSubscriptionPackage();
  // A signed-out visitor is sent to sign-in before any package check: the package
  // setting cannot be read without a session, and showing "availability could not be
  // confirmed" inside the application frame is misleading.
  const { session, user, loading: authLoading } = useAuth();
  const signedOut = !authLoading && !session;
  const packageBlocked = !isModuleEnabled(getModuleForPath(location.pathname));
  // While the package setting is not confirmed, a gated page is held (not redirected).
  const packagePending = packageBlocked && packageStatus === 'loading';
  const packageUnavailable = packageBlocked && packageStatus === 'error';

  // An account that must change its password sees only the password screen:
  // no menu, no header, and every other address inside the application frame
  // is sent back here, whichever guard that page uses.
  const passwordGate = forcedPasswordGate(session ? user : null, location.pathname);
  if (passwordGate === 'redirect_to_password_screen') {
    return <Navigate to={FORCED_PASSWORD_PATH} replace />;
  }
  if (passwordGate === 'password_screen_only') {
    return (
      <AppShellContext.Provider value={true}>
        <ErrorBoundary context="RouteContent">
          <Suspense fallback={<RouteContentSkeleton />}>
            <Outlet />
          </Suspense>
        </ErrorBoundary>
      </AppShellContext.Provider>
    );
  }

  return (
    <AppShellContext.Provider value={true}>
      <BreadcrumbLabelProvider>
        <div className="h-screen overflow-hidden bg-background">
          <Sidebar />
          <div className="h-screen flex flex-col transition-[padding] duration-300" style={{ paddingLeft: sidebarWidth }}>
            <Header />
            <LicenseeSwitcher />
            <main className="flex-1 overflow-y-auto p-3 sm:p-4 md:p-6">
              <div className="max-w-[1440px] mx-auto space-y-4">
                <ApplicationBreadcrumbs />
                <ActingOnBehalfOfBanner />
                <ErrorBoundary context="RouteContent">
                  <Suspense fallback={<RouteContentSkeleton />}>
                    {/* keyed by path: restarts only the CONTENT transition */}
                    {signedOut && packageBlocked ? (
                      <Navigate to={loginRedirectPath(location.pathname, location.search, location.hash)} replace />
                    ) : packagePending ? (
                      <RouteContentSkeleton />
                    ) : packageUnavailable ? (
                      <div role="alert" className="rounded-md border border-destructive/40 bg-destructive/5 p-4 text-sm space-y-2">
                        <p className="font-medium">This module's availability could not be confirmed.</p>
                        <p className="text-muted-foreground">The subscription package setting could not be read, so this page is withheld.</p>
                        <button type="button" onClick={retryPackage} className="underline text-primary">Try again</button>
                      </div>
                    ) : packageBlocked ? (
                      <Navigate to="/dashboard" replace />
                    ) : (
                      <RouteContentTransition pathname={location.pathname}>
                        <Outlet />
                      </RouteContentTransition>
                    )}
                  </Suspense>
                </ErrorBoundary>
              </div>
            </main>
          </div>
        </div>
      </BreadcrumbLabelProvider>
    </AppShellContext.Provider>

  );
}

/**
 * Subtle content-only enter transition (opacity + 3px rise, ~150ms ease-out).
 * Disabled automatically under `prefers-reduced-motion` via the CSS class.
 */
function RouteContentTransition({ pathname, children }: { pathname: string; children: React.ReactNode }) {
  useEffect(() => {
    markRouteMounted(pathname);
  }, [pathname]);
  return (
    <div key={pathname} className="route-content-enter">
      {children}
    </div>
  );
}

export default AppShell;
