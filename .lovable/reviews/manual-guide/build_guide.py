#!/usr/bin/env python3
"""Build the manual testing guide book (Word) from the case files.

  python3 .lovable/reviews/manual-guide/build_guide.py [output.docx]

Reads cases/<module>.json only. Every case in the workbook must have a file; the checker
(check_cases.py) must report 0 problems before the document is worth handing to a tester.
"""
import json
import sys
from datetime import date
from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.shared import Pt, RGBColor

ROOT = Path(__file__).resolve().parent
CASES = ROOT / 'cases'
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('/mnt/documents/OLRAS_Manual_Testing_Guide_Book.docx')

MODULES = {
    '01': 'Configuration & master data',
    '02': 'Identity, access & organisation',
    '03': 'Registration & Entity 360',
    '04': 'Pre-licensing & new licence',
    '05': 'Fit & Proper',
    '06': 'Licence lifecycle & post-licensing',
    '07': 'Licensee portal & public services',
    '08': 'Fees, payments & reconciliation',
    '09': 'Returns & regulatory obligations',
    '10': 'Prudential supervision',
    '11': 'AML/CFT risk-based supervision',
    '12': 'Supervisory planning & thematic reviews',
    '13': 'Examination & inspection',
    '14': 'Findings, remediation & actions',
    '15': 'Complaints, investigations & enforcement',
    '16': 'Correspondence, notifications & SLA',
    '17': 'Documents & evidence platform',
    '18': 'Dashboards, reports & intelligence',
    '19': 'Workflow, assignment & platform operations',
}

# Monday 28, Tuesday 29, Wednesday 30 December 2026. The team is not available on the weekend.
DAY = {
    '01': 'Monday 28 December', '05': 'Monday 28 December', '10': 'Monday 28 December',
    '12': 'Monday 28 December', '13': 'Monday 28 December', '14': 'Monday 28 December',
    '15': 'Monday 28 December',
    '02': 'Tuesday 29 December', '03': 'Tuesday 29 December', '04': 'Tuesday 29 December',
    '06': 'Tuesday 29 December', '07': 'Tuesday 29 December', '08': 'Tuesday 29 December',
    '09': 'Wednesday 30 December', '11': 'Wednesday 30 December', '16': 'Wednesday 30 December',
    '17': 'Wednesday 30 December', '18': 'Wednesday 30 December', '19': 'Wednesday 30 December',
}

NAVY = RGBColor(0x11, 0x2A, 0x46)
GREEN = RGBColor(0x1E, 0x6B, 0x4A)
RED = RGBColor(0x9B, 0x2C, 0x2C)


def load(module: str) -> list[dict]:
    path = CASES / f'{module}.json'
    if not path.exists():
        return []
    return json.loads(path.read_text())


def heading(doc: Document, text: str, level: int, color=NAVY, size: int | None = None):
    h = doc.add_heading('', level=level)
    run = h.add_run(text)
    run.font.color.rgb = color
    if size:
        run.font.size = Pt(size)
    return h


def label_value(doc: Document, label: str, lines: list[str], color=None):
    if not lines:
        return
    p = doc.add_paragraph()
    run = p.add_run(label)
    run.bold = True
    run.font.size = Pt(9.5)
    for line in lines:
        body = doc.add_paragraph(str(line), style='List Bullet')
        body.paragraph_format.space_after = Pt(2)
        for r in body.runs:
            r.font.size = Pt(9.5)
            if color:
                r.font.color.rgb = color


def values_table(doc: Document, values: list):
    table = doc.add_table(rows=1, cols=2)
    table.style = 'Light Grid Accent 1'
    table.alignment = WD_TABLE_ALIGNMENT.LEFT
    head = table.rows[0].cells
    head[0].text = 'Field on the screen'
    head[1].text = 'Value to enter or choose'
    for cell in head:
        for p in cell.paragraphs:
            for r in p.runs:
                r.bold = True
                r.font.size = Pt(9)
    for pair in values:
        if not isinstance(pair, (list, tuple)) or len(pair) != 2:
            continue
        cells = table.add_row().cells
        cells[0].text = str(pair[0])
        cells[1].text = str(pair[1])
        for cell in cells:
            for p in cell.paragraphs:
                for r in p.runs:
                    r.font.size = Pt(9)
    doc.add_paragraph()


def result_box(doc: Document):
    table = doc.add_table(rows=1, cols=3)
    table.style = 'Light Grid Accent 1'
    cells = table.rows[0].cells
    cells[0].text = 'OK / Not OK'
    cells[1].text = 'What you saw'
    cells[2].text = 'Tester and date'
    for cell in cells:
        for p in cell.paragraphs:
            for r in p.runs:
                r.bold = True
                r.font.size = Pt(8.5)
        cell.paragraphs[0].add_run('\n\n')
    doc.add_paragraph()


def main():
    doc = Document()
    style = doc.styles['Normal']
    style.font.name = 'Inter'
    style.font.size = Pt(10)

    title = doc.add_paragraph()
    title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = title.add_run('OLRAS\nManual Testing Guide Book')
    run.bold = True
    run.font.size = Pt(26)
    run.font.color.rgb = NAVY

    sub = doc.add_paragraph()
    sub.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = sub.add_run('Step-by-step checks for every case in the master certification workbook\n'
                      f'Prepared {date.today().isoformat()} for testing on 28, 29 and 30 December 2026')
    run.font.size = Pt(11)
    run.font.color.rgb = GREEN

    doc.add_page_break()

    heading(doc, 'How to use this guide', 1)
    for line in [
        'Work through the cases in the order they appear. Each one is written so a person who has '
        'never used the system can complete it without asking anyone.',
        'Sign in only on the application\u2019s own sign-in page. Five wrong passwords lock the account '
        'for 15 minutes.',
        'Never write a password in this book or in a screenshot. Use the shared testing password you '
        'were given separately.',
        'Only the QA-B1 test regulator and its test institutions, accounts and records may be changed. '
        'Never touch a genuine institution.',
        'Enter the values exactly as printed. Dates are yyyy-mm-dd and are valid on the day you test.',
        'Where a case asks for a file, use the file from the sample pack '
        '(OLRAS_Manual_Testing_Sample_Files.zip). Files marked to refuse must be refused.',
        'For each case, fill in the small table at the end: OK or Not OK, what you actually saw, '
        'your name and the date. Do not mark a case OK because it looks right.',
        'If a case cannot be run today it is marked "On hold" with the reason. Do not substitute a '
        'different check.',
    ]:
        doc.add_paragraph(line, style='List Bullet')

    heading(doc, 'Where the codes come from', 1)
    doc.add_paragraph(
        'A few cases need a real registration code or password-reset link. Those go to one inbox only, '
        'anisha.k@mishainfotech.com, and Anisha reads the code out to the tester. No other address may '
        'receive a test email.'
    )

    heading(doc, 'The schedule', 1)
    table = doc.add_table(rows=1, cols=3)
    table.style = 'Light Grid Accent 1'
    for cell, text in zip(table.rows[0].cells, ['Day', 'Modules', 'Cases']):
        cell.text = text
        for p in cell.paragraphs:
            for r in p.runs:
                r.bold = True
    for day in ['Monday 28 December', 'Tuesday 29 December', 'Wednesday 30 December']:
        mods = sorted(m for m, d in DAY.items() if d == day)
        count = sum(len(load(m)) for m in mods)
        cells = table.add_row().cells
        cells[0].text = day
        cells[1].text = ', '.join(mods)
        cells[2].text = str(count)

    doc.add_page_break()

    total = held = 0
    for module in sorted(MODULES):
        cases = load(module)
        heading(doc, f'Module {module} \u2014 {MODULES[module]}', 1)
        if not cases:
            doc.add_paragraph('Not written yet.').runs[0].font.color.rgb = RED
            continue
        doc.add_paragraph(f'Planned for {DAY.get(module, "not scheduled")}. '
                          f'{len(cases)} cases.', style='Intense Quote')
        for case in cases:
            total += 1
            hold = case.get('run') == 'HOLD'
            if hold:
                held += 1
            head = doc.add_heading('', level=3)
            run = head.add_run(f"{case['id']}  {case.get('title', '')}")
            run.font.color.rgb = RED if hold else NAVY
            if hold:
                p = doc.add_paragraph()
                r = p.add_run('ON HOLD \u2014 ' + case.get('hold_reason', 'no reason given'))
                r.bold = True
                r.font.color.rgb = RED
                result_box(doc)
                continue

            label_value(doc, 'Sign in as', case.get('login', []))
            label_value(doc, 'Before you start', case.get('before', []))
            label_value(doc, 'Steps', [f'{i}. {s}' for i, s in enumerate(case.get('steps', []), 1)])
            values = case.get('values', [])
            if values:
                p = doc.add_paragraph()
                p.add_run('Values to enter').bold = True
                values_table(doc, values)
            elif case.get('no_values_reason'):
                doc.add_paragraph('Nothing to type \u2014 ' + case['no_values_reason'])
            if case.get('files'):
                label_value(doc, 'Files to upload', case['files'])
            label_value(doc, 'OK when', case.get('expect', []), GREEN)
            label_value(doc, 'Not OK when', case.get('not_ok', []), RED)
            label_value(doc, 'After this case', case.get('after', []))
            result_box(doc)

    doc.add_page_break()
    heading(doc, 'Summary', 1)
    doc.add_paragraph(f'{total} cases written, {held} on hold, {total - held} to run.')

    OUT.parent.mkdir(parents=True, exist_ok=True)
    doc.save(OUT)
    print(json.dumps({'cases': total, 'held': held, 'output': str(OUT)}))


if __name__ == '__main__':
    main()
