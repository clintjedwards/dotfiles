---
name: homelab
description: Clint's homelab setup (hosts, IPs, Proxmox containers, ZFS pools, ansible/terraform, deploy conventions). Use when deploying an app to an internal server, writing a `make deploy`, touching ansible-production or terraform-production, adding a new service or container, or answering questions about the home network or NAS.
---

The homelab source of truth is `~/Documents/documentation/Server Details.md`. Read it before doing homelab work; the Conventions and Service List sections cover most deploy questions.

This skill lives in Clint's public dotfiles repo, so never add hostnames, IPs, usernames, ports, or other specifics of the homelab to it. Those go in `Server Details.md`, which stays private; this file only points there.

Related repos:
- `~/Documents/ansible-production`: reference only, no longer run. Useful for how a host was originally set up (systemd unit, config template, users), but may be stale.
- `~/Documents/terraform-production`: DNS, certs, and externally exposed services.
- `~/Documents/gofer/Makefile`: the reference `make deploy` other repos copy.

Clint no longer runs ansible; you make homelab changes directly over SSH. Confirm before changes that restart services or touch the network, and check the live host rather than trusting ansible files.

Keep the doc current. It's a reference for future work, not a log of what happened: only write down what Clint would need to look up later (hosts, ports, paths, deploy steps, gotchas). Skip dated events like "upgraded to X on <date>" or "moved to a fresh database", and describe the setup as it is now rather than how it changed. When a change you make alters something the doc describes, update `Server Details.md` in the same task and tell Clint what you changed. If something you find contradicts the doc, say so instead of guessing which is right.
