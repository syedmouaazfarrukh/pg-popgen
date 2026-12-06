#!/usr/bin/env python3
"""Generate Mo's compact, offline genotype.c study guide. Standard library only.
Code is read verbatim from src/genotype.c; notes locate exact lines by markers.
Run: python3 scripts/build_genotype_guide.py
"""
from pathlib import Path
from html import escape as h
import hashlib

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'src/genotype.c'
# Each annotation attaches to a unique source line inside its function.
SECTIONS = [
('genotype_builder_init', 'Prepare an empty builder', 'C helper · construction',
 'Input: builder pointer + region pointer. Output: no return value; modifies the builder.',
 'Region 2:101–106 → capacity=0, nruns=0, length=0, runs=NULL.', [
 ('region_make(', 'YANIS’s helper validates the coordinates and copies them into the builder’s region. &b->region is the address to write into.'),
 ('b->capacity =', 'Zero run slots have been allocated. Capacity measures slots, not genomic positions.'),
 ('b->nruns =', 'No runs have been added yet.'),
 ('b->length =', 'No genomic positions have been added yet.'),
 ('b->runs =', 'NULL means the temporary run-array pointer does not point to allocated storage yet.')]),
('genotype_builder_append', 'Add positions, merging equal neighbours', 'C helper · construction',
 'Input: builder, value (0–3), positive run length. Output: modifies the builder.',
 'append(0,1), append(0,1), append(1,3), append(3,1) → (0,2), (1,3), (?,1).', [
 ('if (value <', 'Reject a value outside 0–3 or a nonpositive length. || means OR.'),
 ('length > region_length', 'Also reject a run longer than the positions still available. Using remaining space avoids computing a potentially overflowing sum.'),
 ('errmsg("invalid', 'Report an invalid-argument error and stop this operation.'),
 ('if (b->nruns >', 'If a run exists and its last value equals the new value, extend it. Last array index = nruns − 1; && means AND.'),
 ('b->runs[b->nruns - 1].length +=', 'Increase the last run’s length; no new run slot is needed.'),
 ('if (b->nruns ==', 'Otherwise a new run is needed. If all allocated slots are used, grow the array.'),
 ('Size maxruns =', 'Maximum runs fitting within the allocation limit after reserving the final genotype header. sizeof gives bytes per run.'),
 ('Size capacity =', 'Ternary expression: if capacity already exists, double it; otherwise start with 16 slots. These are run slots, not 16 positions.'),
 ('capacity = Min', 'Cap the proposed capacity at the supported maximum.'),
 ('if (capacity <=', 'If the capped capacity cannot provide one more slot, reject the operation.'),
 ('errmsg("genotype has', 'Report a program-limit error rather than writing past allocated memory.'),
 ('b->runs = b->runs ?', 'If an array already exists, repalloc resizes it and may move it. Save the returned pointer.'),
 (': palloc(', 'Otherwise allocate the first array. PostgreSQL manages this memory in the current memory context.'),
 ('b->capacity =', 'Remember the actual allocated slot count.'),
 ('b->runs[b->nruns].value =', 'Write the new value into the next unused slot.'),
 ('b->runs[b->nruns].length =', 'Write how many positions the new run represents.'),
 ('b->nruns++;', 'One more run is now in use.'),
 ('b->length +=', 'Always increase total represented positions, whether we merged a run or created one.')]),
('genotype_builder_finish', 'Make the final stored value', 'C helper · construction',
 'Input: completed builder. Output: pointer to a newly allocated Genotype.',
 'For 2:101–106, lengths 2+3+1 cover all 6 positions. Five appended positions would raise an error.', [
 ('Size size;', 'Declare a byte-count variable. A declaration without an initializer does not set a value.'),
 ('Genotype *g;', 'Declare the pointer that will refer to the final genotype.'),
 ('if (b->length !=', 'Require exact region coverage: no missing positions.'),
 ('errmsg("genotype length', 'Reject an incomplete builder.'),
 ('size = GENOTYPE_HDRSZ', 'Final bytes = fixed header + used runs × bytes per run. Spare temporary capacity is not copied.'),
 ('g = palloc0', 'Allocate this many bytes and zero-initialize them.'),
 ('SET_VARSIZE', 'Set PostgreSQL’s variable-length storage header using its macro; this records byte size, not sequence length.'),
 ('g->region =', 'Copy chromosome and start/end coordinates.'),
 ('g->nruns =', 'Store the number of runs.'),
 ('memcpy(', 'Copy the used run records into the flexible array at the end of the final allocation.'),
 ('pfree(', 'Release the temporary builder array; the final genotype has its own copy.'),
 ('b->runs =', 'Clear the pointer so it no longer refers to freed memory.'),
 ('b->capacity =', 'Reset the counters to zero. Treat this build as finished; reinitialize before another build.'),
 ('return g;', 'Give the caller the final genotype pointer. Do not free g here: the caller needs it.')]),
('genotype_in', 'Turn SQL text into stored runs', 'SQL type input',
 'Input: C string from PostgreSQL. Output: a genotype returned through Datum.',
 "'2:101-106 00111?'::genotype → region + (0,2), (1,3), (3,1). This parses text; it does not compare DNA copies.", [
 ('const char *input =', 'Read SQL argument 0 as a null-terminated C string; const prevents modification through this pointer.'),
 ('const char *p;', 'p is a movable cursor through the input text.'),
 ('const char *letters;', 'Will mark the first genotype character.'),
 ('const char *end;', 'Will mark the first character after the genotype characters.'),
 ('GenomicRegion r;', 'Local destination for the parsed region.'),
 ('GenotypeBuilder b;', 'Local builder for the resulting runs.'),
 ('int32 i =', 'Start the sequence offset at zero.'),
 ('int32 n;', 'Declare the expected sequence length; assign it below.'),
 ('region_parse(', 'YANIS’s parser fills r and sets p to the first character after the region.'),
 ('if (!isspace', 'Require whitespace between region and values. The unsigned-char cast makes the ctype call valid for arbitrary input bytes.'),
 ('errmsg("genotype requires a space', 'Report invalid text if the separator is missing.'),
 ('letters = p;', 'After skipping whitespace, remember where the values begin.'),
 ('while (*p &&', 'Advance while the cursor is neither at the terminating zero byte nor whitespace.'),
 ('end = p;', 'Save the end of the value token; subsequent whitespace is allowed.'),
 ('n = region_length', 'Calculate expected positions: end coordinate − start coordinate + 1.'),
 ('if (*p ||', 'Reject trailing non-whitespace characters or a token length that differs from the region length. Pointer subtraction counts characters here.'),
 ('errmsg("genotype requires exactly', 'Report invalid text/coverage.'),
 ('genotype_builder_init', 'Initialize the builder for the parsed region.'),
 ('while (i < n)', 'Read the next text run until all input values are consumed.'),
 ('int32 begin =', 'Remember the current run’s starting offset.'),
 ('char c =', 'Read its first character.'),
 ('int32 value;', 'Declare the internal numeric value; the following branches assign it.'),
 ('        CHECK_FOR_INTERRUPTS();', 'Let PostgreSQL process cancellation before scanning this run.'),
 ("if (c == '?')", 'Map the unknown character to internal code 3.'),
 ("else if (c >= '0'", "Accept 0/1/2 characters and convert them to integers: '2' − '0' = 2."),
 ('errmsg("invalid genotype value', 'Reject any other character; report its absolute genomic position.'),
 ('            i++;', 'Consume at least one character (the do/while body runs before its condition).'),
 ('if ((i & 4095)', 'Check cancellation at offsets divisible by 4096, including during a very long run.'),
 ('} while (i < n', 'Continue consuming while the next character equals this run’s character.'),
 ('genotype_builder_append', 'Append one whole run: its length is current offset minus starting offset.'),
 ('PG_RETURN_POINTER', 'Finish the builder and return the genotype to PostgreSQL.')]),
('genotype_out', 'Turn runs into display text', 'SQL type output',
 'Input: stored genotype. Output: a null-terminated C string for PostgreSQL.',
 '(0,2), (1,3), (3,1) → "2:101-106 00111?". This is the operation that expands runs into individual characters.', [
 ('Genotype *g =', 'Read a fully detoasted genotype: helpers can access its complete data.'),
 ('char *prefix =', 'YANIS’s helper allocates the region text, here 2:101-106.'),
 ('Size plen =', 'Count region-text characters, excluding the terminating zero byte.'),
 ('Size n =', 'Number of genotype characters to output = sequence length.'),
 ('char *out;', 'Pointer for the whole output buffer.'),
 ('char *p;', 'Cursor pointing to the next output location.'),
 ('int32 i;', 'Run-loop counter.'),
 ('if (n >', 'Ensure the whole output fits the allocation limit; reserve one space and one string terminator.'),
 ('errmsg("genotype text', 'Reject output that is too large to allocate.'),
 ('out = palloc', 'Allocate prefix + space + all positions + terminating zero byte.'),
 ('memcpy(', 'Copy the prefix bytes to the start.'),
 ("out[plen] =", 'Write the separator space.'),
 ('p = out +', 'Point just after that space, where genotype characters begin.'),
 ('for (i =', 'Visit each run once.'),
 ('CHECK_FOR_INTERRUPTS', 'Allow cancellation between runs.'),
 ('memset(', 'Fill run.length bytes with the display character symbols[run.value]. For (1,3), write 111.'),
 ('p +=', 'Move the output cursor past those characters.'),
 ("*p = '\\0';", 'Terminate the C string. This is a zero byte, not the visible genotype character 0.'),
 ('pfree(prefix)', 'Free the temporary region text.'),
 ('PG_FREE_IF_COPY', 'Free a detoasted input copy if one was made; preserve the original argument.'),
 ('PG_RETURN_CSTRING', 'Return the completed output string.')]),
('genotype_fetch_region', 'Read just the region header', 'Private C helper',
 'Input: raw PostgreSQL Datum. Output: a GenomicRegion struct by value.',
 'region(g) and length(g) need the coordinates, not a walk through every run.', [
 ('struct varlena *slice =', 'Request only the region-sized slice at payload offset 0. Slice offsets exclude the varlena header. This avoids requesting the whole value; physical TOAST costs depend on storage.'),
 ('GenomicRegion r;', 'Local destination struct.'),
 ('memcpy(', 'VARDATA skips the slice’s own varlena header; copy its region bytes into r.'),
 ('pfree(', 'Release the temporary slice after copying.'),
 ('return r;', 'Return the region by value, so it remains valid after the slice is freed.')]),
('genotype_region_fn', 'Expose region(g) to SQL', 'SQL wrapper',
 'Input: genotype argument. Output: genomic_region pointer through Datum.',
 "region('2:101-106 00111?'::genotype) → 2:101-106.", [
 ('GenomicRegion *r =', 'Allocate memory for the SQL region result.'),
 ('    *r =', 'Read only the genotype’s region and copy it into that result allocation.'),
 ('PG_RETURN_POINTER', 'Return the region pointer using PostgreSQL’s calling interface.')]),
('genotype_length_fn', 'Expose length(g) to SQL', 'SQL wrapper',
 'Input: genotype argument. Output: SQL integer.',
 "length('2:101-106 00111?'::genotype) → 6, not 3 runs and not a byte size.", [
 ('GenomicRegion r =', 'Fetch the region header without walking runs.'),
 ('PG_RETURN_INT32', 'Compute inclusive region length and return it as a 32-bit SQL integer.')]),
('genotype_get', 'Read one absolute position', 'SQL get(g, position)',
 'Input: genotype and absolute coordinate. Output: smallint 0/1/2, or SQL NULL.',
 'get(g,103) → 1; get(g,106) → NULL because it is ?; get(g,100) → NULL because it is outside.', [
 ('Genotype *g =', 'Read a fully detoasted genotype from argument 0.'),
 ('int32 pos =', 'Read the absolute genomic position from argument 1.'),
 ('int32 offset,', 'Declare outputs that the run iterator will fill.'),
 ('int32 answer =', 'Default to the unknown sentinel, internal 3.'),
 ('GenotypeIter it;', 'Declare a run iterator.'),
 ('if (pos < g->region.start', 'Check the requested position against the inclusive region bounds.'),
 ('        PG_FREE_IF_COPY', 'For an out-of-range request, release any temporary input copy first.'),
 ('        PG_RETURN_NULL', 'Return SQL NULL for out-of-range positions (our documented policy).'),
 ('pos -=', 'Convert absolute position to a zero-based offset. Here 103−101=2.'),
 ('genotype_iter_init', 'Start at the first stored run.'),
 ('while (genotype_iter_next', 'Read one whole run per iteration: offset, value and length.'),
 ('if (pos < offset', 'Stop at the first run whose exclusive endpoint exceeds the target. Previous runs were already skipped; this run contains the position.'),
 ('CHECK_FOR_INTERRUPTS', 'Check cancellation while skipping runs.'),
 ('    PG_FREE_IF_COPY', 'After reading, release any temporary input copy.'),
 ('if (answer ==', 'Map internal unknown code 3 to SQL NULL.'),
 ('PG_RETURN_INT16', 'Return a known value as smallint (16 bits).')]),
('genotype_substr', 'Clip runs to a smaller region', 'SQL substr(g, region)',
 'Input: genotype and a contained region. Output: a new genotype for that region.',
 'substr(g, 2:102–104) → 2:102-104 011. Relative interval is [1,4): (0,2) contributes 1 position; (1,3) contributes 2.', [
 ('Genotype *g =', 'Read the source genotype.'),
 ('GenomicRegion *r =', 'Read the requested region from argument 1.'),
 ('GenotypeBuilder b;', 'Builder for the clipped result.'),
 ('GenotypeIter it;', 'Iterator over source runs.'),
 ('Genotype *result;', 'Pointer for the finished result.'),
 ('int32 from,', 'Declare relative bounds and iterator outputs.'),
 ('region_check_inside', 'YANIS’s helper rejects a different chromosome or a region outside the source.'),
 ('from =', 'Relative inclusive start: 102−101=1.'),
 ('until =', 'Relative exclusive end: 104−101+1=4. End is excluded in subsequent overlap arithmetic.'),
 ('genotype_builder_init', 'Initialize a builder with the requested region.'),
 ('genotype_iter_init', 'Begin reading source runs.'),
 ('while (genotype_iter_next', 'Visit runs until the requested region is covered.'),
 ('int32 left =', 'Overlap begins at the later of slice-start and run-start.'),
 ('int32 right =', 'Overlap ends at the earlier of slice-end and run-end; both are exclusive.'),
 ('if (left < right)', 'A positive overlap contributes right−left positions of this run’s value.'),
 ('if (offset +', 'Stop once the current run reaches/passes the requested endpoint.'),
 ('CHECK_FOR_INTERRUPTS', 'Allow cancellation between runs.'),
 ('result =', 'Finish a genotype covering exactly the requested region.'),
 ('PG_FREE_IF_COPY', 'Release any temporary source copy.'),
 ('PG_RETURN_POINTER', 'Return the new genotype.')]),
('genotype_counts', 'Count positions in each category', 'SQL counts(g)',
 'Input: genotype. Output: one composite row of four bigint counts: n0, n1, n2, n_unknown.',
 'For 00111?, counts(g) → (2,3,0,1). Add run lengths, not one per run.', [
 ('Genotype *g =', 'Read the genotype input.'),
 ('int64 sums[4]', 'Four 64-bit counters, initialized to zero. Index 3 is unknown.'),
 ('Datum values[4]', 'Four PostgreSQL value containers for the eventual output row.'),
 ('bool nulls[4]', 'All result fields are non-NULL, even if a count is zero.'),
 ('TupleDesc desc;', 'Descriptor: the result row’s column definitions.'),
 ('HeapTuple tuple;', 'The result row object; this does not insert a row into a table.'),
 ('GenotypeIter it;', 'Run iterator.'),
 ('int32 offset,', 'Run outputs; offset is obtained but not needed for counting.'),
 ('int i;', 'Loop index for the four result columns.'),
 ('if (get_call_result_type', 'Ask PostgreSQL for the expected result shape; require a composite (multi-column) result.'),
 ('ereport(ERROR', 'Report an error if no suitable result-row description is available.'),
 ('desc = BlessTupleDesc', 'Prepare/register the row descriptor for returning a composite value.'),
 ('genotype_iter_init', 'Start reading the genotype runs.'),
 ('while (genotype_iter_next', 'Process each run once.'),
 ('sums[value] +=', 'Add the full run length to its category: (1,3) adds 3 to sums[1].'),
 ('CHECK_FOR_INTERRUPTS', 'Allow cancellation between runs.'),
 ('for (i =', 'Convert each 64-bit counter into a PostgreSQL Datum.'),
 ('tuple = heap_form_tuple', 'Build the four-column row from its descriptor, values and NULL flags.'),
 ('PG_FREE_IF_COPY', 'Release any temporary input copy.'),
 ('PG_RETURN_DATUM', 'Convert the row to a Datum and return it.')]),
('genotype_matches', 'Compare an anchored pattern', 'C helper · exact matching',
 'Input: stored genotype and pattern pointers. Output: true/false; neither input is modified.',
 'g=2:101-106 00111?, pattern=2:103-105 1?1 → true. Pattern 2:106 0 → false: stored ? is not known zero.', [
 ('int32 gi =', 'Stored-run index gi and pattern-run index pi both start at zero.'),
 ('int32 gend;', 'Exclusive endpoint of the current stored run, relative to g’s start.'),
 ('int32 pos, end;', 'Current comparison position and pattern endpoint, both relative to g’s start.'),
 ('int32 premaining;', 'Positions left in the current pattern run.'),
 ('if (!region_contains', 'Require the same chromosome and full containment. Otherwise return false immediately.'),
 ('    pos = ', 'Align pattern start to the stored genotype: 103−101=2.'),
 ('    end = ', 'Exclusive pattern endpoint: 105−101+1=5.'),
 ('    gend = ', 'First stored run ends at relative offset 2.'),
 ('while (gend <=', 'Skip stored runs ending at/before the pattern start.'),
 ('        gi++;', 'Advance to the next stored run.'),
 ('        gend +=', 'Extend the cumulative endpoint by that run’s length.'),
 ('premaining = pattern->runs[0]', 'Initialize remaining length of the first pattern run.'),
 ('while (pos < end)', 'Continue until every position in the pattern region has been checked.'),
 ('int32 overlap =', 'Process the shorter remaining span of the two current runs; no per-position loop.'),
 ('int32 wanted =', 'Read the current pattern value.'),
 ('if (wanted !=', 'A pattern ? is a wildcard. Otherwise require exact equality with the stored value.'),
 ('            return false;', 'Stop on the first required-value mismatch.'),
 ('pos +=', 'Advance by the span just compared.'),
 ('premaining -=', 'Subtract that span from the current pattern run’s remainder.'),
 ('if (pos == end)', 'If the entire pattern is checked, stop before advancing past the last run.'),
 ('if (pos == gend)', 'If the stored run is exhausted, advance gi and its cumulative endpoint.'),
 ('if (premaining == 0)', 'If the pattern run is exhausted, advance pi and load its length.'),
 ('    return true;', 'Every required position matched. Unknowns in the pattern imposed no value restriction.')]),
('genotype_contains', 'Connect SQL @> to matching', 'SQL operator wrapper',
 'Input: two SQL genotype arguments. Output: SQL boolean.',
 "SQL g @> pattern → genotype_contains → genotype_matches → true/false.", [
 ('Genotype *g =', 'Read/detoast the left operand, the stored genotype.'),
 ('Genotype *p =', 'Read/detoast the right operand, the pattern.'),
 ('bool result =', 'Delegate the actual rule to genotype_matches.'),
 ('PG_FREE_IF_COPY(g', 'Release a temporary copy of the left operand if needed.'),
 ('PG_FREE_IF_COPY(p', 'Release a temporary copy of the right operand if needed.'),
 ('PG_RETURN_BOOL', 'Return the boolean result using PostgreSQL’s SQL interface.')]),
]

CSS = '''
:root{--ink:#172e35;--muted:#52666e;--accent:#116b61;--line:#d4dfdc;--paper:#f4f6f1;--card:#fff;--code:#142a32}
*{box-sizing:border-box}html{scroll-behavior:smooth;scroll-padding-top:20px}body{margin:0;background:var(--paper);color:var(--ink);font:16px/1.6 system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}main{max-width:1120px;padding:48px 28px 72px;margin:auto}a{color:var(--accent);text-underline-offset:3px}a:focus-visible,button:focus-visible,summary:focus-visible{outline:3px solid #d48731;outline-offset:4px}h1{font-size:clamp(34px,6vw,58px);letter-spacing:-.05em;line-height:1.05;margin:12px 0 20px}h2{font-size:24px;line-height:1.25;margin:0 0 14px}h3{font-size:18px;margin:0 0 10px}.eyebrow{font-size:12px;font-weight:750;letter-spacing:.13em;text-transform:uppercase;color:var(--accent)}.intro{max-width:760px;font-size:19px;color:var(--muted)}.toolbar{display:flex;flex-wrap:wrap;gap:10px;margin:24px 0}button,.back{font:inherit;border:1px solid var(--line);border-radius:8px;padding:9px 14px;background:white;color:var(--ink);cursor:pointer}button:first-child{background:var(--accent);color:white;border-color:var(--accent)}.hero-example{background:var(--code);color:#eaf6ed;border-radius:16px;padding:24px;display:grid;grid-template-columns:1fr 1fr;gap:24px;margin:28px 0}.hero-example code{color:#bcead8;font-size:22px}.hero-example p{margin:6px 0}.muted{color:var(--muted)}.panel,.function{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:24px;margin:20px 0}.map{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:16px}.map article{padding:18px;background:#edf3ef;border-radius:10px}.map a{display:block;font:13px/1.6 ui-monospace,SFMono-Regular,Consolas,monospace;overflow-wrap:anywhere;margin:8px 0}.function{scroll-margin:20px}.tag{color:var(--accent);font-size:12px;font-weight:750;text-transform:uppercase;letter-spacing:.07em}.fname{font-family:ui-monospace,SFMono-Regular,Consolas,monospace;font-size:18px;overflow-wrap:anywhere;margin-top:8px}.purpose{margin:8px 0;font-size:20px;font-weight:650}.contract{color:var(--muted);margin:8px 0}.example{background:#edf5ee;border-left:3px solid var(--accent);padding:12px 16px;margin:16px 0}.example strong{display:block;font-size:12px;text-transform:uppercase;letter-spacing:.08em}summary{cursor:pointer;font-weight:650;padding:12px 0}code{font: .9em/1.55 ui-monospace,SFMono-Regular,Consolas,monospace;overflow-wrap:anywhere}.source-wrap{overflow:auto;border:1px solid var(--line);border-radius:8px}.source-table{border-collapse:collapse;width:100%;table-layout:fixed;font-size:14px}.source-table th{text-align:left;background:#edf3ef;padding:8px 10px}.source-table th:first-child{width:45px}.source-table th:nth-child(2){width:53%}.source-table td{padding:7px 10px;vertical-align:top;border-bottom:1px solid #e6ece9}.source-table .number{width:45px;text-align:right;color:#5e7279;font-size:12px;background:#eef3f1}.source-table .code{width:53%;background:#172e35;color:#e5efeb}.code code{white-space:pre-wrap;overflow-wrap:anywhere;font-size:12px}.source-table .meaning{color:#354e56}.source-table tr:last-child td{border-bottom:0}.source-table .blank td{padding-top:2px;padding-bottom:2px}.small{font-size:13px;color:var(--muted)}.simple-table{width:100%;border-collapse:collapse}.simple-table td,.simple-table th{padding:10px 12px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}.simple-table th{background:#edf3ef}.table-scroll{overflow:auto}footer{margin-top:32px;font-size:13px;color:var(--muted)}.only-js{display:none}.js .only-js{display:inline-block}p{margin:10px 0}li{margin:7px 0}
@media(max-width:700px){.source-table thead{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}main{padding:28px 14px 48px}.map,.hero-example{grid-template-columns:1fr}.panel,.function{padding:18px 14px}.source-table,.source-table tbody,.source-table tr{display:block}.source-table tr{border-bottom:1px solid var(--line);background:#172e35}.source-table td{display:block;border:0}.source-table .number{float:left;width:38px;background:#172e35;color:#b8d2ce}.source-table .code{margin-left:38px;width:auto;min-height:32px}.source-table .meaning{clear:both;background:white;padding-left:14px}.source-table .meaning:empty{display:none}.source-table .blank{display:none}.simple-table{font-size:14px}.hero-example code{font-size:19px}}
@media print{body{background:white;font-size:10pt}main{max-width:none;padding:0}.toolbar,.back,.only-js{display:none!important}.hero-example{color:#172e35;background:#edf3ef}.hero-example code{color:#116b61}.function{break-before:page;border:0;padding:0}h1{font-size:30pt}.panel{break-inside:avoid}.source-table{font-size:9pt}.source-table .code{background:#edf3ef;color:#172e35}.code code{font-size:8pt}.source-table tr{break-inside:avoid}a{color:inherit}summary{padding:6px 0}.map a{font-size:9pt}footer{font-size:9pt}}
@media(prefers-reduced-motion:reduce){html{scroll-behavior:auto}}
'''


def main():
    text = SOURCE.read_text(encoding='utf-8')
    lines = text.splitlines()
    cards = []
    for number, (name,title,kind,contract,example,notes) in enumerate(SECTIONS,1):
        indices = [i for i,line in enumerate(lines) if line.startswith(name+'(')]
        if len(indices)!=1: raise ValueError(f'Function marker not unique: {name}')
        sig=indices[0]; start=sig-1
        if start>0 and lines[start-1].startswith('PG_FUNCTION_INFO_V1'): start-=1
        stop=next(i for i in range(sig+1,len(lines)) if lines[i]=='}')
        code=lines[start:stop+1]
        annotations={}
        for marker,note in notes:
            # Learning comments can quote code (for example memcpy(...)).
            # Keep displaying those comments, but attach notes to code lines.
            matches=[i for i,line in enumerate(code)
                     if marker in line and not line.lstrip().startswith(('//', '/*'))]
            # Leading spaces in selected markers distinguish branches precisely.
            if marker.startswith(' '): matches=[i for i,line in enumerate(code) if line.startswith(marker) and (len(line)-len(line.lstrip())) == (len(marker)-len(marker.lstrip()))]
            if len(matches)!=1: raise ValueError(f'{name}: marker {marker!r}: {matches}')
            annotations[matches[0]]=note
        for i,line in enumerate(code):
            if i in annotations:continue
            s=line.strip()
            if s.startswith('PG_FUNCTION_INFO_V1'): annotations[i]='Expose version-1 calling-convention metadata for PostgreSQL. SQL registration is in 20_genotype.sql.'
            elif s=='Datum': annotations[i]='PostgreSQL’s generic return-value container.'
            elif s=='void': annotations[i]='This ordinary C helper returns no value; it changes the builder through its pointer.'
            elif s=='Genotype *': annotations[i]='This helper returns a pointer to a Genotype.'
            elif s=='bool': annotations[i]='This helper returns a C true/false value.'
            elif s=='static GenomicRegion': annotations[i]='Private to this C file; returns the region struct by value.'
            elif line.startswith(name+'('): annotations[i]='Function signature: name and inputs. PG_FUNCTION_ARGS provides PostgreSQL’s call context when present.'
            elif s=='CHECK_FOR_INTERRUPTS();': annotations[i]='Let PostgreSQL process a pending cancellation or other interrupt.'
            elif s=='while (isspace((unsigned char) *p)) p++;': annotations[i]='Skip whitespace by advancing the input cursor.'
        rows=[]
        for i,line in enumerate(code):
            rows.append(f'<tr class="{"blank" if not line.strip() else ""}"><td class="number">{start+i+1}</td><td class="code"><code>{h(line)}</code></td><td class="meaning">{h(annotations.get(i,""))}</td></tr>')
        cards.append(f'''<section class="function" id="{name}"><div class="tag">{number:02} / {h(kind)}</div><h2 class="fname">{h(name)}()</h2><p class="purpose">{h(title)}</p><p class="contract">{h(contract)}</p><div class="example"><strong>Example</strong>{h(example)}</div><details><summary>Read the code, line by line · lines {start+1}–{stop+1}</summary><p class="small">Exact source with explanations beside it (below each line on mobile). Braces and continuation lines share the surrounding explanation.</p><div class="source-wrap"><table class="source-table" aria-label="{name} annotated source"><thead><tr><th scope="col">Line</th><th scope="col">Code</th><th scope="col">Explanation</th></tr></thead><tbody>{''.join(rows)}</tbody></table></div></details><p class="small"><a href="#function-map">Back to function map ↑</a></p></section>''')
    groups=[('Build a genotype',[x[0] for x in SECTIONS[:3]]),('Text and metadata',[x[0] for x in SECTIONS[3:8]]),('Read and match',[x[0] for x in SECTIONS[8:]])]
    maps=''.join('<article><h3>'+title+'</h3>'+''.join(f'<a href="#{name}">{name}()</a>' for name in names)+'</article>' for title,names in groups)
    headers=[('postgres.h','PostgreSQL core types and definitions; include it first.'),('ctype.h','Standard C character classification: isspace().'),('fmgr.h','PostgreSQL function metadata, arguments, Datum and returns.'),('funcapi.h','Composite-result helpers used by counts().'),('lib/stringinfo.h','PostgreSQL growable-string API; no StringInfo operation is directly used in this version of the file.'),('miscadmin.h','CHECK_FOR_INTERRUPTS() for cancellation.'),('utils/builtins.h','PostgreSQL built-in utility declarations; no distinctive direct use in this file’s current body.'),('utils/memutils.h','Memory-allocation limits such as MaxAllocSize.'),('varatt.h','Variable-length storage macros such as SET_VARSIZE and VARDATA.'),('genotype.h','Your Genotype, GenotypeRun, iterator and builder contracts; also brings in YANIS’s region helpers.')]
    headerrows=''.join(f'<tr><td><code>{h(a)}</code></td><td>{h(b)}</td></tr>' for a,b in headers)
    html=f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>genotype.c — Mouaaz’s study guide</title><style>{CSS}</style></head><body><main>
<a class="back" href="../../README.html">← Project guide</a><header><p class="eyebrow">pg-popgen / Mouaaz / Code companion</p><h1>Understand genotype.c.<br>One function at a time.</h1><p class="intro">13 functions, one small example. Scan the purpose first; expand only the function you are studying. Keep your editor beside this guide.</p><p class="small">Source: <a href="../../src/genotype.c">src/genotype.c</a> · guide edition: 5 December 2026 · source SHA256 {hashlib.sha256(text.encode()).hexdigest()[:12]}</p></header>
<div class="toolbar"><button class="only-js" id="expand">Expand all code</button><button class="only-js" id="collapse">Collapse all code</button><button class="only-js" id="print">Print / save as PDF</button></div>
<div class="hero-example"><div><span class="eyebrow" style="color:#bcead8">Our running example</span><p><code>2:101-106 00111?</code></p><p>6 genomic positions. 3 stored runs.</p></div><div><p><code>(0,2) · (1,3) · (?,1)</code></p><p>Offsets: 0–1 · 2–4 · 5<br>Internally, ? is code 3.</p></div></div>
<section class="panel" id="function-map"><h2>The function map</h2><div class="map">{maps}</div><p class="small">Study order: builder → input/output → region/length → get → substr → counts → matching.</p></section>
<section class="panel"><h2>How calls reach this file</h2><div class="table-scroll"><table class="simple-table"><thead><tr><th>Starting point</th><th>Path through the code</th></tr></thead><tbody><tr><td>genotype(copy1, copy2, ref)</td><td>genotype_build.c → builder init → append → finish</td></tr><tr><td>'2:101-106 00111?'::genotype</td><td>genotype_in → builder init → append → finish</td></tr><tr><td>Show a genotype as text</td><td>genotype_out → expand stored runs into characters</td></tr><tr><td>g @&gt; pattern</td><td>genotype_contains → genotype_matches</td></tr></tbody></table></div><p class="small">SQL names and C symbols are connected in <a href="../../sql/parts/20_genotype.sql">20_genotype.sql</a>. Helpers such as builder_init are ordinary C calls, not standalone SQL functions.</p></section>
<section class="panel"><h2>Before the functions</h2><p>The opening comment describes the storage contract: a variable-length header, region, run count and run records. “Maximal runs” means adjacent equal values are merged. Every run has positive length; together they cover the region exactly.</p><details><summary>Headers: where each dependency comes from</summary><div class="table-scroll"><table class="simple-table"><tbody>{headerrows}</tbody></table></div></details><p><code>static const char symbols[] = "012?";</code></p><p>A file-local, read-only lookup: symbols[0] → '0', symbols[1] → '1', symbols[2] → '2', symbols[3] → '?'. The output function uses it to turn internal codes into characters.</p></section>
{''.join(cards)}
<section class="panel"><h2>Words worth knowing</h2><div class="table-scroll"><table class="simple-table"><tbody><tr><td><code>b-&gt;length</code></td><td>Read/write a field through pointer b. It counts positions; nruns counts runs; capacity counts allocated run slots.</td></tr><tr><td><code>&amp;x</code> / <code>*p</code></td><td>Address of x / value at the address p points to. In a declaration, * marks a pointer type.</td></tr><tr><td><code>const</code> / <code>static</code></td><td>Cannot modify through this const-qualified access / file-local linkage for these top-level declarations.</td></tr><tr><td><code>condition ? a : b</code></td><td>Choose a when the condition is true, otherwise b. This C syntax is separate from the genotype '?' character.</td></tr><tr><td><code>palloc / palloc0 / repalloc / pfree</code></td><td>Allocate / allocate and zero / resize / release PostgreSQL-managed memory.</td></tr><tr><td><code>memcpy / memset</code></td><td>Copy bytes from another buffer / fill bytes with one repeated byte.</td></tr><tr><td>Detoast</td><td>Make a PostgreSQL stored value available for access when it is external or compressed. PG_FREE_IF_COPY releases only a temporary input copy.</td></tr><tr><td><code>[from, until)</code></td><td>Include from, exclude until. Length is until−from. SQL region endpoints are both inclusive.</td></tr><tr><td><code>Datum</code></td><td>PostgreSQL’s generic value carrier. Use the matching PG_GETARG and PG_RETURN macros.</td></tr></tbody></table></div></section>
<section class="panel"><h2>Five quick checks</h2><ol><li>After append(0,2) then append(0,1), what are nruns and length?</li><li>Why can finish() free b-&gt;runs but still return a valid genotype?</li><li>Which function reads text, and which one compares DNA copies?</li><li>Why does substr use an exclusive relative endpoint?</li><li>Does stored ? match pattern 0? Does stored 0 match pattern ?</li></ol><details><summary>Check your answers</summary><p>1. One run, three positions. 2. Runs were copied into a separate final allocation. 3. genotype_in parses text; genotype_build in the other C file compares DNA. 4. Overlap length becomes right−left. 5. No; yes, when the pattern region is contained.</p></details></section>
<footer><p>Offline HTML: no services or account connection needed. Print opens all explanations; your browser can save the printout as PDF. To refresh after source changes: <code>python3 scripts/build_genotype_guide.py</code>. Notes live in that generator; it fails if a referenced source line becomes ambiguous or disappears.</p><p><a href="mouaaz-practice.md">Longer practice guide</a> · <a href="course-alignment.md">Teacher-slide references</a> · <a href="../../include/genotype.h">Shared header</a></p></footer></main>
<script>
document.documentElement.classList.add('js');
const details=()=>[...document.querySelectorAll('details')];
document.getElementById('expand').addEventListener('click',()=>details().forEach(x=>x.open=true));
document.getElementById('collapse').addEventListener('click',()=>details().forEach(x=>x.open=false));
document.getElementById('print').addEventListener('click',()=>window.print());
let beforePrint=[];
window.addEventListener('beforeprint',()=>{{beforePrint=details().map(x=>x.open);details().forEach(x=>x.open=true)}});
window.addEventListener('afterprint',()=>details().forEach((x,i)=>x.open=beforePrint[i]??false));
</script></body></html>'''
    target=ROOT/'docs/team/genotype-code-guide.html'
    target.write_text(html,encoding='utf-8')
    print(f'Built {target.relative_to(ROOT)}: {len(SECTIONS)} functions, exact source lines + annotations.')

if __name__=='__main__':main()
