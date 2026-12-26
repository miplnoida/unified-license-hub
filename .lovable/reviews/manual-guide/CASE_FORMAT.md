# How to write the case files

One JSON file per module: `cases/<module>.json`, a list with one object per test case of `OLRAS_Master_Certification-E3_v26.xlsx` > Test Cases (/mnt/documents), in workbook order, none skipped:

{"id":"T01-01-A","title":"short plain title","run":"RUN | HOLD","hold_reason":"only when HOLD: what it waits for",
 "login":["email used, in order of use"],"before":["what must exist first, with the exact record reference and where to see it"],
 "steps":["numbered actions: menu path, page address, exact button and field names as on the screen"],
 "values":[["Exact field label","exact value to type or choose"]],
 "files":["sample file names from the ZIP, when an upload is needed"],
 "expect":["what must be visible for the case to be OK"],"not_ok":["what would make it Not OK"],"after":["clean-up or what the next case needs"]}

Rules
- Every case is independently runnable by a person who has never used the system. No "see case X" instead of steps; naming the case whose result is needed is fine under "before".
- Field labels, buttons, menu names and messages are copied from the source code or the notes, never guessed. If you cannot confirm one, describe the place in words and add "(name to confirm)" - keep these rare.
- Every form step has every mandatory field in "values", with a realistic Caribbean example value. Never use the words test, dummy, demo, sample or fictional in a value. Dates are yyyy-mm-dd and valid on the planned test day (28-30 December 2026); issue unique names with a visible running number where a repeat would be refused.
- Only the test regulator QA-B1 and test institutions/accounts may be changed. Never a genuine institution, never module 11 (AML/CFT: all HOLD, "waiting for the owner's AML/CFT approval").
- HOLD also: backup and recovery, 20-user performance, anything needing real email delivery to an outside person, or an owner decision named in the notes. Say so plainly.
- Negative cases say exactly what wrong value to type and the exact message expected.
- Never write a password. Say "the shared testing password you were given separately".
- New since the notes were written: sign-in is only possible on the app's own sign-in page; five wrong passwords lock for 15 minutes; an institution user or employee created by staff sets their own password from an emailed link (test addresses ending @qa.olras.invalid keep the temporary password typed by staff); reset links only set a password; registration never says whether an email is already registered; annual plan and the examination lists open again.
- Plain English, short sentences, no developer words (route, component, API, RLS, RPC, payload, backend).
