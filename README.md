# Project Phoenix: Multi-Region Disaster Recovery & Chaos Automation

An automated cloud resilience framework demonstrating multi-region disaster recovery (DR), continuous chaos engineering fault injection, and real-time observability across **AWS Mumbai (`ap-south-1`)** and **AWS Singapore (`ap-southeast-1`)**.

---

## Overview

Most enterprise disaster recovery backups fail during real outages because they sit untested ("dormant backups"). **Project Phoenix** solves this by combining:
- **Infrastructure as Code (Terraform):** Automated provisioning of lightweight **K3s** Kubernetes clusters in two geographically separated AWS regions.
- **Automated DNS Failover (AWS Route 53):** Health-checked routing policy that automatically shifts traffic from Mumbai (Primary) to Singapore (Secondary) when the primary endpoint becomes unhealthy.
- **Chaos Automation (Chaos Mesh):** Scheduled and on-demand fault injection (`PodChaos` and `NetworkChaos`) to continuously validate self-healing and failover workflows.
- **Live Observability (Prometheus, Blackbox Exporter & Grafana):** Real-time scraping of cross-region HTTP endpoints (`probe_success`) with failover crossover visualization.

---

## Architecture Pipeline

1. **Primary Region:** `Phoenix-Primary-Mumbai` (`ap-south-1`) runs K3s with replicated `phoenix-web` pods.
2. **Secondary Region:** `Phoenix-Secondary-Singapore` (`ap-southeast-1`) acts as a warm-standby failover cluster.
3. **Traffic Routing:** AWS Route 53 monitors Mumbai via `phoenix-mumbai-health-check` and redirects `app.projectphoenix.internal` to Singapore on failure.
4. **Fault Injection:** Chaos Mesh injects `pod-kill`, `pod-failure`, or 100% network packet loss into Mumbai pods without stopping the EC2 VM.
5. **Monitoring:** Prometheus scrapes Blackbox Exporter every 15 seconds, and Grafana plots live uptime (`1` = Healthy, `0` = Down) and active failover switching.

---

## Key Results Achieved (TRL-6 Prototype)

- **Local Pod Self-Healing:** ~2 seconds automatic pod replacement on Minikube (`PodChaos`).
- **Cross-Region Health Detection:** ~90 seconds via AWS Route 53 health checks.
- **Target Recovery Time Objective (RTO):** `< 5 minutes` with automatic failback once the primary region recovers.
- **Cost Optimization:** Uses lightweight **K3s** on Free-Tier EC2 instances instead of costly managed Kubernetes clusters.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Cloud Provider** | AWS (`ap-south-1` Mumbai & `ap-southeast-1` Singapore) |
| **Infrastructure as Code** | Terraform |
| **Container Orchestration** | Kubernetes (Minikube & K3s) |
| **DNS & Failover** | AWS Route 53 (Failover Routing + Health Checks) |
| **Chaos Engineering** | Chaos Mesh (`PodChaos` & `NetworkChaos`) |
| **Observability** | Prometheus, Blackbox Exporter, Grafana |

---

## Repository Contents

- `terraform/` — Infrastructure-as-Code scripts for provisioning AWS EC2/K3s clusters.
- `pod-kill.yaml` — Scheduled local `PodChaos` experiment.
- `cloud-chaos.yaml` — 2-minute `NetworkChaos` (100% packet loss) experiment.
- `pod-fail-chaos.yaml` — 2-minute `PodChaos` (`pod-failure`) experiment for Mumbai failover testing.
- `phoenix-monitoring.yaml` — Lightweight Kubernetes manifest for Blackbox Exporter, Prometheus, and Grafana (`NodePort 30300`).

---

## Grafana Failover Queries

To visualize **Mumbai Primary dropping (`1 → 0`)** while **Singapore Secondary takes over (`0 → 1`)** in Grafana:

- **Mumbai Primary (Active):**
  ```promql
  probe_success{instance="[http://phoenix-lb.default.svc.cluster.local](http://phoenix-lb.default.svc.cluster.local)"}
