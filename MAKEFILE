EXTENSION   = popgen
MODULE_big  = popgen
OBJS        = src/popgen.o
DATA        = sql/popgen--1.0.sql

PG_CPPFLAGS = -I$(CURDIR)/include

PG_CONFIG ?= pg_config
PGXS := $(shell $(PG_CONFIG) --pgxs)
include $(PGXS)git