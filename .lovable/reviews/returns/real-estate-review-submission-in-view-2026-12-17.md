# Review submission brought into view — 2026-12-17

- Report: on a short screen (1206x674) selecting **Review submission** on FIL-2026-000001-1579 appeared to do nothing; the review opened below the visible area.
- Change: `EntityFilingWorkspace.tsx` scrolls the opened form/review into view when a step is chosen. Presentation only; no server command, rule or record changed.
- Browser check (certification Licensee Secondary User, normal login, 1206x674): review heading and "Return submitted" notice in view after the click; **Open form** shows the submitted answers. Output: `real-estate-review-submission-in-view-browser-2026-12-17.txt`.
- Temporary membership `c547e4af-92db-4dbb-9608-e5f632db670d` re-granted and revoked again (`cert-secondary-review-scroll-regrant/-cleanup-2026-12-17.sql`); read-back REVOKED.
- Not checked: the staff Returns Queue review of this filing in a browser (no staff action taken; filing remains SUBMITTED).
