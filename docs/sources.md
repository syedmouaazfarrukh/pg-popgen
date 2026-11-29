# Sources and reading

Reviewed for this scaffold on 2026-11-28. Links establish precedents and API concepts, not compatibility with the unverified course image.

## Assignment authority

- **Population Genomics Database Extension — INFOH417 2026–2027**, course handout, local filename `Database Project_ Genomic Data Types, Indexing, and Analysis.pdf`.
- **The project: a Population Genomics extension**, Gaspard Merten, ULB, 2026/27, local filename `slides_project.pdf`.
- **genomics-dataset.zip**, including README, schema.sql, load.sql, tables.sql and data.

Obtain these through the course. They are not copied into this repository. In Mo's workspace they remain in the sibling `Project/` folder. Course instructions override our summaries.

For exact handout pages, slide titles, PDF/printed numbering and dataset paths, use the [team guide reading map](team/README.md#14-find-the-original-course-material), also included on pages 14-16 of the printable guide. These references were checked against the local materials on 2026-11-29.

## PostgreSQL references

- [Extension packaging](https://www.postgresql.org/docs/current/extend-extensions.html): control file, versioned SQL, objects.
- [PGXS](https://www.postgresql.org/docs/current/extend-pgxs.html): build/install conventions.
- [C functions](https://www.postgresql.org/docs/current/xfunc-c.html): interfaces and loading.
- [User-defined types](https://www.postgresql.org/docs/current/xtypes.html): input/output, representation and TOAST.
- [GIN indexes and extensibility](https://www.postgresql.org/docs/current/gin.html): support functions and search modes.
- [User-defined aggregates](https://www.postgresql.org/docs/current/xaggr.html): state, combine, parallel aggregation.
- [CREATE DOMAIN](https://www.postgresql.org/docs/current/sql-createdomain.html): constrain an existing type without new native storage.

The `current` URLs move with releases. Use version-specific documentation when the course version is known.

## Existing tools

| Source | Relevance | Limit of comparison |
|---|---|---|
| [BCFtools](https://www.htslib.org/doc/bcftools.html) | Established compressed/indexed VCF/BCF tools | We do not replace the full workflow |
| [Micro B3 report, PostBIS section](https://microb3.mpi-bremen.de/sites/default/files/deliverables/MB3_D5_10_PU.pdf) | Historical biological sequence storage in PostgreSQL | Does not prove current maintenance/compatibility |
| [PostBIS source copy](https://github.com/no0p/postbis) | Existing source and installation precedent | Not a recommended dependency |
| [PostGIS introduction](https://postgis.net/docs/manual-dev/en/postgis_introduction.html) | Geographic types, operations and indexing | Much broader than our scope |
| [pgvector](https://github.com/pgvector/pgvector) | Vector storage and similarity | Not required for this project |
| [RDKit cartridge](https://www.rdkit.org/docs/Cartridge.html) | Molecular operations in PostgreSQL | Not a universal medical extension |

## Language-text comparison

[UTF-8 support](https://www.postgresql.org/docs/current/multibyte.html) allows ordinary text to store Urdu and Punjabi scripts. [Text-search configurations](https://www.postgresql.org/docs/current/textsearch-configuration.html) add parsing and dictionaries. Character storage and language-aware search are different problems.

## Images and provenance

Three diagrams were generated with the built-in image tool and visually inspected. [Images and exact prompts](images/README.md) are saved in the repository. Mermaid diagrams remain editable in Markdown. Images depict planned behaviour, not benchmark results.

## 🔌 Connections needed

Course access provides supplied files/environment. Public documentation is linked above.
