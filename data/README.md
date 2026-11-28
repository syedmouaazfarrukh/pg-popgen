# Course data

Obtain `genomics-dataset.zip` through the course. It is not redistributed here. Put local extraction under `data/local/`, ignored by Git.

Archive files: README.txt, schema.sql, load.sql, tables.sql, species.csv, individual.csv, raw_seq.tsv.

The loader uses relative paths: run it from the extracted `genomics-dataset/` directory in a dedicated course database. Raw data does not require the extension; tables.sql does.

Metadata expectations: 300 wolves, 120 foxes, 120 jackals; 3,240 raw/DNA copy rows, 1,620 genotype rows and 9 reference rows after correct derivation. These are calculated expectations, not observed results.

Do not overwrite a teammate's database or commit course inputs, credentials or private data. Use small synthetic fixtures for shareable tests.

## 🔌 Connections needed

Course access supplies the archive; a verified database environment enables loading.
