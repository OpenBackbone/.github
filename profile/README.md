# OpenBackbone

Open-source building blocks for self-hosted infrastructure operated by people
and coding agents together.

```mermaid
flowchart LR
  Machines["Your machines"] -->|report| Otti["otti<br/>infrastructure graph & locks"]
  Otti -->|graph, changes| Dash["otti-dashboard<br/>read-only live UI"]
  Otti -->|live state| Infra["otti-infra<br/>declared topology, diff & apply"]
  Platform["otti-platform<br/>blueprints & example config"] -.-> Infra
  Pudu["pudu<br/>duplicate rule checker for AGENTS.md & skills"]
```

## Repositories

- [otti](https://github.com/OpenBackbone/otti) — Live infrastructure graph,
  blast-radius analysis, and change reservations.
- [otti-dashboard](https://github.com/OpenBackbone/otti-dashboard) — Read-only
  web UI over Otti and Prometheus.
- [otti-infra](https://github.com/OpenBackbone/otti-infra) — Declared-infra
  control plane for validating, diffing, and applying host topology.
- [otti-platform](https://github.com/OpenBackbone/otti-platform) — Reusable
  homelab blueprints, schemas, and starter configuration.
- [pudu](https://github.com/OpenBackbone/pudu) — Finds duplicated or drifted
  rules across `AGENTS.md` files and agent skills.
- [repo-template](https://github.com/OpenBackbone/repo-template) — Starter
  template for new OpenBackbone Rust repositories.
