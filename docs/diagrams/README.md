# Vektor — Diagrams

| Diagram | What it shows | Explained in |
|---|---|---|
| [`Logical.png`](Logical.png) | The parts of the app and the server, and the way of one notification | [`design.md` §3](../design.md#logical-diagram) |
| [`ClassesCore.png`](ClassesCore.png) | Classes of the shared packages | [`design.md` §4.7](../design.md#47-class-diagrams) |
| [`ClassesServer.png`](ClassesServer.png) | Classes of the server | [`design.md` §4.7](../design.md#47-class-diagrams) |
| [`ClassesClient.png`](ClassesClient.png) | Classes of the app | [`design.md` §4.7](../design.md#47-class-diagrams) |
| [`Physical.png`](Physical.png) | Where everything runs, and the ports | Below, and [`deploy.md` §2](../deploy.md#2-physical-layout) |

For each diagram there are three files: `src/<Name>.json` is the source, `<Name>.drawio` and `<Name>.png` are made from it.

## Physical

![Physical diagram](Physical.png)

Two frames: the internet (red, dashed) and the homelab, where each layer is one VLAN. Green is our code, the other boxes are services we run or use; every arrow has its protocol and port, and "in-process" means a command run on the node itself.
- **A request:** **Vektor clients** → **Cloudflare** → **nginx** → **Vektor server** → **PostgreSQL 17**. The server takes its secrets from **Infisical** through nginx when it starts.
- **A release:** the **Maintainer** pushes a tag, **GitHub Actions** tests, builds and signs, and publishes to **GHCR and Releases**, where clients download the apps.
- **A deploy:** the Maintainer starts a job in the private **GitLab** project. The **GitLab runner** takes the image by digest and tells the **Proxmox node** to recreate the container, then checks health by the public address.
- **Operations:** the **Backup job** dumps the database to the **Backup disk** every night and reports to **Uptime Kuma**, which also watches the public health address; it sends no notifications. The Maintainer manages users and restores from the node's console.

**Source:** `docs/diagrams/src/Physical.json` → `docs/diagrams/Physical.drawio`

## How to change a diagram

Diagrams are edited only through their JSON specs in `docs/diagrams/src/`. To regenerate one, in the root of the repository:
```
python3 drawio_gen.py docs/diagrams/src/<Name>.json docs/diagrams/<Name>.drawio
python3 drawio_check.py docs/diagrams/<Name>.drawio
python3 scenarios.py check      # every scenario step walks an arrow
python3 scenarios.py flows      # regenerates design.md §6
drawio -x -f png -s 1 -b 20 -o docs/diagrams/<Name>.png docs/diagrams/<Name>.drawio   # Logical: -s 0.75
```
(`drawio_gen.py`, `drawio_check.py` and `scenarios.py` come from the planning toolkit.) `docs/scenarios.json` is the list of scenarios: the diagrams, design.md Flows and §13, and the test names all follow it.

## Known diagram issues

Left after the allowed layout rounds, 2026-12-08, review round 5:

- Logical: 27 arrows (every one walked by a scenario), 46 crossings; `drawio_check.py` reports 3 labels crossed by other lines (⑤ "outbox ⇄ replica…", "access, sources, re-run", "preview, ImportStatement"). The "picked by user" label sits mid-line near NotificationBridge; ⑥ crosses ⑭ and the sign-out wipe line. About 2.2:1. The generator lays frames only side by side, so the requested vertical stack (sources, client, server) became two frames: the device (sources on top of the client) and the server; the device frame keeps the generator's red dashed "untrusted" border (no blue frame kind exists).
- ClassesServer is dense (28 arrows, 71 crossings; the "bumps" and "reconciles" labels sit close together below the ledger band) and its top two bands keep empty right halves (the generator gives every band the width of the widest); ClassesClient has 26 arrows and 24 crossings; the arrow lists are what the flows walk, so they were not cut.
- ClassesCore: the "0..1" label sits on a line hop.
- The generator's legend lists line styles but not the tier colours; the colours are explained in [`design.md` §3](../design.md#logical-diagram).
- Colour is per band, so ReplicaStore, SyncEngine and ApiClient (from vektor_sync) appear in the client colour on ClassesClient; their labels say where they come from.
