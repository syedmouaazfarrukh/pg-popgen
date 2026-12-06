/* Mouaaz: two DNA copies plus reference -> maximal genotype runs, directly.
 * Readers borrow fully detoasted DNA. Builder owns scratch in current context.
 * No expanded genotype text or array is constructed.
 */

 
//  Get inputs
//  → check matching regions
//  → initialise readers and builder
//  → compare each position
//  → append and merge runs
//  → finish the genotype
//  → release temporary input copies
//  → return the result
//  Get inputs → check regions → compare positions → append and merge runs → finish → clean up → return

#include "postgres.h" // PostgreSQL: Provides the basic PostgreSQL types and definitions.
#include "fmgr.h" // Foreign-language Manager: provides the function calling interface for PostgreSQL.
#include "miscadmin.h" // Miscellaneous administrative functions: Lets long-running code respond to query cancellation.
#include "varatt.h" // Variable-length attribute type: Provides macros for handling variable-length stored values..

#include "dna.h" // DNA sequence type: Lets us read the DNA copies and reference.
#include "genotype.h" // Genotype type: Provides the structures and builder interface for creating genotype runs..

// EXAMPLE
// SELECT genotype(
//     '1:1-3 AGN'::dna,
//     '1:1-3 GGG'::dna,
//     '1:1-3 AAA'::dna
// );


PG_FUNCTION_INFO_V1(genotype_build);

Datum
genotype_build(PG_FUNCTION_ARGS)
{
    // Get input values in respective pointers (c1 -> *a , c2-> *b , ref -> *ref)
    Dna *a = PG_GETARG_DNA_P(0);
    Dna *b = PG_GETARG_DNA_P(1);
    Dna *ref = PG_GETARG_DNA_P(2);
    
    GenomicRegion ar, br, rr;
    DnaIter ai, bi, ri;
    GenotypeBuilder builder;
    Genotype *result;
    
    // Initialize the variables for the iteration and the length of the DNA sequence.
    int32 i, n;
    
    // These copy each DNA's input region into its corresponding variable
    dna_region(a, &ar); 
    dna_region(b, &br); 
    dna_region(ref, &rr);
    
    // Here we check that 
    //      if the first copy's REGION differs from the second copy's region
    //      OR
    //      if the first copy's REGION differs from the refernce's region
    //      then stop with an error
    if (!region_equals(&ar, &br) || !region_equals(&ar, &rr))
        ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                       errmsg("genotype copies and reference must cover the same region - TESTING CHANGE")));

    // Get the length of the DNA sequence.
    n = dna_length(a);    
    
    // Initialize the DNA iterator for the first, second, and reference DNA sequences.
    dna_iter_init(&ai, a); 
    dna_iter_init(&bi, b); 
    dna_iter_init(&ri, ref); 

    // Initialize the empty genotype builder.
    genotype_builder_init(&builder, &ar);
    
    // At this point:
    //     inputs checked
    //     length calculated
    //     dna readers ready
    //     builder empty and ready

    // Iterate over the DNA sequence and build the genotype.
    for (i = 0; i < n; i++)
    {

        // As given in the example above
        // Position:  1  2  3
        // Copy a:    A  G  N
        // Copy b:    G  G  G
        // Reference: A  A  A

        // Get the next nucleotide from the first, second, and reference DNA sequences.
        int ac = dna_iter_next(&ai);
        int bc = dna_iter_next(&bi);
        int rc = dna_iter_next(&ri);
        
        // Initialize the value for the genotype.
        int value;

        // Check for interrupts every 4095 positions.
        if ((i & 4095) == 0) CHECK_FOR_INTERRUPTS();
        
        // The project specifies ? whenever either copy is unreadable.
        // So we apply that rule before validating a manually supplied reference.
        if (ac == DNA_N || bc == DNA_N)
            value = GENOTYPE_UNKNOWN;
        
        // A real species reference cannot be N when both copies are readable.
        // This explicit invalid-reference policy is outside the normal pipeline. */        
        else if (rc == DNA_N)
            ereport(ERROR, (errcode(ERRCODE_INVALID_PARAMETER_VALUE),
                           errmsg("reference is N at position %d but both copies are readable", ar.start + i)));
        
        else
            // In C, each comparison produces 1 for true** or 0 for false:
            value = (ac != rc) + (bc != rc);
        
        // Append the genotype to the builder.
        genotype_builder_append(&builder, value, 1);
        //                      where    what   how many positions
    }

    // Finish the genotype builder and return the result.
    result = genotype_builder_finish(&builder);
 
    // Free the DNA sequences if they were passed as arguments.
    PG_FREE_IF_COPY(a, 0); 
    PG_FREE_IF_COPY(b, 1); 
    PG_FREE_IF_COPY(ref, 2);

    // Return the result.
    PG_RETURN_POINTER(result);
}
