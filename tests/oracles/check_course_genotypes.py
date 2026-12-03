#!/usr/bin/env python3
"""Compare EVERY stored genotype against independent raw-text arithmetic.
Usage: ... DATASET_DIR ORACLE_REFERENCES.tsv EXPORTED_GENOTYPE_CHECKS.csv
Export columns: ind_id, chrom, letters_md5, n0, n1, n2, n_unknown.
Only a test oracle: expanding strings here is intentional, unlike C operations.
"""
import csv
import hashlib
from pathlib import Path
import sys


def main(dataset, references, exported):
    csv.field_size_limit(sys.maxsize)
    with (dataset/'individual.csv').open() as f:
        animals = {int(r['id']): int(r['species']) for r in csv.DictReader(f)}
    with references.open() as f:
        refs = {(int(sp), int(seq.split(':')[0])): seq.split(' ', 1)[1]
                for sp, seq in csv.reader(f, delimiter='\t')}
    with (dataset/'raw_seq.tsv').open() as f:
        copies = {(int(a), int(ch), int(c)): s for a,c,ch,s in csv.reader(f, delimiter='\t')}
    expected = {}
    for (animal, chrom, copy), a in copies.items():
        if copy != 1:
            continue
        b = copies[animal, chrom, 2]
        ref = refs[animals[animal], chrom]
        assert len(a) == len(b) == len(ref)
        s = ''.join('?' if 'N' in (x,y) else str((x!=r)+(y!=r))
                    for x,y,r in zip(a,b,ref))
        expected[animal, chrom] = [hashlib.md5(s.encode('ascii')).hexdigest()] + [str(s.count(v)) for v in '012?']
    with exported.open() as f:
        rows = list(csv.DictReader(f))
    assert len(rows) == len(expected), 'Unexpected genotype row count'
    seen = set()
    for row in rows:
        key = int(row['ind_id']), int(row['chrom'])
        assert key not in seen, 'Duplicate stored genotype'
        seen.add(key)
        actual = [row[c] for c in ('letters_md5','n0','n1','n2','n_unknown')]
        assert actual == expected[key], f'Raw-text oracle mismatch for {key}'
    assert seen == set(expected)
    print(f'PASS: all {len(expected)} genotype strings and four-category counts match raw-text oracle')


if __name__ == '__main__':
    main(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]))
