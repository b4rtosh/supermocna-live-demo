output "website_url" {
  description = "Public page address."
  value       = "https://storage.googleapis.com/${google_storage_bucket.website.name}/index.html"
}

output "api_url" {
  value = google_cloudfunctions2_function.api.service_config[0].uri
}

output "firestore_console" {
  value = "https://console.cloud.google.com/firestore/databases/${google_firestore_database.db.name}/data?project=${var.project_id}"
}

output "function_logs" {
  value = "https://console.cloud.google.com/run/detail/${var.region}/${google_cloudfunctions2_function.api.name}/logs?project=${var.project_id}"
}

output "billing_reports" {
  value = "https://console.cloud.google.com/billing/reports?project=${var.project_id}"
}
