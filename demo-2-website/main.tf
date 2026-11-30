# Demo 2: website in Cloud Storage + function (Cloud Run functions) + Firestore database.
#
#   phone --(page files)--> bucket "website" (public read)
#   phone --(nickname)----> function "website-api" --(write)--> Firestore

locals {
  apis = [
    "storage.googleapis.com",
    "iam.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "serviceusage.googleapis.com",
    "run.googleapis.com",
    "cloudfunctions.googleapis.com",
    "cloudbuild.googleapis.com",
    "artifactregistry.googleapis.com",
    "firestore.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
  ]

  website_origin = "https://storage.googleapis.com"

  web_content_types = {
    html = "text/html; charset=utf-8"
    js   = "application/javascript; charset=utf-8"
    css  = "text/css; charset=utf-8"
    svg  = "image/svg+xml"
    png  = "image/png"
    ico  = "image/x-icon"
  }
}

resource "google_project_service" "apis" {
  for_each           = toset(local.apis)
  service            = each.value
  disable_on_destroy = false
}

resource "random_id" "suffix" {
  byte_length = 3
}

# ---------------------------------------------------------------- Firestore

resource "google_firestore_database" "db" {
  name                    = "supermocna-${random_id.suffix.hex}"
  location_id             = var.region
  type                    = "FIRESTORE_NATIVE"
  deletion_policy         = "DELETE"
  delete_protection_state = "DELETE_PROTECTION_DISABLED"

  depends_on = [google_project_service.apis]
}

# ---------------------------------------------------------------- service accounts (least privilege)

# Runtime identity of the function: only read/write Firestore documents.
resource "google_service_account" "fn_runtime" {
  account_id   = "fn-website"
  display_name = "Demo 2: website function (Firestore only)"
  depends_on   = [google_project_service.apis]
}

resource "google_project_iam_member" "fn_runtime_firestore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.fn_runtime.email}"
}

# Build identity (Cloud Build): a dedicated account instead of the default Compute Engine account.
resource "google_service_account" "fn_build" {
  account_id   = "fn-build"
  display_name = "Demo 2: function build"
  depends_on   = [google_project_service.apis]
}

resource "google_project_iam_member" "fn_build" {
  for_each = toset([
    "roles/cloudbuild.builds.builder",
    "roles/logging.logWriter",
    "roles/artifactregistry.writer",
    "roles/storage.objectViewer",
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.fn_build.email}"
}

# IAM changes propagate with a delay; without a pause the first function build can fail.
resource "time_sleep" "iam" {
  create_duration = "60s"
  depends_on = [
    google_project_iam_member.fn_build,
    google_project_iam_member.fn_runtime_firestore,
  ]
}

# ---------------------------------------------------------------- function

resource "google_storage_bucket" "source" {
  name                        = "demo2-source-${random_id.suffix.hex}"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true

  soft_delete_policy {
    retention_duration_seconds = 0
  }

  depends_on = [google_project_service.apis]
}

data "archive_file" "fn" {
  type        = "zip"
  source_dir  = "${path.module}/function"
  output_path = "${path.module}/build/function.zip"
  excludes    = ["__pycache__", ".venv", "test_main.py"]
}

resource "google_storage_bucket_object" "fn_zip" {
  name   = "function-${data.archive_file.fn.output_md5}.zip"
  bucket = google_storage_bucket.source.name
  source = data.archive_file.fn.output_path
}

resource "google_cloudfunctions2_function" "api" {
  name        = "website-api"
  location    = var.region
  description = "Demo website API: record a visit (nickname) and return stats."

  build_config {
    runtime         = "python312"
    entry_point     = "api"
    service_account = google_service_account.fn_build.id
    source {
      storage_source {
        bucket = google_storage_bucket.source.name
        object = google_storage_bucket_object.fn_zip.name
      }
    }
  }

  service_config {
    min_instance_count = 0
    max_instance_count = var.max_instances
    # Many requests per instance so ~50 phones opening the link at once don't queue;
    # concurrency above 1 needs a full vCPU. The in-process stats cache is shared per instance.
    max_instance_request_concurrency = var.concurrency
    available_cpu                    = "1"
    available_memory                 = "512M"
    timeout_seconds                  = 30
    ingress_settings                 = "ALLOW_ALL"
    service_account_email            = google_service_account.fn_runtime.email
    environment_variables = {
      ALLOWED_ORIGIN     = local.website_origin
      FIRESTORE_DATABASE = google_firestore_database.db.name
    }
  }

  depends_on = [time_sleep.iam, google_firestore_database.db]
}

# The function is public: the page calls it from the browser without signing in.
resource "google_cloud_run_v2_service_iam_member" "api_public" {
  project  = var.project_id
  location = var.region
  name     = google_cloudfunctions2_function.api.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# ---------------------------------------------------------------- website (static files)

resource "google_storage_bucket" "website" {
  name                        = "demo2-website-${random_id.suffix.hex}"
  location                    = var.region
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "inherited"
  force_destroy               = true

  soft_delete_policy {
    retention_duration_seconds = 0
  }

  depends_on = [google_project_service.apis]
}

# Public read of the page files: deliberately on this bucket only.
resource "google_storage_bucket_iam_member" "website_public" {
  bucket = google_storage_bucket.website.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}

resource "google_storage_bucket_object" "web" {
  for_each     = fileset("${path.module}/web", "**")
  bucket       = google_storage_bucket.website.name
  name         = each.value
  source       = "${path.module}/web/${each.value}"
  content_type = lookup(local.web_content_types, reverse(split(".", each.value))[0], "application/octet-stream")
  # Public objects are cached for an hour by default; no-cache makes changes visible right away.
  cache_control  = "no-cache, max-age=0"
  source_md5hash = filemd5("${path.module}/web/${each.value}")
}

resource "google_storage_bucket_object" "config" {
  bucket        = google_storage_bucket.website.name
  name          = "config.json"
  content_type  = "application/json"
  cache_control = "no-cache, max-age=0"
  content = jsonencode({
    apiUrl          = google_cloudfunctions2_function.api.service_config[0].uri
    title           = var.title
    socials         = var.socials
    congrats        = var.congrats
    congratsMessage = var.congrats_message
  })
}
