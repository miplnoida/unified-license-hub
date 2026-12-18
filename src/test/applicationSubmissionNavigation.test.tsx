import { describe, it, expect, vi } from 'vitest';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { QueryClient } from '@tanstack/react-query';
import { MemoryRouter, Route, Routes, useNavigate } from 'react-router-dom';
import { readFileSync } from 'node:fs';
import { returnToApplicationsAfterSubmission } from '@/lib/applicationSubmissionNavigation';

describe('Applicant submission navigation', () => {
  it('leaves the edit screen before refreshing application and dashboard data', () => {
    const client = new QueryClient();
    const events: string[] = [];
    const invalidate = vi.spyOn(client, 'invalidateQueries').mockImplementation(async () => { events.push('refresh'); });
    const navigate = vi.fn(() => { events.push('navigate'); });
    returnToApplicationsAfterSubmission(navigate, client);
    expect(navigate).toHaveBeenCalledWith('/applications', { replace: true });
    expect(events).toEqual(['navigate', 'refresh', 'refresh', 'refresh']);
    for (const key of ['applications', 'pre-licensee-applications', 'applicant-metrics']) {
      expect(invalidate).toHaveBeenCalledWith({ queryKey: [key] });
    }
  });

  it('does not report a successful submission as failed when list refresh fails', async () => {
    const client = new QueryClient();
    vi.spyOn(client, 'invalidateQueries').mockRejectedValue(new Error('Unavailable'));
    const warning = vi.spyOn(console, 'warn').mockImplementation(() => {});
    const navigate = vi.fn();
    expect(() => returnToApplicationsAfterSubmission(navigate, client)).not.toThrow();
    await waitFor(() => expect(warning).toHaveBeenCalledOnce());
    expect(navigate).toHaveBeenCalledWith('/applications', { replace: true });
    warning.mockRestore();
  });

  it.each([true, false])('replaces the submission page only after success (%s)', async (success) => {
    const client = new QueryClient();
    function Submission() {
      const navigate = useNavigate();
      return <button onClick={() => { if (success) returnToApplicationsAfterSubmission(navigate, client); }}>Submit Application</button>;
    }
    function List() {
      const navigate = useNavigate();
      return <><h1>Applications</h1><button onClick={() => navigate(-1)}>Back</button></>;
    }
    render(<MemoryRouter initialEntries={['/dashboard', '/applications/a/continue']} initialIndex={1}>
      <Routes>
        <Route path="/dashboard" element={<h1>Dashboard</h1>} />
        <Route path="/applications/a/continue" element={<Submission />} />
        <Route path="/applications" element={<List />} />
      </Routes>
    </MemoryRouter>);
    fireEvent.click(screen.getByRole('button', { name: 'Submit Application' }));
    if (success) {
      expect(await screen.findByRole('heading', { name: 'Applications' })).toBeInTheDocument();
      fireEvent.click(screen.getByRole('button', { name: 'Back' }));
      expect(await screen.findByRole('heading', { name: 'Dashboard' })).toBeInTheDocument();
    } else {
      expect(screen.getByRole('button', { name: 'Submit Application' })).toBeInTheDocument();
      expect(screen.queryByRole('heading', { name: 'Applications' })).not.toBeInTheDocument();
    }
  });

  it.each(['NewApplication', 'ApplicationForms', 'PostLicenseApplicationForms', 'applications/ApplicationDetail'])(
    'wires %s successful submissions to the shared list redirect after error checks', (page) => {
      const source = readFileSync(`src/pages/${page}.tsx`, 'utf8');
      const handlers = page === 'applications/ApplicationDetail' ? ['handleSubmit', 'handleResubmit'] :
        [page === 'NewApplication' ? 'handleFinalSubmit' : 'handleSubmitApplication'];
      for (const handler of handlers) {
        const start = source.indexOf(`const ${handler} = async`);
        const end = source.indexOf('\n  };', start);
        const body = source.slice(start, end);
        expect(body).toContain("supabase.functions.invoke('verify-and-submit'");
        expect(body.indexOf('returnToApplicationsAfterSubmission(navigate, queryClient)')).toBeGreaterThan(body.indexOf('if (data?.error)'));
        expect(body).not.toContain('?submitted=1');
        if (page === 'applications/ApplicationDetail') expect(body).toContain('if (isInternal) loadData();');
      }
    },
  );
});