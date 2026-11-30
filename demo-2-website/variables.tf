variable "project_id" {
  description = "Google Cloud project ID (created manually in the console)."
  type        = string
}

variable "region" {
  description = "Region for the function, database and buckets. europe-central2 = Warsaw."
  type        = string
  default     = "europe-central2"
}

variable "title" {
  description = "Page heading (shown to participants, so in Polish)."
  type        = string
  default     = "Witajcie w chmurze!"
}

variable "socials" {
  description = "Profile links shown on the page."
  type = list(object({
    name = string
    url  = string
  }))
  default = []
}

variable "congrats" {
  description = "Show the congratulations banner: terraform apply -var congrats=true."
  type        = bool
  default     = false
}

variable "congrats_message" {
  description = "Congratulations text (shown to participants, so in Polish)."
  type        = string
  default     = "Gratulacje! Ukończyłyście szkolenie SupermOcNA w IT. Powodzenia na egzaminie CDL / AZ-900!"
}

variable "concurrency" {
  description = "Concurrent requests handled by one function instance."
  type        = number
  default     = 40
}

variable "max_instances" {
  description = "Upper limit of function instances: protects the bill from sudden traffic."
  type        = number
  default     = 3
}
