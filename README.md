# SSLE Project 1 — Service-Based System at Scale, with Threat Detection, Monitoring & Prevention

University of Aveiro — *Security in Large Scale Systems (SSLE)*, Project 1.
Educational lab work. **All attack traffic is confined to an isolated Incus bridge; nothing leaves the host.**

> Full design, decisions, and the distilled lab commands live in [PROJECT_PLAN.md](PROJECT_PLAN.md). Read it before running anything.

## What this is

A service-oriented (SOA) system built in **Go**, deployed as Docker images onto a **k3s** cluster, instrumented with **Prometheus** + **Wazuh**, plus a demonstration of **detection → response → post-mortem** for three threats:

1. **DNS hijacking** — rogue dnsmasq vs. a protective scoring resolver (`threats/dns-hijack/`)
2. **DDoS / availability** — bounded ApacheBench load vs. a capped Apache + Prometheus latency alerting (`threats/ddos/`)
3. **APT / C2** — Metasploit reverse shell vs. Wazuh process-lineage/egress correlation + active-response (`threats/apt-c2/`)

Cross-cutting scale feature: **hierarchical service naming** (`region.dc.rack.node.service.instance`) so every anomaly resolves directly to its incident source.

## Substrate (hybrid)

- **k3s cluster** (Incus containers, `k3s` profile) → SOA Go services.
- **Plain Incus containers** → attackers, victims, security tooling (Prometheus, Wazuh, dnsmasq, Apache, Metasploit).
- Single isolated bridge `incus-default` (10.255.255.0/24, NAT for package installs only).

> ⚠️ Docker is installed **only inside** the k3s-profile containers, never on the host (Incus + Docker on the same root OS break each other).

## Layout

```
services/   Go SOA services (registry, ingestion, sensor, storage, analytics) + shared pkg/
deploy/     incus bring-up · k8s manifests · prometheus config+rules · wazuh rules/active-response
threats/    dns-hijack · ddos · apt-c2  (attack + detection + post-mortem + evidence each)
docs/       architecture · naming-scheme · evidence/ (feeds the later report)
```

## Status

Phase 0 (foundations) complete: Incus + isolated network + k3s profile + host sysctls + Go toolchain + this repo.
See [PROJECT_PLAN.md §9](PROJECT_PLAN.md) for the phased plan (1–8 remain).

## Running

Bring-up is **run-hot but scenario-scopable** (the VM has ~16 GiB). Targets land in the `Makefile`:
`make up` / `make down`, and `make dns-demo` / `make ddos-demo` / `make c2-demo` for one scenario at a time.

## Safety

See [PROJECT_PLAN.md §3](PROJECT_PLAN.md). DDoS is bounded (≤80 requests, concurrency 2, self-owned capped target).
Phishing clone is generic/fictional (`bank-lab.example`, no real brand); "stolen" creds go to a local sink only.
Offensive tooling is host-confined. Wazuh admin credentials are kept in a git-ignored `.secrets/`, never committed.
