
## What we need to solve

| Business need | How Google Cloud answers it |
|---|---|
| Set it up quickly and repeatably, and tear it down cleanly | Infrastructure as code: one `terraform plan` / `terraform apply` / `terraform destroy` |
| A page that opens on any phone over HTTPS | Static files (HTML, JS, CSS) in a public Cloud Storage bucket |
| Save nicknames and count visitors without managing servers | A Cloud Run function (Python) behind the page, writing to Firestore |
| A traffic burst when the whole room opens the link | The function scales out automatically (`concurrency` × `max_instances`) |
| See what is happening behind the scenes | Firestore documents and function logs in the console |
| Predictable, near-zero cost; no surprise bill | Pay-per-request services, an instance cap (`max_instances`), billing reports |
| Collect as little personal data as possible | Only a nickname, a random browser ID and visit times; no names, no IPs in the database |
| Change the page live for everyone | Updating `config.json` with `terraform apply -var congrats=true`; phones pick it up within ~10 s |

How to run it: [`README.md`](README.md). Architecture: [`ARCHITECTURE.md`](ARCHITECTURE.md).