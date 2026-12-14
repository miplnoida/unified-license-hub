import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';

const migration = readFileSync('.lovable/reviews/applications/submitted-paid-restrictions.sql', 'utf8');
const submission = readFileSync('.lovable/reviews/applications/preserve-submission-bookkeeping.sql', 'utf8');
const routes = readFileSync('src/routes/dashboardRoutes.tsx', 'utf8');

describe('application restriction command contracts', () => {
  it('locks completed and offline-declared payments, not every payment attempt', () => {
    expect(migration).toContain("('completed','success','paid','verified','pending_verification')");
    expect(migration).not.toContain("'pending','initiated'");
  });
  it('protects cancellation and draft deletion before their original changes', () => {
    expect(migration).toContain("public.cancel_application(uuid,text)");
    expect(migration).toContain("public.application_delete_draft(uuid)");
    expect(migration.match(/->>'can_cancel'/g)?.length).toBeGreaterThanOrEqual(2);
  });
  it('allows only navigation/declaration metadata on paid drafts', () => {
    expect(migration).toContain("AND _license_type IS NULL AND _regulator_id IS NULL");
    expect(migration).toContain("NOT EXISTS (SELECT 1 FROM jsonb_object_keys(_data)");
    expect(migration).toContain("'wizard_step','wizard_updated_at','last_active_form_template_id','completed_steps','review_confirmed_at','review_reconfirm_required'");
  });
  it('preserves the trusted final submission path', () => {
    expect(submission).toContain("app.workflow_mutation_context");
    expect(submission).toContain("=''trusted''");
    expect(submission).toContain('tg_form_responses_application_lock');
  });
  it('locks initial and post-licence form responses and exact document references', () => {
    expect(migration).toContain("OLD.entity_type IN ('application','post_license_application')");
    expect(migration).toContain("NEW.entity_type IN ('application','post_license_application')");
    expect(migration).toContain("('application','post_license_application','form_field')");
    expect(migration).toContain('ON public.documents');
    expect(migration).toContain('ON public.file_uploads');
    expect(migration).toContain('FOR UPDATE');
  });
  it('does not change withdrawal, refund or payment commands', () => {
    expect(migration).not.toContain('FUNCTION public.withdraw_application');
    expect(migration).not.toContain('UPDATE public.payments');
    expect(migration).not.toContain('DELETE FROM public.payments');
    expect(migration).not.toContain('FUNCTION public.payment_refund');
  });
  it('guards every edit route, including drafts opened through new-application URLs', () => {
    for (const path of ['/applications/new', '/pre-license/new', '/applications/:id/continue', '/applications/:applicationId/forms', '/post-licensee/applications/:applicationId/forms']) {
      const line = routes.split('\n').find(line => line.includes(`path="${path}"`));
      expect(line).toContain('<ApplicationEditGate>');
    }
  });
});