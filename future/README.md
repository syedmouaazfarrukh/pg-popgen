# Future exploration — working name: PostDNA

**Optional work led by Mo, outside the INFO-H417 team commitment.** The team is responsible for the [course project](../README.md), not this roadmap. Other collaborators may join a separate effort later.

Status: an idea and discovery plan. No public product, external contributors, package-name availability, license, production readiness or user demand is claimed.

## Why keep this idea?

The course could leave us with two reusable things:
1. A small, well-explained PostgreSQL extension for a particular population-genetics workflow.
2. A tested process for building, reviewing and learning an extension.

Both might help others. Establish that through use; making a repository public does not automatically create a community.

## The possible product

A modest initial description:

> A PostgreSQL extension for compact genotype storage and anchored mutation-pattern queries, with reproducible tests and clear SQL examples.

“PostDNA” is provisional. Check repository, package and naming conflicts before choosing it. The course repository can remain `pg-popgen` even if a separate public project uses another name.

PostGIS is an analogy for domain-aware database operations, not a promise of comparable breadth. Biology extensions and mature external tools already exist. See [sources](../docs/sources.md) for PostBIS, BCFtools, RDKit and related examples.

## What could be useful to a real user?

A researcher might want to combine sample metadata with genetic filtering in one SQL query. The opportunity could be easier workflows, inspectable algorithms, reproducible installation, or a measured storage/search benefit for a particular workload.

Ask:
- What question does the person ask repeatedly?
- What data format and scale do they actually use?
- Which existing tools work well, and where is the friction?
- Would an extension simplify their workflow enough to justify maintenance?
- Does their hosting environment permit a custom native extension?

Our course model is simplified. It does not retain all information used in real variant analysis, establish clinical meaning, or prove relationships. Expanding it requires domain input.

## Two possible outputs

| Track | Potential output | What would validate it |
|---|---|---|
| PostDNA exploration | A small maintained extension with a clear use case | An outside user completes a useful task and reproduces the result |
| Extension builder + tutor skill | Instructions, templates and checks for building an understandable extension | It guides a second type that is not DNA |

The skill standardises a process, not every domain's semantics. First check whether an existing type, domain, SQL function, or established extension solves the need.

## Proposed skill workflow

1. Collect example values, invalid inputs, desired queries, scale and PostgreSQL target.
2. Compare existing options and justify the extension boundary.
3. Specify representation, operations, errors and invariants.
4. Generate a small scaffold and implement one capability.
5. Explain it; ask the learner to trace an input and direct a change.
6. Validate against independent oracles and realistic benchmarks.
7. Package documentation and evidence; record supported versions and limits.

No skill has been created or installed. Build the course example first, then extract the steps that worked. Storage and indexing still require design and review.

## A second example to test generalisation

**Machine-state sequences:** off, idle, running, fault. Repeated states may benefit from runs, slicing and duration/count operations. This is a hypothetical experiment, not a confirmed customer requirement. Time units, sampling intervals and missing measurements must be specified; do not merely rename genotype variables.

**Urdu / Punjabi:** normal UTF-8 text already stores these scripts. A specialised problem might concern search, transliteration, normalisation or cross-script matching. It would not automatically justify a native storage type; investigate existing text-search facilities first.

## Discovery and release stages

| Stage | Action | Advance only when |
|---|---|---|
| A | Complete course project and understanding exercises | Required evidence exists; course scope is not displaced |
| B | Compare existing projects and speak with a domain user | One concrete unmet workflow is documented |
| C | Try a minimal real-format import and useful query | Correctness and usefulness are reproducible |
| D | Extract the extension-building skill | A second example works without DNA assumptions |
| E | Prepare public contribution and maintenance materials | License, provenance, version support, upgrades and ownership are agreed |

Possible contributions include import/export, operations, indexes, testing, packaging and tutorials. These are opportunities to assess, not commitments.

## What production would add

Version compatibility, safe memory handling, invalid-input robustness, migration tests, real genomic formats, realistic measurements and an identified maintainer. The classroom result does not establish these automatically.

Before publication, choose an open-source license with contributor agreement and establish which course assets can be redistributed. Keep supplied data and handouts outside public version control unless permission is clear.

## Next useful future action

After the prototype works, demonstrate one query to a genomics user and ask them to reproduce it with a small suitable dataset. Use feedback to decide whether to continue the extension, focus on teaching, contribute to an existing project, or stop.

## 🔌 Connections needed

| Item | Why | Needed before |
|---|---|---|
| Domain collaborator | Validate usefulness and biological assumptions | Claims beyond the classroom |
| Suitable data with clear reuse terms | Test real formats and workloads | Public examples |
| License and contributor agreement | Establish reuse/contribution terms | Open-source release |
| Target PostgreSQL/hosting environment | Establish compatibility | Supporting deployments |
