# src
- Print/export windows built from strings escape every record value with `escapeHtml` (`src/lib/licensing/decisionDocuments.ts`) — so stored text is never run as page markup.
- The New Application wizard is one keyed instance per bound application (`NewApplication` wrapper rebuilds it when the URL stops naming that application) and a form save sends only the active form's answers — so stale IDs, selections or in-memory answers never reach another application.
