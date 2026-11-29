output "url" {
  description = "Public URL of the API"
  value       = aws_lightsail_container_service.api.url
}

output "health_url" {
  description = "Open it to check that the API responds"
  value       = "${trimsuffix(aws_lightsail_container_service.api.url, "/")}/health"
}
