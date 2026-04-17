output "alb_dns_name" {
  description = "ALB DNS name to access LiteLLM"
  value       = module.ecs.alb_dns_name
}

output "service_url" {
  description = "Full URL to access LiteLLM"
  value       = module.ecs.service_url
}
