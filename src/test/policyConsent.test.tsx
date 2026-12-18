import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { MemoryRouter } from 'react-router-dom';
import { ReviewAcknowledgement } from '@/components/applications/ReviewAcknowledgement';
import {
  POLICY_CONSENT_REQUIRED_MESSAGE,
  POLICY_CONSENT_UNAVAILABLE_MESSAGE,
  declarationCoveredByPolicyConsent,
  policyConsentIsCurrent,
} from '@/lib/policyConsent';

const published: Record<string, unknown> = {};
const rpc = vi.fn(async (_name: string, args: { _page_key: string }) => ({ data: published[args._page_key] ?? null, error: null }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: (...a: [string, { _page_key: string }]) => rpc(...a) } }));

const page = (key: string, title: string, version: number, html: string) => ({
  page_key: key, title, version_number: version, published_at: '2026-12-15T05:16:03Z', content_html: html,
});

function renderReview(onAcknowledge = vi.fn(), kind: 'registration' | 'application' = 'application') {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <QueryClientProvider client={client}>
      <MemoryRouter>
      <ReviewAcknowledgement mode="readonly" sections={[]} onAcknowledge={onAcknowledge} acknowledged policyConsent={kind} proceedLabel="Submit" />
      </MemoryRouter>
    </QueryClientProvider>,
  );
  return onAcknowledge;
}

describe('Terms & Conditions and Privacy Policy consent', () => {
  beforeEach(() => {
    rpc.mockClear();
    published.terms_conditions = page('terms_conditions', 'Terms & Conditions', 3, '<p>Published terms text</p>');
    published.privacy_policy = page('privacy_policy', 'Privacy Policy', 2, '<p>Published privacy text</p>');
  });

  it('starts unticked and refuses submission with the inline message until consent is given', async () => {
    const submit = renderReview();
    const box = await screen.findByRole('checkbox', { name: /I have read and agree to the Terms & Conditions and acknowledge the Privacy Policy applicable to this application\./ });
    await waitFor(() => expect(box).not.toBeDisabled());
    expect(box).not.toBeChecked();

    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(submit).not.toHaveBeenCalled();
    expect(screen.getByRole('alert')).toHaveTextContent(POLICY_CONSENT_REQUIRED_MESSAGE);

    fireEvent.click(box);
    expect(screen.queryByRole('alert')).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(submit).toHaveBeenCalledTimes(1);
  });

  it('opens the published document with its version and date, and closing it never ticks the box', async () => {
    renderReview();
    const box = await screen.findByRole('checkbox', { name: /I have read and agree/ });
    fireEvent.click(screen.getByRole('button', { name: 'Terms & Conditions' }));
    const dialog = await screen.findByRole('dialog');
    await waitFor(() => expect(dialog).toHaveTextContent('Published terms text'));
    expect(dialog).toHaveTextContent('Version 3 · Published 2026-12-15');
    const closeButtons = within(dialog).getAllByRole('button', { name: 'Close' });
    fireEvent.click(closeButtons[closeButtons.length - 1]);
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
    expect(box).not.toBeChecked();
  });

  it('opens registration policies in new tabs without a modal or changing consent', async () => {
    renderReview(vi.fn(), 'registration');
    const box = await screen.findByRole('checkbox', { name: /acknowledge the Privacy Policy\s*\.$/ });
    await waitFor(() => expect(box).not.toBeDisabled());
    for (const [name, path] of [['Terms & Conditions', '/terms-and-conditions'], ['Privacy Policy', '/privacy-policy']]) {
      const link = screen.getByRole('link', { name });
      expect(link).toHaveAttribute('href', path);
      expect(link).toHaveAttribute('target', '_blank');
      expect(link).toHaveAttribute('rel', 'noopener noreferrer');
      fireEvent.click(link);
      expect(screen.queryByRole('dialog')).toBeNull();
      expect(box).not.toBeChecked();
    }
    fireEvent.click(box);
    fireEvent.click(screen.getByRole('link', { name: 'Privacy Policy' }));
    expect(box).toBeChecked();
  });

  it('blocks consent and submission while a document is not published', async () => {
    published.privacy_policy = null;
    const submit = renderReview();
    expect(await screen.findByText(POLICY_CONSENT_UNAVAILABLE_MESSAGE)).toBeInTheDocument();
    expect(screen.getByRole('checkbox', { name: /I have read and agree/ })).toBeDisabled();
    fireEvent.click(screen.getByRole('button', { name: 'Submit' }));
    expect(submit).not.toHaveBeenCalled();
  });

  it('treats consent for an earlier version as no longer current', () => {
    expect(policyConsentIsCurrent({ terms: 3, privacy: 2 }, { terms: 3, privacy: 2 })).toBe(true);
    expect(policyConsentIsCurrent({ terms: 3, privacy: 2 }, { terms: 4, privacy: 2 })).toBe(false);
    expect(policyConsentIsCurrent(null, { terms: 3, privacy: 2 })).toBe(false);
  });

  it('does not ask again in a declaration that only covers these two documents', () => {
    expect(declarationCoveredByPolicyConsent({ label: 'I agree to the  terms & conditions', linkLabel: 'Terms & Conditions' })).toBe(true);
    expect(declarationCoveredByPolicyConsent({ label: 'I agree to the Privacy Policy' })).toBe(true);
    expect(declarationCoveredByPolicyConsent({ label: 'I agree to the Data Protection Notice', linkLabel: 'Data Protection Notice' })).toBe(false);
    expect(declarationCoveredByPolicyConsent({ label: 'I confirm the information is accurate' })).toBe(false);
  });
});
