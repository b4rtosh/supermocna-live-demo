output "bucket" {
  value = google_storage_bucket.files.name
}

output "console_url" {
  value = "https://console.cloud.google.com/storage/browser/${google_storage_bucket.files.name}?project=${var.project_id}"
}

output "signed_url_command" {
  description = "Prints a signed link to the sample PDF that is valid for 1 hour."
  value       = "gcloud storage sign-url gs://${google_storage_bucket.files.name}/sample-500kb.pdf --duration=1h --impersonate-service-account=${google_service_account.app.email} --region ${var.region}"
}
