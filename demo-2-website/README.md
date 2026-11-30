# Demo 2: website in Cloud Storage + function + Firestore

Business case: [`CASE.md`](CASE.md). Architecture: [`ARCHITECTURE.md`](ARCHITECTURE.md).

A page in Cloud Storage, a Cloud Run function (Python) and a Firestore database: participant nicknames, counters, links and a congratulations banner. Moderation, data stored and troubleshooting are in the [root README](../README.md#demo-2-website).

```bash
cd demo-2-website
cp terraform.tfvars.example terraform.tfvars   # project_id, socials
terraform init
terraform plan                                 # what will be created
terraform apply                                # create it
terraform output website_url                   # public page address
```
