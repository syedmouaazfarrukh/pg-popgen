#!/usr/bin/env python3
"""Check every wolf-1 distance from independent raw DNA/reference arithmetic.
Usage: ... DATASET_DIR ORACLE_REFERENCES.tsv EXPORTED_DISTANCES.csv
The export must contain other_id, other_group, distance for all 299 other wolves.
"""
import csv
import math
from pathlib import Path
import sys


def main(dataset, references, exported):
    csv.field_size_limit(sys.maxsize)
    with (dataset / 'individual.csv').open() as f:
        animals = {int(r['id']): (int(r['species']), int(r['grp'])) for r in csv.DictReader(f)}
    species = animals[1][0]
    with references.open() as f:
        refs = {int(seq.split(':')[0]): seq.split(' ', 1)[1]
                for sp, seq in csv.reader(f, delimiter='\t') if int(sp) == species}
    with (dataset / 'raw_seq.tsv').open() as f:
        copies = {(int(a), int(ch), int(c)): s for a, c, ch, s in csv.reader(f, delimiter='\t')
                  if animals[int(a)][0] == species}
    genotypes = {}
    for (animal, chrom, copy), a in copies.items():
        if copy == 1:
            b = copies[animal, chrom, 2]
            ref = refs[chrom]
            assert len(a) == len(b) == len(ref)
            genotypes[animal, chrom] = bytes(3 if 'N' in (x,y) else (x != r)+(y != r)
                                            for x,y,r in zip(a,b,ref))
    expected = {}
    for animal, (sp, group) in animals.items():
        if animal == 1 or sp != species:
            continue
        numerator = count = 0
        for chrom in refs:
            for x,y in zip(genotypes[1,chrom], genotypes[animal,chrom]):
                if x != 3 and y != 3:
                    numerator += abs(x-y)
                    count += 1
        expected[animal] = (group, numerator/(2*count) if count else None)
    with exported.open() as f:
        rows = list(csv.DictReader(f))
    assert len(rows) == len(expected)
    seen = set()
    for row in rows:
        animal = int(row['other_id'])
        assert animal not in seen and animal in expected
        seen.add(animal)
        group, distance = expected[animal]
        actual = float(row['distance']) if row['distance'] else None
        assert int(row['other_group']) == group
        assert actual == distance or (actual is not None and distance is not None and
                                      math.isclose(actual, distance, rel_tol=1e-14, abs_tol=1e-15)), animal
    assert seen == set(expected)
    print(f'PASS: all {len(expected)} wolf-1 distances match independent raw-text arithmetic')
    print('Closest three:', sorted(expected.items(), key=lambda x: (x[1][1] is None, x[1][1], x[0]))[:3])


if __name__ == '__main__':
    main(*(Path(p) for p in sys.argv[1:]))
