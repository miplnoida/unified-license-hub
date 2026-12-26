/* eslint-disable react-refresh/only-export-components -- helpers are kept beside the screen that owns them; this rule concerns live reload while developing only */
import React from 'react';
import { Navigate } from 'react-router-dom';
import { useAuth } from '@/contexts/AuthContext';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { AuthLoadingScreen } from '@/components/shared/AuthLoadingScreen';
import { AccessDenied } from '@/components/shared/AccessDenied';

/**
 * Page gate for the AML/CFT portfolio risk report. It states the same authority
 * the server commands `supervisory_portfolio_report` / `supervisory_portfolio_export`
 * enforce: AML/CFT supervisory view, or the enterprise cross-domain supervisory
 * view. Regulator and institution scope stay with the server, row by row.
 */
export const AML_PORTFOLIO_VIEW_MODULES = ['aml_supervision', 'supervisory_spine'] as const;

export function AmlPortfolioRoute({ children }: { children: React.ReactNode }) {
  const { user, session, loading, isFullyAuthenticated, mfaStatus } = useAuth();
  const { hasPermission, isBypassRole, isInternal, isLoading: permsLoading } = useUserDynamicPermissions();

  if (loading) return <AuthLoadingScreen />;
  if (!session) return <Navigate to="/" replace />;
  if (!user) return <AuthLoadingScreen />;
  if (!isFullyAuthenticated) {
    return mfaStatus === 'pending' ? <Navigate to="/login?mfa=required" replace /> : <AuthLoadingScreen />;
  }
  if (permsLoading) return <AuthLoadingScreen />;
  if (isBypassRole) return <>{children}</>;
  if (!isInternal) return <AccessDenied />;

  return AML_PORTFOLIO_VIEW_MODULES.some((m) => hasPermission(m, 'view')) ? <>{children}</> : <AccessDenied />;
}

export default AmlPortfolioRoute;
