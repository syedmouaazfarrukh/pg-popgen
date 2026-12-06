/* Mouaaz: genotype run storage and operations. Only text output expands runs.
 * Storage: varlena header, region, run count, (value,length) int32 pairs.
 * All constructed values have positive maximal runs covering exactly the region.
 */
#include "postgres.h"
#include <ctype.h>
#include "fmgr.h"
#include "funcapi.h"
#include "lib/stringinfo.h"
#include "miscadmin.h"
#include "utils/builtins.h"
#include "utils/memutils.h"
#include "varatt.h"
#include "genotype.h"

static const char symbols[] = "012?";

// EXAMPLE
// SELECT genotype(
//     '1:1-3 AGN'::dna,
//     '1:1-3 GGG'::dna,
//     '1:1-3 AAA'::dna
// );



// 
void
genotype_builder_init(GenotypeBuilder *b, const GenomicRegion *r)
{
    region_make(r->chrom, r->start, r->end, &b->region);
    b->capacity = 0;
    b->nruns = 0;
    b->length = 0;
    b->runs = NULL;
}



// This function prevents adding too many position
void
genotype_builder_append(GenotypeBuilder *b, int32 value, int32 length)
{
    // value should not be negative, the run must have atleast 1 position, the run must fit within the regions remaining pos
    if (value < 0 || value > GENOTYPE_UNKNOWN || length <= 0 || length > region_length(&b->region) - b->length)
        ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                       errmsg("invalid genotype run or region coverage")));

    // here we decide whether to extend the last run or create a new one.
    if (b->nruns > 0 && b->runs[b->nruns - 1].value == value)
        b->runs[b->nruns - 1].length += length;

    // we get into this else block when there are no runs yet or the new value differs from the last run
    else
    {   // here we first check whether we have the capacity to store more runs
        
        // In the start both runs and capacity are at zero so
        if (b->nruns == b->capacity)
        {
            // GenotypeRun - bytes needed for one run -> One run (value(4 bytes) , length (4 bytes)) = 8 bytes
            // MaxAllocSize -> 0x3fffffff -> 1,073,741,823 bytes, or 1 GiB minus 1 byte
            Size maxruns = (MaxAllocSize - GENOTYPE_HDRSZ) / sizeof(GenotypeRun);
            Size capacity = b->capacity ? (Size) b->capacity * 2 : 16;
            capacity = Min(capacity, maxruns);
            
            // Now here if runs req have exceeded capacity then we throw an error
            if (capacity <= (Size) b->nruns)
                ereport(ERROR, (errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
                               errmsg("genotype has too many runs")));

            // if we have space to allocate then we do that by resizing
            b->runs = b->runs ? repalloc(b->runs, capacity * sizeof(GenotypeRun))
                             : palloc(capacity * sizeof(GenotypeRun));

            // here we get how many run slots are available
            b->capacity = (int32) capacity;
        }

        // now we store the new run 
        b->runs[b->nruns].value = value;
        b->runs[b->nruns].length = length;
        // increases the run count
        b->nruns++;
    }
    // This updates the total number of positions
    b->length += length;
}



// It turns the temp builder into the final genotype
// and makes sure that we have'nt stopped with less position
Genotype *
genotype_builder_finish(GenotypeBuilder *b)
{
    Size size;
    Genotype *g;
    
    // here we check that whether we have added enough positions to cover the region
    if (b->length != region_length(&b->region))
        ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                       errmsg("genotype length does not match its region")));

    // How many bytes the finished genotype needs
    // Total bytes = header bytes + (number of runs × bytes per run) 
    size = GENOTYPE_HDRSZ + (Size) b->nruns * sizeof(GenotypeRun);
    g = palloc0(size);
    SET_VARSIZE(g, size);
    
    // Copy the builder’s chromosome, start and end into the final genotype.
    g->region = b->region;
    // Copy the number of runs into the final genotype.
    g->nruns = b->nruns;
    
    // here we copy the actual runs from builder into the genotype
    // memcpy(destination, source, number_of_bytes);
    memcpy(g->runs, b->runs, (Size) b->nruns * sizeof(GenotypeRun));
    // free the builder's memory
    pfree(b->runs);

    // reset the builder, capacity, runs and length
    b->runs = NULL;
    b->capacity = b->nruns = b->length = 0;
    
    return g;
}



// This converts text supplied by a user into our stored genotype
// eg: SELECT '1:1-6 00111?'::genotype;
// on the above query, postgresql calls the below function
PG_FUNCTION_INFO_V1(genotype_in);
Datum
genotype_in(PG_FUNCTION_ARGS)
{
    const char *input = PG_GETARG_CSTRING(0); // Get the first argument as a C string and call it input
    const char *p;
    const char *letters;
    const char *end;

    GenomicRegion r; // Holds the parsed chromosome, start and end.
    GenotypeBuilder b; // Our temporary builder for creating runs.

    int32 i = 0;
    int32 n;
    
    // this reads the region, stores its information in r, and sets p to where it stopped:
    region_parse(input, &p, input, "genotype", &r);
    
    // if there is no space between region and values
    if (!isspace((unsigned char) *p))
        ereport(ERROR, (errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
                       errmsg("genotype requires a space between region and values")));
    
    // we move p by one space
    while (isspace((unsigned char) *p)) p++;
    letters = p;

    // Keep moving while we haven’t reached the end or any whitespace
    while (*p && !isspace((unsigned char) *p)) p++;
    end = p; // end points at the value after the last one

    // this skips spaces after the genotype values
    while (isspace((unsigned char) *p)) p++;
    n = region_length(&r);

    // Here we check whether there is extra text or is the no of values wrong
    if (*p || end - letters != n)
        ereport(ERROR, (errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
                       errmsg("genotype requires exactly one value per region position")));
    
    // here we initiate the builder r contains chromo, start, end                   
    genotype_builder_init(&b, &r);

    while (i < n)
    {
        int32 begin = i;
        char c = letters[i];

        int32 value;
        CHECK_FOR_INTERRUPTS();

        // here we translate the character into its internal number
        // Character → Internal value
        // '0'       → 0
        // '1'       → 1
        // '2'       → 2
        // '?'       → 3
        // Anything else → error

        if (c == '?') value = GENOTYPE_UNKNOWN;
        else if (c >= '0' && c <= '2') value = c - '0';
        else
            ereport(ERROR, (errcode(ERRCODE_INVALID_TEXT_REPRESENTATION),
                           errmsg("invalid genotype value \"%c\" at position %d", c, r.start + i)));
        
        // here we count consecutive copies of that character
        do
        {
            i++;
            if ((i & 4095) == 0) CHECK_FOR_INTERRUPTS();
        } while (i < n && letters[i] == c);
        
        // here we append the value,length of the run in the builder
        genotype_builder_append(&b, value, i - begin);
    }

    // finish the genotype and return its pointer
    PG_RETURN_POINTER(genotype_builder_finish(&b));
}


// now this converts our stored genotype back into readable text
PG_FUNCTION_INFO_V1(genotype_out);
Datum
genotype_out(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);

    // Convert the region into text:
    char *prefix = region_to_cstring(&g->region);

    // Count the characters in that prefix:
    Size plen = strlen(prefix);
    Size n = genotype_length(g);
    
    char *out; // point to output string
    char *p; // noves through the memory as we write characters
    int32 i; // index used to loop over runs
    
    if (n > MaxAllocSize - plen - 2)
        ereport(ERROR, (errcode(ERRCODE_PROGRAM_LIMIT_EXCEEDED),
                       errmsg("genotype text output is too large")));
    
    out = palloc(plen + n + 2);
    memcpy(out, prefix, plen);
    out[plen] = ' ';
    // now the final output would be like this 
    p = out + plen + 1;
    // here + 1 skips the separating space

    for (i = 0; i < g->nruns; i++)
    {
        CHECK_FOR_INTERRUPTS();
        // here eg: run (0,2)
        memset(p, symbols[g->runs[i].value], g->runs[i].length);
        p += g->runs[i].length; // as per eg: move 2 positions and then start writing again
    }

    *p = '\0';
    pfree(prefix);
    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_CSTRING(out);
}



// It retrieves just the region from a stored genotype.
static GenomicRegion // chromo, start, end
genotype_fetch_region(Datum datum)
{
    // extracts only the region
    struct varlena *slice = PG_DETOAST_DATUM_SLICE(datum, 0, sizeof(GenomicRegion));
    
    GenomicRegion r;
    // copies the region into the local region for returning
    memcpy(&r, VARDATA(slice), sizeof(r));
    pfree(slice);
    
    return r;
}


// this will handle SQL calls like
// SELECT region('2:101-106 00111?'::genotype);
PG_FUNCTION_INFO_V1(genotype_region_fn);
Datum
genotype_region_fn(PG_FUNCTION_ARGS)
{
    GenomicRegion *r = palloc(sizeof(GenomicRegion));
    *r = genotype_fetch_region(PG_GETARG_DATUM(0));
    PG_RETURN_POINTER(r);
}


// this will returns how many positions the genotype covers.
// SELECT length('2:101-106 00111?'::genotype);
PG_FUNCTION_INFO_V1(genotype_length_fn);
Datum
genotype_length_fn(PG_FUNCTION_ARGS)
{
    // r = chromosome, start, end 
    GenomicRegion r = genotype_fetch_region(PG_GETARG_DATUM(0));
    // length = end - start + 1
    PG_RETURN_INT32(region_length(&r));
}


// this will find the genotype value at a particular chromosome position
// SELECT get('2:101-106 00111?'::genotype, 103);
PG_FUNCTION_INFO_V1(genotype_get);
Datum
genotype_get(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0); // 1st arg

    int32 pos = PG_GETARG_INT32(1); // 2nd arg
    int32 offset, value, length;
    int32 answer = GENOTYPE_UNKNOWN; // in the start, ans is unknown
    
    GenotypeIter it; // we will use this to walk through the runs
    
    // now we check whether "pos" inside the genotype's region
    if (pos < g->region.start || pos > g->region.end)
    {
        PG_FREE_IF_COPY(g, 0);
        PG_RETURN_NULL();      
    }

    pos -= g->region.start;
    // start the iteration over genotype
    genotype_iter_init(&it, g);
    
    // while iteration is going
    while (genotype_iter_next(&it, &offset, &value, &length))
    {   
        if (pos < offset + length) { answer = value; break; }
        CHECK_FOR_INTERRUPTS();
    }
    
    PG_FREE_IF_COPY(g, 0);
    // we return null if the value is 3 which is ? or NULL
    if (answer == GENOTYPE_UNKNOWN) PG_RETURN_NULL();
    // otherwise we return the answer
    PG_RETURN_INT16((int16) answer);
}


// this creates a new genotype containing only a requested smaller region.
PG_FUNCTION_INFO_V1(genotype_substr);
Datum
genotype_substr(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    GenomicRegion *r = PG_GETARG_GENOMIC_REGION_P(1);

    GenotypeBuilder b; // builds new genotype
    GenotypeIter it;  // walks through the orig runs
    Genotype *result; // points to the finished genotype
    
    int32 from, until, offset, value, length;
    
    region_check_inside(&g->region, r); // check whether the requested region is on the same chromosome or not
    
    from = r->start - g->region.start;
    until = r->end - g->region.start + 1;    /* exclusive relative endpoint */
    
    genotype_builder_init(&b, r); // builds the result for the requested region.
    genotype_iter_init(&it, g); // walks through the original genotype’s runs.
    
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        int32 left = Max(from, offset); // whichever starts later—the slice or the run.
        int32 right = Min(until, offset + length); // whichever ends earlier—the slice or the run.
        
        if (left < right) // If there is an overlap, append only that overlapping portion.
            genotype_builder_append(&b, value, right - left);
        
        if (offset + length >= until) 
            break; // Once the current run reaches or passes the slice’s end, stop becuz we've got everything
        
        CHECK_FOR_INTERRUPTS();
    }

    result = genotype_builder_finish(&b); // get the finished genotype
    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_POINTER(result); // return result
}


//  this counts how many positions contain 0, 1, 2, or ?.
// SELECT * FROM counts('2:101-106 00111?'::genotype);
PG_FUNCTION_INFO_V1(genotype_counts);
Datum
genotype_counts(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0);
    int64 sums[4] = {0, 0, 0, 0}; // we have four counters all start at zero:
    Datum values[4];

    bool nulls[4] = {false, false, false, false};
    
    TupleDesc desc;
    HeapTuple tuple;
    GenotypeIter it;
    int32 offset, value, length;
    
    int i;

    // kind of result is this function expected to return?”
    if (get_call_result_type(fcinfo, NULL, &desc) != TYPEFUNC_COMPOSITE)
        ereport(ERROR, (errmsg("counts requires a composite result type")));
    desc = BlessTupleDesc(desc);

    // now we start counting by iterating over the genotype
    genotype_iter_init(&it, g);

    // while we are counting
    while (genotype_iter_next(&it, &offset, &value, &length))
    {
        // Add the run’s length to the counter for its value.
        sums[value] += length;
        CHECK_FOR_INTERRUPTS();
    }

    for (i = 0; i < 4; i++) values[i] = 
        Int64GetDatum(sums[i]);

    // this builds the results row -> desc (columns), values (our four counts), nulls(false/true)
    tuple = heap_form_tuple(desc, values, nulls);
    
    PG_FREE_IF_COPY(g, 0);
    PG_RETURN_DATUM(HeapTupleGetDatum(tuple)); // we return the tuple
}


// this hecks whether a genotype matches a pattern at the pattern’s specified positions.
bool
genotype_matches(const Genotype *g, const Genotype *pattern)
{
    int32 gi = 0, pi = 0; // this tracks which run we're reading
    int32 gend;
    int32 pos, end;
    int32 premaining;

    // here we check that the pattern needs to be on the same chromo level and fully inside the genotype region
    if (!region_contains(&g->region, &pattern->region)) 
        return false;
    
    pos = pattern->region.start - g->region.start;
    end = pattern->region.end - g->region.start + 1;

    // this marks where the current run stops.
    gend = g->runs[0].length;
    
    // If the current run ends before or exactly at our starting offset, move to the next run.
    while (gend <= pos)
    {
        gi++;
        gend += g->runs[gi].length;
        CHECK_FOR_INTERRUPTS();
    }
    
    // Set the number of positions left in the first pattern run.
    premaining = pattern->runs[0].length;
    
    // while patter is less than the end 
    // overlap tells us how many positions we can compare before either current run ends.
    while (pos < end)
    {
        int32 overlap = Min(gend - pos, premaining);
        int32 wanted = pattern->runs[pi].value;
        if (wanted != GENOTYPE_UNKNOWN && wanted != g->runs[gi].value)
            return false;

        pos += overlap;
        premaining -= overlap;

        if (pos == end) break; // check the whole pattern is finished
        if (pos == gend) { gi++; gend += g->runs[gi].length; } // this checks whether we've finished the current genotype run
        if (premaining == 0) { pi++; premaining = pattern->runs[pi].length; } // this checks whether we've finished the current pattern run
        CHECK_FOR_INTERRUPTS();
    }
    return true;
}


// this is a  SQL wrapper that calls genotype_matches().
// SELECT '2:101-106 00111?'::genotype
//     @> '2:102-104 0?1'::genotype;
PG_FUNCTION_INFO_V1(genotype_contains);
Datum
genotype_contains(PG_FUNCTION_ARGS)
{
    Genotype *g = PG_GETARG_GENOTYPE_P(0); // first arg -> genotype
    Genotype *p = PG_GETARG_GENOTYPE_P(1); // second arg -> pattern

    // call the matching login, returns true or fales
    bool result = genotype_matches(g, p);
    
    PG_FREE_IF_COPY(g, 0);
    PG_FREE_IF_COPY(p, 1);
    PG_RETURN_BOOL(result); // returns the result to user
}
