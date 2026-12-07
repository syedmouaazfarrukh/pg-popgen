-- Build a genotype: expect 0100?0.
SELECT genotype('1:1-6 ACGTAC'::dna, '1:1-6 ATGTNC'::dna, '1:1-6 ACGTAC'::dna);

-- One difference, two differences and unknown: 12?.
SELECT genotype('1:1-3 AGN'::dna, '1:1-3 GGG'::dna, '1:1-3 AAA'::dna);

-- Unknown at the maximum coordinate.
SELECT genotype('2:2147483647 N'::dna, '2:2147483647 N'::dna, '2:2147483647 N'::dna);

-- NULL input returns NULL.
SELECT genotype(NULL::dna, '1:1 A'::dna, '1:1 A'::dna) IS NULL;

-- Mismatched regions and an unreadable reference should raise errors.
SELECT genotype('1:1 A'::dna, '2:1 A'::dna, '1:1 A'::dna);
SELECT genotype('1:1 A'::dna, '1:1-2 AA'::dna, '1:1 A'::dna);
SELECT genotype('1:1 A'::dna, '1:1 A'::dna, '1:1 N'::dna);

-- An unknown copy gives ?, even with an N reference.
SELECT genotype('1:1 N'::dna, '1:1 A'::dna, '1:1 N'::dna);
SELECT genotype('1:1 A'::dna, '1:1 N'::dna, '1:1 N'::dna);

-- Check all 125 combinations of two copies and a reference.
DO $$
DECLARE a text; b text; r text; expected text; actual text;
BEGIN
  FOREACH a IN ARRAY ARRAY['A','C','G','T','N'] LOOP
    FOREACH b IN ARRAY ARRAY['A','C','G','T','N'] LOOP
      FOREACH r IN ARRAY ARRAY['A','C','G','T','N'] LOOP
        IF r='N' AND a<>'N' AND b<>'N' THEN
          -- Expect an error for N references with two readable copies.
          BEGIN
            PERFORM genotype(dna('4:10',a),dna('4:10',b),dna('4:10',r));
            RAISE EXCEPTION 'expected inconsistent-reference rejection: %, %, %',a,b,r;
          EXCEPTION WHEN invalid_parameter_value THEN NULL;
          END;
          CONTINUE;
        END IF;
        -- Calculate the answer directly from the letters.
        expected := CASE WHEN a='N' OR b='N' THEN '?'
                         ELSE ((a<>r)::int+(b<>r)::int)::text END;
        actual := genotype(dna('4:10',a),dna('4:10',b),dna('4:10',r))::text;
        IF actual <> '4:10 '||expected THEN RAISE EXCEPTION 'constructor mismatch: %, %, %',a,b,r; END IF;
      END LOOP;
    END LOOP;
  END LOOP;
END $$;

-- Build from long DNA values stored with TOAST.
CREATE TEMP TABLE copies(a dna, b dna, r dna);
INSERT INTO copies SELECT dna('3:1-100000', repeat('ACGT',25000)),
 dna('3:1-100000',repeat('ACGT',10000)||repeat('N',20000)||repeat('TCGT',10000)),
 dna('3:1-100000', repeat('ACGT',25000));

-- Expected counts: 70000, 10000, 0, 20000.
SELECT length(genotype(a,b,r)), (counts(genotype(a,b,r))).* FROM copies;
