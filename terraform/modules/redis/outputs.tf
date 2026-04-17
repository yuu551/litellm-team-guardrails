output "host" {
  value = aws_elasticache_replication_group.main.primary_endpoint_address
}

output "port" {
  value = tostring(aws_elasticache_replication_group.main.port)
}

output "password" {
  value     = random_password.redis.result
  sensitive = true
}
