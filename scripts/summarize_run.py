#!/usr/bin/env python3
"""Turn one successful run's psql output into a short Q1-Q5 report."""
import re
import sys
from decimal import Decimal
from pathlib import Path


def require(condition, message):
    if not condition:
        raise ValueError(message)


def table(text, columns):
    """Read a table by its column names, ignoring psql's spacing."""
    lines = text.splitlines()
    headers = [i for i, line in enumerate(lines)
               if [part.strip() for part in line.split('|')] == columns]
    tables = []
    for start in headers:
        require(start + 1 < len(lines) and
                re.fullmatch(r'[-+\s]+', lines[start + 1]), 'Missing table separator')
        rows = []
        for line in lines[start + 2:]:
            if not line.strip() or re.fullmatch(r'\(\d+ rows?\)', line.strip()):
                break
            row = [part.strip() for part in line.split('|')]
            require(len(row) == len(columns), 'Incomplete table: ' + ', '.join(columns))
            rows.append(row)
        if rows:
            tables.append(rows)
    require(len(tables) == 1, 'Expected one nonempty table: ' + ', '.join(columns))
    return tables[0]


def times(text, count):
    found = re.findall(r'Execution Time: ([0-9.]+) ms', text)
    require(len(found) == count, f'Expected {count} query timings, found {len(found)}')
    return found


def sections(text):
    # New logs have explicit headings. Older logs use their unique table headers.
    starts = [text.index('=== Q1 without GIN:')]
    for number, header, command in [
        (2, r'^\s*other_id\s*\|\s*other_group\s*\|\s*distance\s*$', 'CREATE VIEW'),
        (3, r'^\s*equal_reference_rows\s*$', 'BEGIN'),
        (4, r'^\s*ind_id\s*\|\s*species\s*\|\s*grp\s*\|.*unknown_share\s*$', 'CREATE VIEW'),
    ]:
        marker = re.search(rf'^=== Q{number}:.*$', text, re.M)
        if marker:
            starts.append(marker.start())
        else:
            match = re.search(header, text, re.M)
            require(match is not None, f'Missing Q{number} results')
            start = text.rfind('\n' + command + '\n', starts[-1], match.start())
            require(start >= 0, f'Missing Q{number} start')
            starts.append(start)
    starts.append(text.index('=== Q5a.'))
    starts.append(len(text))
    require(starts == sorted(set(starts)), 'Questions are incomplete or out of order')
    return [text[a:b] for a, b in zip(starts, starts[1:])]


def render(log_dir):
    text = (log_dir / '04-execution-logs.txt').read_text()
    check = (log_dir / '05-instructor-check.txt').read_text()
    require(not re.search(r'ERROR:|FATAL:|^\s*(FAIL|MISSING|ERROR)\b', text + '\n' + check, re.M),
            'A run or instructor check reported a failure')
    require(len(re.findall(r'^PASS\b', check, re.M)) == 22, 'Instructor checks did not pass 22/22')
    require('PASS: all four team components work together' in text, 'Missing component test result')
    require('PASS: 3882 pattern checks' in text, 'Missing GIN test result')
    require('PASS: 4096 distance pairs, 125 reference triples' in text, 'Missing aggregate test result')
    q1, q2, q3, q4, q5 = sections(text)
    carriers = table(q1, ['id', 'grp'])
    totals = table(q1, ['seq_rows', 'idx_rows'])
    require(totals == [[str(len(carriers)), str(len(carriers))]], 'Q1 row counts differ')
    require(q1.count('(0 rows)') == 2, 'Q1 result differences are not empty')
    t1 = times(q1, 3)
    default_plan = q1.split('--- planner choice, default settings', 1)
    require(len(default_plan) == 2, 'Missing Q1 default plan')
    plans = default_plan[1].split('--- forced through the index', 1)
    require(len(plans) == 2, 'Missing Q1 index comparison plan')
    used_gin = ['yes' if re.search(r'Bitmap Index Scan on individual_genotype_gin_idx\b', plan)
                else 'no' for plan in plans]
    nearest = table(q2, ['other_id', 'other_group', 'distance'])
    subject = table(q2, ['id', 'species', 'grp'])
    require(len(nearest) == 3 and len(subject) == 1, 'Incomplete Q2 results')
    t2 = times(q2, 1)[0]
    references = table(q3, ['equal_reference_rows'])
    require(len(references) == 1, 'Incomplete Q3 equality result')
    t3 = times(q3, 2)
    workers = re.findall(r'Workers Launched: (\d+)', q3)
    require(len(workers) <= 1, 'Unexpected Q3 worker plans')
    missing = table(q4, ['ind_id', 'species', 'grp', 'unknown_positions', 'total_positions', 'unknown_share'])
    require(len(missing) == 5, 'Incomplete Q4 top five')
    t4 = times(q4, 1)[0]
    dna = table(q5, ['species', 'n_values', 'letters', 'dna_stored', 'dna_text', 'text_over_stored', 'bits_per_letter', 'raw_text_column'])
    genotype = table(q5, ['species', 'n_values', 'positions', 'gt_stored', 'gt_text', 'text_over_stored', 'bits_per_position'])
    examples = table(q5, ['label', 'stored', 'text_form'])
    require(len(examples) == 3, 'Incomplete Q5 examples')
    times(q5, 2)
    database = re.search(r'^\s*(popgen_run_\w+)\s*\|', text, re.M)
    out = ['FINAL ANSWERS — Q1 TO Q5', f'Run folder: {log_dir.name}']
    if database:
        out.append('Database: ' + database.group(1))
    out += ['Source: 04-execution-logs.txt from this run.',
            'Checks: team components, GIN and aggregates passed; instructor checks 22/22.',
            'Timings below are EXPLAIN ANALYZE execution times and vary between runs.', '',
            'Q1 — Which wolves match the pattern?',
            'Required value: 1 at chromosome 2 positions 16002, 16008, 16016 and 16028.']
    out += [f'  Wolf {animal}: group {group}' for animal, group in carriers]
    out += [f'Same {len(carriers)} results with and without GIN; both difference lists are empty.',
            f'Without GIN: {t1[0]} ms. Index present (default plan): {t1[1]} ms.',
            f'Index encouraged: {t1[2]} ms. GIN used: default plan {used_gin[0]}, encouraged plan {used_gin[1]}.']
    if Decimal(t1[1]) > 0:
        out.append(f'Speed ratio, without index/index present: {Decimal(t1[0]) / Decimal(t1[1]):.2f}x in this run.')
    out += ['GIN narrows the candidates; the exact matching function rechecks them.', '',
            'Q2 — Which three wolves are closest to wolf 1?',
            f'Wolf {subject[0][0]} belongs to group {subject[0][2]}.']
    out += [f'  Wolf {animal}: group {group}, distance {distance}' for animal, group, distance in nearest]
    out += [f'Query time: {t2} ms. Smaller distance means more similar genotypes.', '',
            'Q3 — Does parallel reference building help?',
            f'The serial and parallel-enabled runs produced the same {references[0][0]} references.',
            f'Serial: {t3[0]} ms. Parallel-enabled: {t3[1]} ms.',
            f'Workers actually launched: {workers[0] if workers else "0"}.']
    if Decimal(t3[1]) > 0:
        out.append(f'Speed ratio, serial/parallel-enabled: {Decimal(t3[0]) / Decimal(t3[1]):.2f}x in this run.')
    out += ['', 'Q4 — Which five animals have the most missing data?',
            'Share = unknown positions across all chromosomes / total positions.']
    out += [f'  {animal} ({species}, group {group}): {unknown}/{total} = {Decimal(share) * 100:.4f}%'
            for animal, species, group, unknown, total, share in missing]
    labels = sorted({(row[1], row[2]) for row in missing})
    if len(labels) == 1:
        out.append(f'All five share species {labels[0][0]} and group {labels[0][1]}.')
    else:
        out.append('The five animals do not all share one species/group label.')
    out += ['These labels alone do not explain why data is missing.', f'Query time: {t4} ms.', '',
            'Q5 — How much space do the custom types save?',
            'Stored value sizes compared with their text forms (not whole database size).', 'DNA:']
    out += [f'  {r[0]}: {r[3]} stored / {r[4]} text; text is {r[5]}x the stored size.' for r in dna]
    out += ['Genotype:']
    out += [f'  {r[0]}: {r[3]} stored / {r[4]} text; text is {r[5]}x the stored size.' for r in genotype]
    out += ['Genotype examples (1,000 positions):']
    out += [f'  {label}: {stored} bytes stored / {plain} bytes text.' for label, stored, plain in examples]
    out += ['Long repeated values need few runs. Alternating values need many runs and can use more space.', '',
            'Full results and query plans: 04-execution-logs.txt', 'Instructor checks: 05-instructor-check.txt', '']
    return '\n'.join(out)


if __name__ == '__main__':
    try:
        require(len(sys.argv) == 2, 'Usage: python3 scripts/summarize_run.py OUTPUT_DIRECTORY')
        folder = Path(sys.argv[1])
        report = render(folder)
        destination = folder / '06-final-answers.txt'
        temporary = destination.with_suffix('.tmp')
        temporary.write_text(report)
        temporary.replace(destination)
        print(f'Final answers: {destination}')
    except (OSError, ValueError, ArithmeticError) as error:
        sys.exit(f'Cannot create final answers: {error}')
