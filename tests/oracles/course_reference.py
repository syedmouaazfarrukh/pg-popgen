#!/usr/bin/env python3
"""Independent test oracle ONLY: create reference TSV from raw course text.

Usage: python3 tests/oracles/course_reference.py DATASET_DIR OUTPUT.tsv
Reads original CSV/TSV; outputs species, region+letters for reference_seq.
This does not implement or test Luqman's PostgreSQL aggregate, parallel state or
query Q3. It permits provisional constructor/Q4/Q5 validation while that work is
pending. Final integration must rerun using the actual reference(dna) aggregate.
"""
import array
import csv
from pathlib import Path
import re
import sys


def main(dataset, output):
    csv.field_size_limit(sys.maxsize)
    with (dataset / 'individual.csv').open() as f:
        individuals = {int(r['id']): int(r['species']) for r in csv.DictReader(f)}
    regions = {}
    with (dataset / 'species.csv').open() as f:
        for row in csv.DictReader(f):
            for region in row['chromosomes'].strip('{}').split(','):
                match = re.fullmatch(r'(\d+):(\d+)-(\d+)', region)
                if match is None:
                    raise ValueError(f'Unsupported course region: {region}')
                chrom, start, end = map(int, match.groups())
                regions[int(row['id']), chrom] = (region, end - start + 1)
    counts = {key: array.array('I', [0]) * (length * 4)
              for key, (_, length) in regions.items()}
    seen = set()
    codes = {ord(c): i for i, c in enumerate('ACGT')}
    with (dataset / 'raw_seq.tsv').open() as f:
        for row in csv.reader(f, delimiter='\t'):
            animal, copy, chrom = map(int, row[:3])
            key = individuals[animal], chrom
            identity = animal, copy, chrom
            if copy not in (1, 2) or identity in seen:
                raise ValueError('Invalid/duplicate chromosome copy')
            seen.add(identity)
            letters = row[3].upper().encode('ascii')
            if len(letters) != regions[key][1]:
                raise ValueError('Wrong sequence length')
            counter = counts[key]
            for pos, letter in enumerate(letters):
                if letter == ord('N'):
                    continue
                if letter not in codes:
                    raise ValueError('Invalid DNA letter')
                counter[pos * 4 + codes[letter]] += 1
    expected = {(animal, copy, chrom) for animal, species in individuals.items()
                for sp, chrom in regions if sp == species for copy in (1, 2)}
    if seen != expected:
        raise ValueError('Missing or extra chromosome copies')
    with output.open('w') as f:
        writer = csv.writer(f, delimiter='\t', lineterminator='\n')
        for key in sorted(regions):
            region, length = regions[key]
            sequence = bytearray(length)
            for pos in range(length):
                cell = counts[key][pos * 4:pos * 4 + 4]
                largest = max(cell)
                sequence[pos] = ord('N') if largest == 0 else b'ACGT'[cell.index(largest)]
            writer.writerow([key[0], region + ' ' + sequence.decode('ascii')])
    print(f'Validated {len(seen)} copies; wrote {len(regions)} oracle references to {output}')


if __name__ == '__main__':
    main(Path(sys.argv[1]), Path(sys.argv[2]))
