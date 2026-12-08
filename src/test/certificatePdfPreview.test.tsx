import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { afterEach, expect, it, vi } from 'vitest';
import { DecisionDocumentPreview } from '@/components/applications/DecisionDocumentPreview';

const check = vi.hoisted(() => ({ viewer: vi.fn(), invoke: vi.fn() }));
vi.mock('@/components/documents/PdfDocumentPreview', () => ({ PdfDocumentPreview: ({ url }: { url: string }) => { check.viewer(url); return null; } }));
vi.mock('@/contexts/SiteSettingsContext', () => ({ useSiteSettings: () => ({ general: {}, branding: {} }) }));
vi.mock('@/contexts/RegulatorContext', () => ({ useRegulator: () => ({ activeRegulator: null }) }));
vi.mock('@/hooks/useLicenseExpiryConfig', () => ({ useLicenseExpiryConfig: () => ({ data: null }) }));
vi.mock('@/integrations/supabase/client', () => {
  const chain: Record<string, unknown> = {};
  for (const method of ['select', 'eq', 'not', 'order', 'limit']) chain[method] = () => chain;
  chain.maybeSingle = () => Promise.resolve({ data: null, error: null });
  chain.then = (resolve: (value: unknown) => unknown) => Promise.resolve({ data: [], error: null }).then(resolve);
  return { supabase: { from: () => chain, functions: { invoke: check.invoke } } };
});
afterEach(() => { cleanup(); vi.restoreAllMocks(); vi.unstubAllGlobals(); });

it('uses the PDF renderer for the generated draft without issuing or altering a certificate', async () => {
  check.invoke.mockResolvedValue({ data: { pdf_base64: btoa('%PDF-1.4'), filename: 'draft-certificate.pdf' }, error: null });
  const blobUrl = vi.fn().mockReturnValue('blob:http://localhost/draft-certificate');
  vi.stubGlobal('URL', class extends URL {
    static createObjectURL = blobUrl;
    static revokeObjectURL = vi.fn();
  });
  render(<DecisionDocumentPreview applicationId="application-1" applicationNumber="APP-1" applicantName="Harbour Ltd" licenseType="Credit union" submittedAt={null} applicationStatus="approved" />);
  const tab = screen.getByRole('tab', { name: 'Licence certificate' });
  fireEvent.mouseDown(tab, { button: 0, ctrlKey: false });
  fireEvent.click(tab);
  fireEvent.click(await screen.findByRole('button', { name: 'Generate draft PDF' }));
  await waitFor(() => expect(check.viewer).toHaveBeenCalledWith('blob:http://localhost/draft-certificate'));
  expect(check.invoke).toHaveBeenCalledTimes(1);
  expect(check.invoke).toHaveBeenCalledWith('preview-decision-documents', { body: { application_id: 'application-1', outcome: 'approve', conditions: [] } });
  expect(blobUrl).toHaveBeenCalledWith(expect.any(Blob));
  const download = screen.getByRole('link', { name: 'Download PDF' });
  expect(download.getAttribute('href')).toBe('blob:http://localhost/draft-certificate');
  expect(download.getAttribute('download')).toBe('draft-certificate.pdf');
});