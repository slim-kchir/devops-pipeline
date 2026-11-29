variable "region" {
  description = "AWS region (eu-west-3 = Paris)"
  type        = string
  default     = "eu-west-3"
}

variable "service_name" {
  description = "Lightsail service name (lowercase letters, digits and hyphens)"
  type        = string
  default     = "devops-pipeline"
}

variable "image" {
  description = "Image to deploy. Use a sha-xxxxxxx tag to know exactly which code is running."
  type        = string
  default     = "ghcr.io/slim-kchir/devops-pipeline:latest"
}

variable "power" {
  description = "Machine size: nano is the cheapest"
  type        = string
  default     = "nano"

  validation {
    condition     = contains(["nano", "micro", "small", "medium", "large", "xlarge"], var.power)
    error_message = "power must be nano, micro, small, medium, large or xlarge."
  }
}

variable "scale" {
  description = "Number of container copies (the price is multiplied accordingly)"
  type        = number
  default     = 1

  validation {
    condition     = var.scale >= 1 && var.scale <= 20
    error_message = "scale must be between 1 and 20."
  }
}
