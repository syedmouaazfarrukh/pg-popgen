/*
 * popgen.c -- the one module declaration of the popgen shared library.
 *
 * Owner: Harry (build wiring).  Bootstrapped by YANIS so that the region/DNA part
 * can be built and tested; keep PG_MODULE_MAGIC in this file only.
 */
#include "postgres.h"
#include "fmgr.h"

PG_MODULE_MAGIC;
