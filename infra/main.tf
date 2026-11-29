# Lightsail container service: a public HTTPS URL, fixed price,
# no network (VPC) or load balancer to configure.
resource "aws_lightsail_container_service" "api" {
  name  = var.service_name
  power = var.power
  scale = var.scale

  tags = {
    project = "devops-pipeline"
  }
}

# What runs in the service: the image published by the CI on ghcr.io
resource "aws_lightsail_container_service_deployment_version" "api" {
  service_name = aws_lightsail_container_service.api.name

  container {
    container_name = "api"
    image          = var.image

    ports = {
      8000 = "HTTP"
    }
  }

  public_endpoint {
    container_name = "api"
    container_port = 8000

    # Lightsail replaces the container if it stops responding on /health
    health_check {
      path                = "/health"
      success_codes       = "200"
      interval_seconds    = 10
      timeout_seconds     = 5
      healthy_threshold   = 2
      unhealthy_threshold = 3
    }
  }
}
