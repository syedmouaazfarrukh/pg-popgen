# Working together

The immediate goal is the INFO-H417 submission and the team's understanding. Optional public-product and skill ideas live in [future/](future/README.md).

## A small change that another person can explain

1. Pick one item from [PROGRESS](PROGRESS.md) and state the expected behaviour.
2. Write examples and edge cases before implementation.
3. Implement one coherent capability, including its SQL registration.
4. Test successful cases, invalid input, and relevant boundaries.
5. Explain the representation, algorithm and trade-off to another team member.
6. Save evidence and update the tracker. Mark approval only after the team has given it.

AI assistance is allowed according to Mo's account of the instructor's policy. Everyone must still understand and be able to change the submitted code. Do not paste in a whole module without being able to trace it.

## Review questions

- Does the change satisfy the handout?
- Are C memory ownership and lifetimes clear?
- Do type validation, region bounds and unknown values behave consistently?
- Are required functions operating on packed data/runs?
- Could any index path miss a match?
- Are test expectations independent of the implementation?
- Are performance claims supported by real runs?

Use small commits. Never commit credentials, private data, or generated build products. Course data remains outside version control. Keep anonymised or synthetic examples suitable for sharing.

## Public release is a separate decision

There is no project license selected yet. A public repository is not automatically an open-source license grant. Before inviting outside reuse, agree on a license, review course-material redistribution and submission rules, and ensure all contributors agree. No public release is made by this scaffold.

## 🔌 Connections needed

The repository is available at https://github.com/syedmouaazfarrukh/pg-popgen. Local review requires no additional service; pushing requires repository write access.
