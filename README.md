# wg-access-server - Helm Chart Repository

This repository contains the Helm chart for [wg-access-server](https://github.com/freifunkMUC/wg-access-server).

```bash
helm install wireguard --repo https://freifunkMUC.github.io/wg-access-server-chart/ wg-access-server \
  --set wireguard.config.privateKey="$(wg genkey)" --set web.config.adminPassword="<password>"
```

Installation, all values and upgrade notes: [chart README](charts/wg-access-server/README.md).
