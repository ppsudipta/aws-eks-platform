mock_provider "aws" {}
variables {
  region = "ap-south-1"
  kubernetes_version = "1.35"
  private_subnets = ["subnet-11111111111111111", "subnet-22222222222222222"]
  cluster_role_arn = "arn:aws:iam::123456789012:role/cluster"
  node_role_arn = "arn:aws:iam::123456789012:role/node"
  operator_role_arn = "arn:aws:iam::123456789012:role/operator"
}
run "private_endpoint" {
  command = plan
  assert {
    condition = !aws_eks_cluster.platform.vpc_config[0].endpoint_public_access && aws_eks_cluster.platform.vpc_config[0].endpoint_private_access
    error_message = "Control plane must be private."
  }
}
run "reject_one_subnet" {
  command = plan
  variables { private_subnets = ["subnet-11111111111111111"] }
  expect_failures = [var.private_subnets]
}
