# Live Google Cloud demo – "SupermOcNA w IT" course

Code and configuration for two Google Cloud demos, run with Terraform from Cloud Shell.

| Folder | What it does |
|---|---|
| [`demo-1-storage/`](demo-1-storage/README.md) | Bucket in Terraform (classes, labels, lifecycle, versioning, soft delete, retention, IAM, signed URLs) + sample files |
| [`demo-2-website/`](demo-2-website/README.md) | Page in Cloud Storage + function (Cloud Run functions, Python) + Firestore: participant nicknames, counters, links, congratulations |

Each folder has its own Terraform state; `destroy` in one doesn't touch the other.

The page and API messages are in Polish because the participants read them. Everything else (code, comments, docs) is in English.

## Before the first run

1. Create a Google Cloud project in the console and note its **Project ID**.
2. Open **Cloud Shell** (`>_` icon in the console). Terraform and authentication are already set up.
3. Clone this repository:

```bash
gcloud config set project <PROJECT_ID>
git clone https://github.com/<login>/supermocna-live-demo.git
cd supermocna-live-demo
```

## Demo 1: files

Step-by-step guide: [`demo-1-storage/README.md`](demo-1-storage/README.md).

```bash
cd demo-1-storage
cp terraform.tfvars.example terraform.tfvars   # project_id, signer_member (signed URLs), retention_seconds = 0
terraform init && terraform apply
```

## Demo 2: website

```bash
cd demo-2-website
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars          # project_id, socials
terraform init
terraform plan                 # what will be created
terraform apply                # create it (first run takes a few minutes: APIs, database, function build)
terraform output website_url   # public page address
```

- **Congratulations**: `terraform apply -var congrats=true`. The page re-reads `config.json` every 10 s, so the banner appears on open pages without a refresh.
- **Behind the scenes**: `terraform output firestore_console`, `terraform output function_logs`.
- **Costs**: `terraform output billing_reports`.
- **Moderation**: hide an unwanted nickname in the Firestore console: collection `participants` → document → add field `hidden` (boolean) = `true`. The nickname disappears within seconds and does not come back on refresh. Deleting the document is not enough: the browser re-creates it on the next refresh. Hiding applies to that browser tab only: in a new tab the visitor gets a new ID and can enter a nickname again (switching to `localStorage` keeps one ID per browser). Hidden participants are not counted in the participant total.

Firestore data:
- `participants/{random browser UUID}` → `nick`, `first_visit`, `last_visit`, `visits`, optionally `hidden`
- `stats/page` → `views`

The database stores only the nickname, a random browser ID, visit times and the visit count, and no IP addresses. Note: Cloud Run request logs do contain the client IP (`remoteIp`), so treat the logs as personal data. The nickname is kept in `sessionStorage` (survives a refresh, not closing the tab); switching to `localStorage` is one line at the top of `web/app.js`.

The function handles up to `concurrency` × `max_instances` requests at once; raise `max_instances` if many people open the page at the same moment.

## Cleanup

```bash
cd demo-2-website && terraform destroy
cd ../demo-1-storage && terraform destroy
```

If Demo 1 retention is on, run `terraform apply -var retention_seconds=0` before its `destroy`. The surest way to remove everything: shut down the whole project in the console (IAM & Admin → Settings → Shut down).

## Troubleshooting

| Symptom | What to do |
|---|---|
| Function build fails with a permission error for `fn-build` | IAM hasn't propagated yet: wait a minute and run `terraform apply` again. |
| `Error 409` for Firestore after `destroy` + `apply` | A deleted database releases its name with a delay: wait a few minutes and retry. |
| Page shows "Strona jeszcze się konfiguruje" | `config.json` doesn't exist yet: check that `apply` finished. The page retries every 5 s. |
| Page shows "Serwer chwilowo nie odpowiada" | The function failed (e.g. Firestore permissions not propagated right after apply): check `terraform output function_logs`. |
| Page shows "Brak połączenia z serwerem" | Network problem, or too many requests at once: raise `max_instances`. |
| Browser: CORS error | The page must be opened from `https://storage.googleapis.com/...` (the function's `ALLOWED_ORIGIN`). |

## Running from your own machine (optional)

Install the Google Cloud CLI, then run `gcloud auth application-default login` and `gcloud auth application-default set-quota-project <PROJECT_ID>`. The rest is the same as in Cloud Shell.

## Function tests (offline)

```bash
cd demo-2-website/function
pip install -r requirements.txt
python -m unittest -v test_main
```
