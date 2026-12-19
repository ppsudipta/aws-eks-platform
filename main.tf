terraform {
  required_version = ">= 1.7"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "region" { type = string }
variable "cluster_role_arn" { type = string }
variable "node_role_arn" { type = string }
variable "kubernetes_version" { type = string }
variable "operator_role_arn" { type = string }
variable "private_subnets" {
  type = set(string)
  validation {
    condition     = length(var.private_subnets) >= 2
    error_message = "Supply private subnets across at least two availability zones."
  }
}
provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "delivery-platform", ManagedBy = "Terraform" }
  }
}
resource "aws_eks_cluster" "platform" {
  name                      = "delivery-platform"
  role_arn                  = var.cluster_role_arn
  version                   = var.kubernetes_version
  enabled_cluster_log_types = ["api", "audit", "authenticator"]
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }
  vpc_config {
    subnet_ids              = var.private_subnets
    endpoint_private_access = true
    endpoint_public_access  = false
  }
}
resource "aws_eks_access_entry" "operator" {
  cluster_name  = aws_eks_cluster.platform.name
  principal_arn = var.operator_role_arn
}
resource "aws_eks_access_policy_association" "bootstrap" {
  cluster_name  = aws_eks_cluster.platform.name
  principal_arn = aws_eks_access_entry.operator.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  access_scope { type = "cluster" }
}
resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.platform.name
  node_group_name = "private-workers"
  node_role_arn   = var.node_role_arn
  subnet_ids      = var.private_subnets
  instance_types  = ["m6i.large"]
  scaling_config {
    min_size     = 2
    desired_size = 2
    max_size     = 4
  }
  update_config { max_unavailable = 1 }
}
resource "aws_eks_addon" "metrics" {
  cluster_name = aws_eks_cluster.platform.name
  addon_name   = "metrics-server"
  depends_on   = [aws_eks_node_group.workers]
}
