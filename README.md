# Amazon EKS delivery platform

[![Platform checks](https://github.com/ppsudipta/aws-eks-platform/actions/workflows/verify.yml/badge.svg)](https://github.com/ppsudipta/aws-eks-platform/actions/workflows/verify.yml) · [Portfolio](https://ppsudipta.github.io/)

A private EKS design with two independently scaled HTTP versions. Review the candidate through a preview Service, then switch the live selector in Git. The initial slots use the same unprivileged Nginx image to isolate routing changes. Pin distinct reviewed digests for a real application release.

```mermaid
flowchart TD
  A[Terraform] --> B[Private EKS API]
  B --> C[Managed workers]
  D[Git review] --> E[Argo CD manual sync]
  E --> F[Helm chart]
  F --> G[Live Service]
  F --> H[Preview Service]
  G --> I[Blue pods]
  H --> J[Green pods]
  K[Metrics Server] --> L[CPU autoscalers]
  L --> I
  L --> J
```

## Verify without AWS

Use Terraform 1.7+, Helm, Docker, kind and kubectl. The workflow tests the private endpoint policy with a mocked provider. It exercises both Services and reverses the switch on kind. No AWS deployment or production availability is claimed.

```sh
terraform init -backend=false
terraform validate
terraform test
helm lint chart
kind create cluster --name delivery
helm upgrade --install delivery chart --kube-context kind-delivery --wait
kubectl --context kind-delivery port-forward svc/delivery-preview 8080:80
# In another shell
curl -fsS http://localhost:8080/
helm upgrade delivery chart --kube-context kind-delivery --set active=green --wait
helm rollback delivery 1 --kube-context kind-delivery --wait
kind delete cluster --name delivery
```

## AWS prerequisites and cost controls

Use dedicated cluster and node IAM roles, a tightly controlled bootstrap operator role and existing private subnets in separate zones with DNS and egress to required AWS APIs and image registries. Select a supported EKS version and verify Metrics Server add-on compatibility. Provide the variables in main.tf through an approved environment. Use encrypted remote state with locking and review the plan before any billable deployment. The operator role receives cluster administrator access for bootstrap. Restrict that role after installing scoped access entries.

The private API requires network reachability from the operator and GitOps controller. CI never receives AWS credentials. Budget for control plane hours, two baseline nodes, logs, data transfer and any NAT gateways. The node group bounds are 2–4. HPA adjusts pods only. Add a node autoscaler separately for automatic worker scaling. Check pending pods before promotion.

## Promotion and recovery

1. Install Argo CD and review gitops/delivery.yaml. Restrict the project and repository before shared use. Sync manually into delivery.
2. Change only the inactive image in chart/values.yaml. Verify readiness, check the preview response and inspect error rates. Block promotion if either slot has fewer than two ready replicas.
3. Change active in Git, review and sync. Verify the live selector and response. Revert the selector commit and sync if the new version fails. Keep the prior slot warm until the observation window closes.
4. For cluster loss, restore the state backend, recreate the cluster from a reviewed plan, reinstall controllers, reconcile the last known good revision and recheck both Services before routing traffic. This stateless example has no database backup. Rehearse recovery and record timings before defining an RTO.

## Optional integrations

Install kube-prometheus-stack as monitoring with kube-state-metrics and allow discovery of delivery rules. Apply integrations/availability.yaml and graph the alert expression in Grafana by deployment. Confirm the rule appears in Prometheus. Install External Secrets Operator and create a namespace-scoped aws-secrets SecretStore using a workload identity limited to the delivery/client secret. Apply integrations/secret.yaml and inspect the Ready condition without printing the token. The sample web server deliberately does not mount it. These integrations require separate environment validation.

## Decision record

Two warm slots make rollback a selector change. They also reserve at least four pods. ClusterIP keeps the test internal. Public ingress, certificate management and DNS failover are separate deployment decisions.
