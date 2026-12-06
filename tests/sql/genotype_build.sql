-- Compare the two copies with the reference: expect 1:1-6 0100?0.
SELECT genotype('1:1-6 ACGTAC'::dna, '1:1-6 ATGTNC'::dna, '1:1-6 ACGTAC'::dna);
-- This example covers one differing copy, two differing copies and an unknown: 12?.
SELECT genotype('1:1-3 AGN'::dna, '1:1-3 GGG'::dna, '1:1-3 AAA'::dna);
-- Unknown values must work even at the largest supported coordinate.
SELECT genotype('2:2147483647 N'::dna, '2:2147483647 N'::dna, '2:2147483647 N'::dna);
-- STRICT means a SQL NULL argument returns SQL NULL.
SELECT genotype(NULL::dna, '1:1 A'::dna, '1:1 A'::dna) IS NULL;
-- These next three calls should error: different chromosome, different region length, then unreadable reference.
SELECT genotype('1:1 A'::dna, '2:1 A'::dna, '1:1 A'::dna);
SELECT genotype('1:1 A'::dna, '1:1-2 AA'::dna, '1:1 A'::dna);
SELECT genotype('1:1 A'::dna, '1:1 A'::dna, '1:1 N'::dna);
-- An unknown copy takes priority: these two calls return ? even when the reference is N.
SELECT genotype('1:1 N'::dna, '1:1 A'::dna, '1:1 N'::dna);
SELECT genotype('1:1 A'::dna, '1:1 N'::dna, '1:1 N'::dna);
-- Exhaust all 125 one-position combinations: 109 results and 16 rejected
-- references with two readable copies. Unknown copies always propagate ?.
-- Expected results use a text-only oracle, independent of the run builder.
DO $$
DECLARE a text; b text; r text; expected text; actual text;
BEGIN
  FOREACH a IN ARRAY ARRAY['A','C','G','T','N'] LOOP
    FOREACH b IN ARRAY ARRAY['A','C','G','T','N'] LOOP
      FOREACH r IN ARRAY ARRAY['A','C','G','T','N'] LOOP
        IF r='N' AND a<>'N' AND b<>'N' THEN
          -- Catch the expected error locally so the remaining combinations are still tested.
          BEGIN
            PERFORM genotype(dna('4:10',a),dna('4:10',b),dna('4:10',r));
            RAISE EXCEPTION 'expected inconsistent-reference rejection: %, %, %',a,b,r;
          EXCEPTION WHEN invalid_parameter_value THEN NULL;
          END;
          CONTINUE;
        END IF;
        -- Calculate the expected character from ordinary text comparisons, without using the builder.
        expected := CASE WHEN a='N' OR b='N' THEN '?'
                         ELSE ((a<>r)::int+(b<>r)::int)::text END;
        actual := genotype(dna('4:10',a),dna('4:10',b),dna('4:10',r))::text;
        IF actual <> '4:10 '||expected THEN RAISE EXCEPTION 'constructor mismatch: %, %, %',a,b,r; END IF;
      END LOOP;
    END LOOP;
  END LOOP;
END $$;
-- Region/DNA consumer integration with toasted inputs and a long unknown run.
-- Store long DNA inputs, then check the constructor reads them correctly after TOAST storage.
CREATE TEMP TABLE copies(a dna, b dna, r dna);
INSERT INTO copies SELECT dna('3:1-100000', repeat('ACGT',25000)),
 dna('3:1-100000',repeat('ACGT',10000)||repeat('N',20000)||repeat('TCGT',10000)),
 dna('3:1-100000', repeat('ACGT',25000));
-- Expect 100000 positions: 70000 zeros, 10000 ones, no twos and 20000 unknowns.
SELECT length(genotype(a,b,r)), (counts(genotype(a,b,r))).* FROM copies;
