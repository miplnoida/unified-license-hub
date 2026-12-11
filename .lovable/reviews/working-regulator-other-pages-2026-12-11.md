# Working Regulator on the other admin pages — review

Read-only review of the 13 pages that still show the Working Regulator banner. Nothing was changed.

## Why the banner is there
On these pages the banner is not an access check. It picks which regulator's records the page lists and, on some pages, which regulator a new record is saved under. The server still decides who may read or save.

## What each page uses it for

### Group A — only narrows the sector choices (5 pages)
Return Configurations, Late Fees, Due Date Management, Cutoff Configuration, Licence Expiry & Renewal.
The selection only shortens the Sector / Sub-sector / Category choices. No record is saved under it.
Removing it: show every sector the user may read, each labelled with its regulator. Low risk.

### Group B — narrows the list shown (3 pages)
Form Management, Pre-Licence Forms, Post-Licence Forms.
The form list shows only the selected regulator's forms (plus shared ones). Sector choices are already unfiltered.
Removing it: list every form the user may read, with a Regulator column and an optional filter, as Approval Workflows now does. Low to medium risk.

### Group C — decides who owns a new record (5 pages)
- Master Configuration: lists follow the selection; sector import saves under it; the Add Sector dialog already has its own Regulator field.
- Form Builder: a form takes its sector's regulator; the selection is only the fallback when no sector is chosen.
- Licence Action Forms: duplicate check and save use the selection.
- Return Configuration (legacy): list and save use the selection.
- Fee Management: lists, sector choices, duplicate check and save use the selection.
Removing it: each create/edit dialog needs its own required Regulator field (only regulators the user may manage), as New Workflow now has; lists show all readable records with a Regulator column. Medium risk; Fee Management is the largest.

## Conflict found
The owner decision of 2026-12-07 says configuration lists must never be narrowed by a remembered regulator. Groups A, B and most of C still narrow them. The banner made the narrowing visible but did not remove it.

## Suggested order
1. Group A and B (lists and choices only, no ownership change).
2. Group C one page at a time, Fee Management last.
Existing records keep their regulator in every case. No database change is expected; server rules stay as they are.

## Not checked
- Signed-in behaviour of any of these pages (no approved QA session).
- Live server rules for each table were not queried; Group C needs that check per page before its dialog changes.
