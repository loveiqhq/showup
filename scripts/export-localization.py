"""Export current translation material; does not add runtime localization.

Run from any directory: python scripts/export-localization.py
Requires openpyxl for the Excel copy. CSV exports use only the standard library.
The screen-text sheet is a heuristic review inventory, not a complete UI catalog.
"""

import csv
import json
import math
from pathlib import Path
import plistlib
import re
import subprocess
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "localization"
IOS = ROOT / "mobile/welcome-screen/ios-app/ShowUpWelcome"
ANDROID = ROOT / "mobile/welcome-screen/android-preview-project/app/src/main"
HEADERS = ["Reference", "English", "German", "Platform", "Kind", "Source", "Notes"]


def relative(path):
    return path.relative_to(ROOT).as_posix()


def source_at(path, text, offset):
    return f"{relative(path)}:{text.count(chr(10), 0, offset) + 1}"


def scan(text):
    """Find strings outside comments; preserve offsets for source references.

    Consume interpolations as part of the outer string, including nested quoted
    expressions. Return source spelling, so format placeholders survive export.
    """
    def quoted(start):
        delimiter = '"""' if text.startswith('"""', start) else '"'
        pos = start + len(delimiter)
        while pos < len(text):
            if text.startswith(delimiter, pos):
                return pos + len(delimiter), text[start + len(delimiter):pos]
            if text.startswith('\\(', pos) or text.startswith('${', pos):
                closer = ')' if text[pos] == '\\' else '}'
                opener = '(' if closer == ')' else '{'
                depth = 1
                pos += 2
                while pos < len(text) and depth:
                    if text[pos] == '"':
                        pos = quoted(pos)[0]
                        continue
                    if text[pos] == opener:
                        depth += 1
                    elif text[pos] == closer:
                        depth -= 1
                    pos += 1
                continue
            if text[pos] == '\\' and delimiter == '"':
                pos += 2
            else:
                pos += 1
        raise ValueError(f"Unclosed string at character {start}")

    strings = []
    clean = list(text)
    pos = 0
    while pos < len(text):
        start = pos
        if text.startswith('//', pos):
            end = text.find('\n', pos)
            pos = len(text) if end < 0 else end
        elif text.startswith('/*', pos):
            depth = 1
            pos += 2
            while pos < len(text) and depth:
                if text.startswith('/*', pos):
                    depth += 1
                    pos += 2
                elif text.startswith('*/', pos):
                    depth -= 1
                    pos += 2
                else:
                    pos += 1
        elif text[pos] == '"':
            end, raw = quoted(pos)
            strings.append((pos, end, raw))
            pos = end
            continue
        else:
            pos += 1
            continue
        for index in range(start, pos):
            if clean[index] != '\n':
                clean[index] = ' '
    return strings, ''.join(clean)


def decode(raw):
    # Decode source escapes without mangling typographic apostrophes or accents.
    raw = re.sub(r'\\u\{([0-9a-fA-F]+)\}', lambda m: chr(int(m[1], 16)), raw)
    raw = re.sub(r'\\u([0-9a-fA-F]{4})', lambda m: chr(int(m[1], 16)), raw)
    escapes = {'n': '\n', 'r': '\r', 't': '\t', '"': '"', '\\': '\\', '$': '$', '0': '\0'}
    return re.sub(r'\\([nrt"\\$0])', lambda m: escapes[m[1]], raw)


def row(reference, english, platform, kind, source, notes='', german=''):
    return [reference, english, german, platform, kind, source, notes]


def copy_rows():
    rows = []
    for platform, folder, pattern in [('iOS', IOS, '*Copy.swift'), ('Android', ANDROID / 'java', '*Copy.kt')]:
        for path in sorted(folder.rglob(pattern)):
            text = path.read_text(encoding='utf-8')
            strings, clean = scan(text)
            declarations = list(re.finditer(
                r'^    (?:(?:static\s+(?:let|func))|(?:(?:const\s+)?val)|fun)\s+(\w+)',
                clean, re.MULTILINE))
            for index, declaration in enumerate(declarations):
                end = declarations[index + 1].start() if index + 1 < len(declarations) else len(text)
                values = [s for s in strings if declaration.end() <= s[0] < end]
                merged = []
                for start, stop, raw in values:
                    if merged and re.fullmatch(r'\s*\+\s*', clean[merged[-1][1]:start]):
                        merged[-1] = (merged[-1][0], stop, merged[-1][2] + raw)
                    else:
                        merged.append((start, stop, raw))
                member = declaration[1]
                for part, (start, _, raw) in enumerate(merged, 1):
                    value = decode(raw)
                    if not value.strip():
                        continue
                    if re.fullmatch(r'\{[^{}]+\}', value):
                        continue  # Placeholder definitions, not displayed copy.
                    suffix = f' [part {part}]' if len(merged) > 1 else ''
                    notes = 'Existing code member; no language lookup. Preserve placeholders and spaces.'
                    kind = 'English copy'
                    if len(merged) > 1:
                        kind = 'Copy fragment / styling text'
                        notes += ' Translate with the other parts of this member; fragments may need restructuring.'
                    if re.search(r'bold|emphasis', member, re.IGNORECASE):
                        notes += ' Styling substring: must match the translated parent sentence.'
                    rows.append(row(f'{path.stem}.{member}{suffix}', value, platform, kind,
                                    source_at(path, text, start), notes))
    return rows


def screen_rows():
    """Likely text outside *Copy files. Review before treating it as UI copy."""
    grouped = {}
    for platform, folder, pattern in [('iOS', IOS, '*.swift'), ('Android', ANDROID / 'java', '*.kt')]:
        for path in sorted(folder.rglob(pattern)):
            if path.stem.endswith(('Copy', 'Samples', 'Previews')) or path.stem.startswith(('Dev', 'Debug')):
                continue
            text = path.read_text(encoding='utf-8')
            strings, _ = scan(text)
            # Exclude standalone previews appended to production files.
            preview = re.search(r'(?m)^\s*(?:#Preview\b|@Preview\b)', text)
            limit = preview.start() if preview else len(text)
            for start, _, raw in strings:
                if start >= limit:
                    continue
                value = decode(raw)
                if not re.search(r'[A-Za-z]', value) or not value.strip():
                    continue
                # Exclude identifiers, routes, assets, formats, and interpolation-only strings.
                if re.fullmatch(r'[a-z0-9_.:/%+@{}$()\\\-]+', value):
                    continue
                if re.fullmatch(r'(?:\\\([^)]*\)|\$\{[^}]*\}|\$\w+|[^A-Za-z])*', value):
                    continue
                if re.search(r'https?://|^showup[-:]|^[\w.]+\.(?:png|jpg|ttf|json)$', value):
                    continue
                if not re.search(r'\s', value) and (re.search(r'[a-z][A-Z]|[_.:/]', value) or value.isupper()):
                    continue
                line_start = text.rfind('\n', 0, start) + 1
                context = text[line_start:start].strip()
                if re.search(r'assert|precondition|fatalError|require\(|check\(|logger\.|Log\.|print\(|println\(', context):
                    continue
                key = (platform, value)
                entry = grouped.setdefault(key, {'sources': [], 'contexts': []})
                entry['sources'].append(source_at(path, text, start))
                if context and context not in entry['contexts']:
                    entry['contexts'].append(context[:120])
    rows = []
    for (platform, value), entry in grouped.items():
        rows.append(row(entry['sources'][0], value, platform, 'Hardcoded candidate — review',
                        '\n'.join(entry['sources']),
                        'No localization key. Heuristic inventory; may include internal strings or examples. '
                        'Same text is grouped within each platform. Context: ' + ' | '.join(entry['contexts'][:3])))
    return rows


def notification_rows():
    # Execute the existing pure catalog in memory, including conditional branches.
    script = r'''
const fs = require('fs');
const ts = require('typescript');
const source = fs.readFileSync('src/modules/notifications/messages/catalog.ts', 'utf8');
const compiled = ts.transpileModule(source + '\nexport { CATALOG };', {
  compilerOptions: { module: ts.ModuleKind.CommonJS }
}).outputText;
const loaded = { exports: {} };
new Function('module', 'exports', 'require', compiled)(loaded, loaded.exports, require);
const full = Object.fromEntries(['time','venue','name','deadline','code','detail','title','body'].map(k => [k, '{'+k+'}']));
const rows = [];
for (const type of Object.keys(loaded.exports.CATALOG)) {
  const seen = new Set();
  for (const [variant, params] of [['parameters present', full], ['optional parameters absent', { time:'{time}', deadline:'{deadline}', code:'{code}' }]]) {
    const en = loaded.exports.renderMessage(type, 'en', params);
    const de = loaded.exports.renderMessage(type, 'de', params);
    for (const field of ['title','body']) {
      const signature = JSON.stringify([field,en[field],de[field]]);
      if (!seen.has(signature)) rows.push({type,field,variant,en:en[field],de:de[field]});
      seen.add(signature);
    }
  }
}
process.stdout.write(JSON.stringify(rows));
'''
    result = subprocess.run(['node', '-e', script], cwd=ROOT, capture_output=True, check=True, encoding='utf-8')
    path = ROOT / 'src/modules/notifications/messages/catalog.ts'
    text = path.read_text(encoding='utf-8')
    rows = []
    temporary = {'date_partner_here', 'date_im_here_open', 'date_im_here_nudge',
                 'date_change_suggested', 'date_change_agreed', 'date_change_expired',
                 'date_cancelled', 'date_partner_ended'}
    for item in json.loads(result.stdout):
        notes = 'Existing English/German template; preserve {placeholders}. ' + item['variant'] + '.'
        if item['type'] in temporary:
            notes += ' Interim/temporary notification wording: final copy pass still required.'
        if re.fullmatch(r'\{\w+\}', item['en']):
            notes += ' Supplied by caller; translate caller content, not this placeholder.'
        offset = text.index(f"  {item['type']}: {{")
        rows.append(row(f"{item['type']}.{item['field']} [{item['variant']}]",
                        item['en'], 'Backend', 'Notification template', source_at(path, text, offset),
                        notes, item['de']))
    return rows


def resource_rows():
    rows = []
    path = IOS / 'Info.plist'
    data = plistlib.loads(path.read_bytes())
    for key, value in data.items():
        if key.startswith('NS') and key.endswith('UsageDescription'):
            rows.append(row(key, value, 'iOS', 'Permission description', relative(path),
                            'Existing plist key. Add translated InfoPlist.strings resources to localize.'))
    path = ANDROID / 'res/values/strings.xml'
    for element in ET.parse(path).getroot().findall('string'):
        rows.append(row('R.string.' + element.attrib['name'], ''.join(element.itertext()),
                        'Android', 'Android string resource', relative(path),
                        'Only current Android string resource. App name; confirm whether to translate.'))
    return rows


def ice_breaker_rows():
    path = ROOT / 'design_handoff_showup/date/ice-breakers.json'
    return [row(item['id'], item['text_en'], 'Backend', 'Ice breaker database ID', relative(path),
                'Existing ID; German is null in repository seed. Apply approved translations in a new migration.',
                item['text_de'] or '') for item in json.loads(path.read_text(encoding='utf-8'))['ice_breakers']]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sheets = {'Mobile copy': copy_rows(), 'Screen text review': screen_rows(),
              'Notifications': notification_rows(), 'Ice breakers': ice_breaker_rows(),
              'OS and app resources': resource_rows()}
    for name, rows in sheets.items():
        path = OUT / (name.lower().replace(' ', '-') + '.csv')
        with path.open('w', encoding='utf-8-sig', newline='') as handle:
            writer = csv.writer(handle)
            writer.writerow(HEADERS)
            writer.writerows(rows)

    from openpyxl import Workbook, load_workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.worksheet.table import Table, TableStyleInfo

    workbook = Workbook()
    readme = workbook.active
    readme.title = 'Read me first'
    revision = subprocess.check_output(['git', 'rev-parse', '--short', 'HEAD'], cwd=ROOT, text=True).strip()
    guidance = [
        ('ShowUp English / German translation handoff', 'Repository audit: 2026-12-11; commit ' + revision),
        ('Status', 'Partial multilingual support. The app screens do not yet have runtime language resources or language switching.'),
        ('How to translate', 'Fill German beside English. Existing German notification wording is prefilled for review. Do not edit English or references.'),
        ('References are not all localization keys', 'Mobile copy rows identify existing code members; [part N] is an export-only fragment index. Screen text review uses file:line references because keys do not exist yet.'),
        ('Mobile copy', 'English literals from all seven *Copy files on each platform. Concatenated literal paragraphs are joined; styled runs remain separate. Both platforms are kept for implementation traceability.'),
        ('Screen text review', 'Heuristic candidates from production Swift/Kotlin outside *Copy files. Includes repeated text grouped per platform. This sheet needs developer review; it may contain examples/internal strings and can miss computed text.'),
        ('Coverage limit', 'This is a code-derived handoff, not a complete approved UI catalog. Future screens, text without extractable literals, backend API errors, legal documents, server-supplied profile prompts and live database edits require separate review.'),
        ('Placeholders', 'Preserve {name}, {time}, %s, %d, Swift \\(name), Kotlin $name / ${expression}, etc. Keep leading/trailing spaces and line breaks. Ask the developer to explain non-obvious expressions.'),
        ('Fragments and emphasis', 'Translate fragments together with their full sentence. German word order may require changing styled-run composition. Bold/emphasis matching substrings must be updated too.'),
        ('Notifications', '17 existing EN/DE message types, including conditional variants and caller-provided content. Several date notifications are explicitly interim/temporary copy.'),
        ('Ice breakers', '40 seed questions with stable ib_ IDs. German starts null and falls back to English. This export reads repository seeds, not a live database.'),
        ('Language preference', 'users.locale exists and defaults to en. No endpoint or app request wiring that saves language or handles Accept-Language was found.'),
        ('Remaining integration', 'Extract/approve all UI text into shared keys; wire Android and iOS resources and locale persistence; handle plural/date/number formatting; test German layouts and accessibility.'),
        ('No automatic import', 'This workbook does not change the app. Approved German values still need developer integration; do not rerun the exporter over a filled workbook.'),
        ('Reproduce', 'python scripts/export-localization.py (requires installed project Node dependencies and Python openpyxl). CSVs use UTF-8 with BOM.'),
    ]
    for name, rows in sheets.items():
        guidance.append((name + ' row count', str(len(rows))))
    for values in guidance:
        readme.append(values)
    readme.column_dimensions['A'].width = 34
    readme.column_dimensions['B'].width = 115
    for cells in readme:
        for cell in cells:
            cell.data_type = 's'
            cell.alignment = Alignment(vertical='top', wrap_text=True)
        cells[0].font = Font(bold=True, color='203858')
        readme.row_dimensions[cells[0].row].height = max(32, 15 * math.ceil(len(str(cells[1].value)) / 105))
    readme.freeze_panes = 'B2'
    for number, (name, rows) in enumerate(sheets.items(), 1):
        sheet = workbook.create_sheet(name)
        sheet.append(HEADERS)
        for values in rows:
            sheet.append(values)
        for column, width in zip('ABCDEFG', [49, 77, 77, 13, 30, 75, 84]):
            sheet.column_dimensions[column].width = width
        sheet.freeze_panes = 'D2'
        table = Table(displayName=f'Translations{number}', ref=f'A1:G{sheet.max_row}')
        table.tableStyleInfo = TableStyleInfo(name='TableStyleMedium2', showRowStripes=True)
        sheet.add_table(table)
        for cells in sheet:
            for cell in cells:
                cell.data_type = 's'  # Text is text even when it begins with =, +, - or @.
                cell.alignment = Alignment(vertical='top', wrap_text=True)
            if cells[0].row > 1:
                cells[2].fill = PatternFill('solid', fgColor='FFF2CC')
                # Show the longest text/reference without enormous one-line rows.
                lines = max(max(len(str(c.value or '')) // 72 + 1, str(c.value or '').count('\n') + 1)
                            for c in cells[1:])
                sheet.row_dimensions[cells[0].row].height = min(180, max(36, 15 * lines))
    path = OUT / 'showup-en-de.xlsx'
    workbook.save(path)
    reopened = load_workbook(path)
    for name, rows in sheets.items():
        assert reopened[name].max_row == len(rows) + 1
        assert list(reopened[name].values)[0] == tuple(HEADERS)
        assert all(c.data_type != 'f' for cells in reopened[name] for c in cells)
        print(f'{name}: {len(rows)} rows')
    print(relative(path))


if __name__ == '__main__':
    main()
