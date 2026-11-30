# Demo 1: files in Cloud Storage

Business case: [`CASE.md`](CASE.md). Architecture: [`ARCHITECTURE.md`](ARCHITECTURE.md).

Everything is created with **Terraform**, and nothing is clicked in the console. In each step, open the relevant block in `main.tf`, run `terraform plan` / `terraform apply` if the step changes something, then check the result with a read-only command or in the console view (`terraform output console_url`).

```bash
cd demo-1-storage
cp terraform.tfvars.example terraform.tfvars   # set project_id, signer_member (signed URLs), retention_seconds = 0
terraform init
terraform plan
terraform apply
B=gs://$(terraform output -raw bucket)
```

Keep `retention_seconds = 0` in `terraform.tfvars` for the start: retention is switched on in step 5, and it would block step 4.

## 1. Create a bucket

`main.tf` → `google_storage_bucket.files`:
- `location = var.region`: `europe-central2 (Warsaw)`. Dual-region and Multi-region are other options.
- `storage_class = "STANDARD"`: the default class for new files.
- `uniform_bucket_level_access = true` and `public_access_prevention = "enforced"`: access only through IAM, never public.
- `soft_delete_policy`: 7 days.

`terraform plan` shows what will be created; `terraform apply` creates it.

```bash
gcloud storage buckets describe $B
```

## 2. Files, class, labels

`main.tf` → `google_storage_bucket_object.files` uploads both files from `sample-files/`. `local.storage_classes` puts `sample-500kb.pdf` straight into **Nearline**, and the PNG stays Standard.

Labels: `labels = { team = "marketing" }` on the bucket, merged with `default_labels` (`project`, `environment`) from `versions.tf`. These labels are used to split costs in billing reports.

```bash
gcloud storage ls --long $B                          # storage class column
gcloud storage buckets describe $B --format="value(labels)"
```

## 3. Lifecycle rules and Autoclass

`main.tf` → the `lifecycle_rule` blocks:
1. Standard → Nearline after 30 days.
2. Nearline → Archive after 365 days.
3. Housekeeping: delete noncurrent versions 30 days after they were replaced.

The effect is not visible right away: rule changes can take up to 24 h to apply. Autoclass is off on purpose because it can't be combined with SetStorageClass rules.

```bash
gcloud storage buckets describe $B --format="json(lifecycle_config)"
```

## 4. Delete a file and recover it

`main.tf` → `versioning { enabled = true }`. Terraform creates the safety net, and the "accident" is staged from Cloud Shell:

1. Upload `zdjecie-produktu.png` again to overwrite it → 2 versions.
2. Delete it → the older versions are still there → restore one.
3. Soft delete: with versioning on, deleting a live file only turns it into a noncurrent version. Only a **deleted noncurrent version** goes to soft delete. So delete one noncurrent version, find it among the soft-deleted objects, and restore it.

```bash
gcloud storage cp sample-files/zdjecie-produktu.png $B
gcloud storage rm $B/zdjecie-produktu.png
gcloud storage ls --all-versions $B/zdjecie-produktu.png          # generation numbers
gcloud storage cp "$B/zdjecie-produktu.png#<GENERATION>" $B/zdjecie-produktu.png   # restore a version
gcloud storage rm "$B/zdjecie-produktu.png#<OTHER_GENERATION>"   # delete a noncurrent version -> soft delete
gcloud storage ls --soft-deleted $B                               # it's in soft delete now
gcloud storage restore "$B/zdjecie-produktu.png#<OTHER_GENERATION>"  # restore from soft delete
```

## 5. Retention and signed URLs

1. `main.tf` → `retention_policy` (with `is_locked = false`). Switch it on with `terraform apply -var retention_seconds=300`, then try to delete the PDF → denied.
2. **Bucket Lock is not set in this code**: locking a retention policy is irreversible.
3. Signed URL: `signer_member` may sign as the `demo1-app` service account, which can read the bucket. The signed link opens on any device without a Google account, while the plain object URL is denied.

```bash
terraform apply -var retention_seconds=300
gcloud storage rm $B/sample-500kb.pdf        # fails: retention
$(terraform output -raw signed_url_command)   # prints a link valid for 1 h
```

## 6. Who gets what access

`main.tf` → the `google_storage_bucket_iam_member` resources: roles granted on the bucket, not on the whole project (least privilege). Grant read-only access to a second account through code:

```bash
terraform apply -var viewer_member=user:<email>   # roles/storage.objectViewer on the bucket
gcloud storage buckets get-iam-policy $B
```

## Cleanup

Retention set to 0 first, so the objects can be deleted:

```bash
terraform apply -var retention_seconds=0
terraform destroy
```

## Sample files

`sample-files/` holds a ~500 KB PDF (`sample-500kb.pdf`, Nearline) and a PNG (`zdjecie-produktu.png`, product photo).
