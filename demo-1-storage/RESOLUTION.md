## What we need to solve

| Business need | How Cloud Storage answers it |
|---|---|
| One place for all files, stored in Poland (data residency) | A bucket in `europe-central2 (Warsaw)`, private by default |
| Pay less for files nobody opens | Storage classes (Standard, Nearline, Archive) and labels that show who owns the cost |
| Don't think about moving old files by hand | Lifecycle rules or Autoclass move files to cheaper classes over time |
| Recover from a mistake (overwrite, delete) | Object versioning and soft delete |
| Keep documents untouched for a set period; share one file with an outsider | Retention policy; a signed URL that works for 1 hour without a Google account |
| Each team sees only what it needs | IAM roles granted on the bucket (least privilege) |

How to run it: [`README.md`](README.md). Architecture: [`ARCHITECTURE.md`](ARCHITECTURE.md).
