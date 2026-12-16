resource "aws_elasticache_subnet_group" "cache" {
  name       = "bedrock-cache-subnets"
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_security_group" "cache" {
  name        = "bedrock-cache-sg"
  description = "Redis 6379 from inside the VPC only"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Redis from the VPC"
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  tags = {
    Name = "bedrock-cache-sg"
  }
}

# Notes:
# - port is NOT set: the emulator picks a random port, and AWS defaults to 6379.
# - transit encryption is off (the default for a standalone cluster). The cart
#   service speaks plain Redis only, so never turn it on.
resource "aws_elasticache_cluster" "cart" {
  cluster_id         = "bedrock-cart-redis"
  engine             = "redis"
  node_type          = "cache.t4g.micro"
  num_cache_nodes    = 1
  subnet_group_name  = aws_elasticache_subnet_group.cache.name
  security_group_ids = [aws_security_group.cache.id]
  apply_immediately  = true
}
