# Demo 1: private bucket with sample files

resource "google_project_service" "apis" {
  for_each = toset([
    "storage.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com", # signing URLs on behalf of a service account
  ])
  service            = each.value
  disable_on_destroy = false
}

resource "random_id" "suffix" {
  byte_length = 3
}

# Location, default class, IAM-only access, no public sharing.
resource "google_storage_bucket" "files" {
  name          = "demo1-files-${random_id.suffix.hex}"
  location      = var.region
  storage_class = "STANDARD"
  force_destroy = true

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Bucket labels (merged with default_labels from versions.tf).
  labels = {
    team = "marketing"
  }

  # Object versioning.
  versioning {
    enabled = true
  }

  # Soft delete: 7 days (the default, set explicitly).
  soft_delete_policy {
    retention_duration_seconds = 604800
  }

  # Lifecycle rules. Autoclass is off because it can't be combined with SetStorageClass rules.
  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
    condition {
      age                   = 30
      matches_storage_class = ["STANDARD"]
    }
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "ARCHIVE"
    }
    condition {
      age                   = 365
      matches_storage_class = ["NEARLINE"]
    }
  }

  # Housekeeping: delete noncurrent versions 30 days after they were replaced.
  lifecycle_rule {
    action {
      type = "Delete"
    }
    condition {
      days_since_noncurrent_time = 30
      with_state                 = "ARCHIVED"
    }
  }

  # Retention: off by default (it would block cleanup). Bucket Lock is never set in demo code.
  dynamic "retention_policy" {
    for_each = var.retention_seconds > 0 ? [1] : []
    content {
      retention_period = var.retention_seconds
      is_locked        = false
    }
  }

  depends_on = [google_project_service.apis]
}

# Sample files; the PDF goes straight to the Nearline class.
locals {
  sample_files = fileset("${path.module}/sample-files", "*")
  content_types = {
    pdf = "application/pdf"
    png = "image/png"
  }
  storage_classes = {
    "sample-500kb.pdf" = "NEARLINE"
  }
}

resource "google_storage_bucket_object" "files" {
  for_each      = local.sample_files
  bucket        = google_storage_bucket.files.name
  name          = each.value
  source        = "${path.module}/sample-files/${each.value}"
  content_type  = lookup(local.content_types, reverse(split(".", each.value))[0], "application/octet-stream")
  storage_class = lookup(local.storage_classes, each.value, "STANDARD")
}

# Who gets what access: least privilege on the bucket, not the whole project.
resource "google_service_account" "app" {
  account_id   = "demo1-app"
  display_name = "Demo 1: app that uploads files"
  depends_on   = [google_project_service.apis]
}

resource "google_storage_bucket_iam_member" "app_creator" {
  bucket = google_storage_bucket.files.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.app.email}"
}

resource "google_storage_bucket_iam_member" "viewer" {
  count  = var.viewer_member == "" ? 0 : 1
  bucket = google_storage_bucket.files.name
  role   = "roles/storage.objectViewer"
  member = var.viewer_member
}

# Signed URLs are signed with a service account that can read this bucket.
resource "google_storage_bucket_iam_member" "app_viewer" {
  bucket = google_storage_bucket.files.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.app.email}"
}

resource "google_service_account_iam_member" "url_signer" {
  count              = var.signer_member == "" ? 0 : 1
  service_account_id = google_service_account.app.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = var.signer_member
}
