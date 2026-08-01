# Contributing

Keep Logos Control a small node-control surface.

- Keep Palace room and asset behavior out of this repository.
- Do not add default credentials, network endpoints, wallets, ports, test
  assets, or node configuration to product code.
- Put configuration behind visible user input and validate it at the module
  boundary.
- Preserve lifecycle safety: initialize once, start stopped nodes, and stop
  only running nodes.

Before proposing a change, run:

```sh
nix build
nix build .#lgx-portable
```

Use a fresh Basecamp user directory for local verification. Do not commit its
contents, node data, logs, or screenshots.
