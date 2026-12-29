## Installing the Chart

To install the chart with the release name `wireguard`:

```bash
$ helm install wireguard --repo https://freifunkMUC.github.io/wg-access-server-chart/ wg-access-server
```

The command deploys wg-access-server on the Kubernetes cluster in the default configuration. The configuration section lists the parameters that can be configured during installation.

A WireGuard private key and an admin password have to be set, there are no defaults. Generate the key with `wg genkey` and append `--set wireguard.config.privateKey="<wg-private-key>" --set web.config.adminPassword="<password>"` to the command above, or use `wireguard.config.existingSecret` and `web.config.existingSecret`.

Per default persistence is disabled and devices will not persist. To enable persistence, set `persistence.enabled`.

Because IPv6 on Kubernetes is disabled by default in most clusters and can't be enabled on a per-pod basis, the default `values.yaml` disables it for the VPN as well. If you have a cluster with working IPv6, see [IPv6](#ipv6).

### What VPN clients can reach

With `config.vpn.nat44` (the default) traffic of VPN clients leaves from the pod's address. Clients can therefore reach
whatever the pod can, including other pods and Services of the cluster. To restrict this, leave the cluster's networks out
of `config.vpn.allowedIPs` (enforced by the server unless `config.vpn.firewall` is `none`) or limit the pod's egress with
a NetworkPolicy. `config.vpn.clientIsolation` only separates the clients from each other.

### Metadata & Metrics

- `config.enableMetadata`: Collect device metadata (last handshake, RX/TX). Required for "Last seen" in the web UI. Defaults to `false`.
- `config.enableDeviceMetrics`: Expose device-level Prometheus metrics on `/metrics`. Defaults to `false` and only has an effect when metadata collection is enabled.
  These metrics name every device and, with `config.enableMetadata`, its owner, so anything that can reach the pod's
  HTTP port can read who is connected. In a cluster without a NetworkPolicy that is every pod, VPN clients included.
- `config.metrics.basicAuth.username` / `config.metrics.basicAuth.passwordHash`: Protect the `/metrics` endpoint with HTTP Basic Auth (bcrypt hash). Leave empty to keep it public.

## Upgrading to 1.3.0 (wg-access-server v1.3.0)

- **Back up the database first.** The first start applies 15 schema migrations (`schema_migrations`). Once migrated, **a downgrade is refused**: v1.2.1 and older will not start on the database, so keep the backup (and for rollbacks restore it together with the older chart).
- **SQLite** (default): the `devices` table is rebuilt once on first start.
- **MySQL**: the missing unique index on `public_key` is created; if two devices share a key the server refuses to start and names the query to find them ([storage docs](https://github.com/freifunkMUC/wg-access-server/blob/v1.3.0/docs/storage.md)). `users.policies`, `users.totp_recovery` and `devices.routes` become `text`, which rewrites both tables once.
- **Replicas** on a shared database take turns migrating.
- **Everybody is signed out once**: sessions are now stored server-side.
- **Passkeys** (two-factor) are bound to `config.externalHost`. Set it to the name users type (the ingress host) before they register passkeys.
- Defaults keep the previous behaviour: `config.vpn.firewall` is `iptables`, API tokens and the device limit are off. `nftables` needs no extra capability (`NET_ADMIN` is enough). Access policies (`vpn.policies`) need `nftables`.
- `wireguard.preUp`/`postUp`/`preDown`/`postDown` are only run if the config file is writable by its owner alone; the ConfigMap mount is mode 0644, so they do not work through this chart.
- Settings not listed here (GitHub sign-in, TOTP, `policyMapping`, ...) go under `config.auth` / `secretConfig.config`, see the [auth docs](https://github.com/freifunkMUC/wg-access-server/blob/v1.3.0/docs/auth.md).

## Upgrading to 1.4.0 (wg-access-server v1.4.0)

- The server clamps the TCP MSS of the clients' connections to the tunnel MTU (`config.wireguard.mtu`), chain `WG_ACCESS_SERVER_MSS` in the `mangle` table.
- With `config.vpn.firewall: iptables` (the default) the clamp needs the kernel module `xt_TCPMSS` on the node. Without it the server still starts, logs a warning and does not clamp. `nftables` needs no module.
- `config.wireguard.mtu` must be between 1 and 65535 now, otherwise the server refuses to start. The default (`1420`) is fine.
- No database migrations; the upgrade needs no backup beyond your usual one.

## Upgrading to 1.5.0

- The chart has no default for `wireguard.config.privateKey` and `web.config.adminPassword` any more. Set both, or use `existingSecret`; otherwise the installation or upgrade stops with an error. Installations that already set both need no change; `helm get values <release>` shows what you set.
- If you used the old defaults, replace both. With a new key the server's public key changes, so **every client needs a new configuration**: change `PublicKey` in the `[Peer]` section or add the device again.

## Upgrading to 1.6.0 (wg-access-server v1.5.0)

- `config.enableDeviceMetrics` now defaults to `false`, as in the application. Set it to `true` to keep the old behaviour.
- The container now drops all capabilities but `NET_ADMIN`, forbids privilege escalation and asks for the `RuntimeDefault`
  seccomp profile; `/lib/modules` is mounted read-only and the pod gets no service account token. Replacing
  `securityContext` replaces that whole block, so carry `NET_ADMIN` over. `readOnlyRootFilesystem` is deliberately not set.
- With `fullnameOverride` and `persistence.enabled`, the Deployment asked for a claim that the chart never created and the
  pod stayed `Pending`. Both now use the same name. An install that worked around it with `persistence.existingClaim` keeps
  working.
- `replicas` greater than 1 without `storage.enabled` is refused: every pod would open its own sqlite database. A
  `storage.uri` without `storage.enabled` is refused too, instead of being ignored.
- With `hostNetwork: true` the deployment strategy defaults to `Recreate`: two pods cannot share the host's ports.

### IPv6

IPv6 is off in the default `values.yaml`. An empty `config: {}` does not switch it on, because the chart's values are
merged with yours; the v6 CIDRs have to be cleared explicitly:

```yaml
config:
  vpn:
    cidrv6: null
  dns:
    upstream:
      - 1.1.1.1
      - 2606:4700:4700::1111
```

## Upgrading to 1.7.0 (wg-access-server v1.6.0)

- The liveness probe asks `/health/live`, which leaves the database out: a database outage no longer restarts the server.
  Older server versions answer it like `/health`.
- The chart has a `values.schema.json`: values of the wrong type or unknown `type`/`pullPolicy` spellings now stop the
  installation or upgrade instead of producing a broken object.
- The init container which merges `secretConfig` drops all capabilities and runs with a read-only root filesystem and the
  `RuntimeDefault` seccomp profile (`configMergeSecurityContext`).

## Upgrading to 1.8.0 (wg-access-server v1.8.0)

- The server moves from v1.6.0 to v1.8.0, which closes several security holes. Read the upgrade notes of
  [v1.7.0](https://github.com/freifunkMUC/wg-access-server/releases/tag/v1.7.0) and
  [v1.8.0](https://github.com/freifunkMUC/wg-access-server/releases/tag/v1.8.0) first: identity providers without a
  `name`, access rules and the admin password behave differently.
- The chart needs Kubernetes 1.20 or newer (`kubeVersion`).
- The Ingress is always `networking.k8s.io/v1`; the `v1beta1` API it could fall back to was removed in Kubernetes 1.22.
  `kubeTargetVersionOverride`, which only chose between the two, is gone and ignored if still set.
- The init container which merges `secretConfig` runs `mikefarah/yq` in a fixed version instead of the moving tag `4`.
- A `web.config.adminPassword` written as an unquoted number of 1000000 or more used to reach the server in scientific
  notation (`1234567` as `1.234567e+06`). It now arrives as written, so **such a password changes** with this upgrade;
  a number too large to be kept exactly is refused. Quote passwords made of digits: YAML still reads `007` as `7`.

## Uninstalling the Chart

To uninstall/delete the `wireguard` deployment:

```
$ helm delete wireguard
```

The command removes all the Kubernetes components associated with the chart and deletes the release.

## Example values.yaml

```
# wg-access-server config
web:
  config:
    adminUsername: "<Username for the admin user>"
    adminPassword: "<Password for the admin user>"
  service:
    type: LoadBalancer
    loadBalancerIP: "IP of the admin panel"

wireguard:
  config:
    privateKey: "<Private Key>"
  service:
    type: ClusterIP
    loadBalancerIP: "IP of the WireGuard service"

persistence:
  enabled: true
  size: "100Mi"
  accessModes:
    - ReadWriteOnce

ingress:
  enabled: true
  annotations:
    kubernetes.io/ingress.class: "nginx"
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
  hosts:
    - vpn.example.com
  tls:
    - hosts:
        - vpn.example.com
      secretName: wg-access-server-tls
```

## All Configuration

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| config | object | `{}` | inline wg-access-server config ([config.yaml](https://www.freie-netze.org/wg-access-server/2-configuration/#the-config-file-configyaml)) |
| config.enableMetadata | bool | `false` | Collect device metadata (last handshake, RX/TX). Required for "Last seen" in the web UI. |
| config.enableDeviceMetrics | bool | `false` | Expose device-level Prometheus metrics on `/metrics` (only effective when metadata is enabled). |
| config.metrics.basicAuth.username | string | `""` | Username required for accessing `/metrics`. Leave empty for no auth. |
| config.metrics.basicAuth.passwordHash | string | `""` | Bcrypt hash of the password required for `/metrics`. Must be set together with the username. |
| config.metrics.maxDeviceSeries | int | `1000` (server default) | Caps how many devices are exported as individual series on `/metrics`. Device names are user controlled, so an uncapped export lets any user inflate the scraping Prometheus' cardinality. Negative removes the cap, `0` exports aggregates only. |
| config.loglevel | string | `info` | The global log level. Note the all-lowercase key. |
| config.externalHost | string | unset | External origin of the server, e.g. `https://vpn.example.com`. Written into client config files as the `Endpoint`, so it must be reachable by clients. |
| config.trustedProxies | list | unset | Networks whose `X-Forwarded-For` is believed (e.g. the ingress controller). |
| config.maxDevicesPerUser | int | `0` | Maximum devices per user, `0` is no limit. |
| config.enableApiTokens | bool | `false` | Let users create API tokens for scripts. |
| config.apiTokenMaxLifetime | string | `0s` | Longest an API token works, e.g. `720h`. `0s` is no cap (a bare number is rejected). |
| config.httpEnabled | bool | server default `true` | Serve the web UI over plain HTTP too. If `false`, adjust the probes to HTTPS. |
| config.wireguard.mtu | int | `1420` | MTU of the server-side interface, 1-65535. The TCP MSS of the clients is clamped to it. |
| config.vpn.firewall | string | `iptables` | `iptables`, `nftables` or `none`. Access policies need `nftables`. With `iptables` the MSS clamp needs the kernel module `xt_TCPMSS`. |
| config.auth.sessionStore.maxAge | string | `720h` (server default) | Web session lifetime. |
| config.auth.sessionStore.secure | bool | `false` | Mark the session cookie `Secure` (HTTPS only). Added in wg-access-server v1.1.0. Breaks login if any user reaches the UI over plain HTTP. |
| secretConfig.config | object | `{}` | Secret config overlay merged on top of `config`. |
| secretConfig.existingSecret | string | `""` | Use an existing secret for secret config overlay. |
| secretConfig.secretRefKeys.config | string | `"secretConfig"` | Secret key containing secret config overlay content. |
| web.config.adminUsername | string | `"admin"` |  |
| web.config.adminPassword | string | `""` | REQUIRED unless `web.config.existingSecret` is set or `web.config.basicAuthEnabled` is `false` |
| web.config.basicAuthEnabled | bool | `true` | Enable HTTP basic auth for the web UI. Only disable with another sign-in under `config.auth` or `secretConfig`. |
| web.config.existingSecret | string | `""` | Use an existing secret for web admin credentials. |
| web.config.secretRefKeys.adminUsername | string | `"adminUsername"` | Key of the user name in the secret |
| web.config.secretRefKeys.adminPassword | string | `"adminPassword"` | Key of the password in the secret |
| web.service.annotations | object | `{}` |  |
| web.service.externalTrafficPolicy | string | `""` |  |
| web.service.type | string | `"ClusterIP"` |  |
| web.service.loadBalancerIP | string | `""` |  |
| wireguard.config.privateKey | string | `""` | REQUIRED - A wireguard private key. You can generate one using `$ wg genkey` |
| wireguard.config.existingSecret | string | `""` | Use an existing secret for the WireGuard private key. |
| wireguard.config.secretRefKeys.privateKey | string | `"privateKey"` | Key of the private key in the secret |
| wireguard.service.annotations | object | `{}` |  |
| wireguard.service.type | string | `"ClusterIP"` |  |
| wireguard.service.sessionAffinity | string | `"ClientIP"` |  |
| wireguard.service.externalTrafficPolicy | string | `""` |  |
| wireguard.service.ipFamilyPolicy | string | `"SingleStack"` |  |
| wireguard.service.loadBalancerIP | string | `""` |  |
| wireguard.service.port | int | `51820` |  |
| wireguard.service.nodePort | int | unset | Use available port from range 30000-32768 |
| wireguard.service.externalIPs | list | `[]` | Only used with service type `NodePort` |
| storage.enabled | bool | `false` |  |
| storage.uri | string | `""` | A storage backend connection string |
| storage.existingSecret | string | `""` | Use existing storage secret |
| storage.secretRefKeys.uri | string | `"storageUri"` | Secret key name containing storage uri |
| persistence.enabled | bool | `false` |  |
| persistence.existingClaim | string | `""` | Use existing PVC claim for persistence instead |
| persistence.annotations | object | `{}` |  |
| persistence.accessModes[0] | string | `"ReadWriteOnce"` |  |
| persistence.storageClass | string | `""` |  |
| persistence.size | string | `"100Mi"` |  |
| ingress.enabled | bool | `false` |  |
| ingress.annotations | object | `{}` |  |
| ingress.ingressClassName | string | `""` |  |
| ingress.hosts | list | `[]` |  |
| ingress.tls | list | `[]` |  |
| nameOverride | string | `""` |  |
| fullnameOverride | string | `""` |  |
| hostNetwork | bool | `false` | Use host networking for the pod. |
| imagePullSecrets | list | `[]` |  |
| image.repository | string | `"ghcr.io/freifunkmuc/wg-access-server"` |  |
| image.tag | string | `""` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| replicas | int | `1` | More than one replica needs the Postgres storage backend. With pgbouncer in front of Postgres, use session pooling mode. |
| strategy.type | string | `""` | `Recreate` if `persistence.enabled` true or `RollingUpdate` if false |
| podLabels | object | `{}` | Extra labels merged into the pod template, alongside the chart's own selector labels. |
| podAnnotations | object | `{}` | Extra annotations merged into the pod template, alongside the chart's own checksum annotations. |
| resources | object | `{}` | pod cpu/memory resource requests and limits |
| securityContext | object | see `values.yaml` | `securityContext` of the application container; replaces the whole block, keep `NET_ADMIN` |
| configMergeSecurityContext | object | see `values.yaml` | `securityContext` of the init container which merges `secretConfig` |
| initContainers | list | `[]` | Additional init containers |
| extraVolumes | list | `""` | Additional volumes of the pod |
| extraVolumeMounts | list | `""` | Additional volume mounts of the application container |
| readinessProbe | object | `GET /health` on port 8000 |  |
| livenessProbe | object | `GET /health/live` on port 8000 |  |
| nodeSelector | object | `{}` |  |
| tolerations | list | `[]` |  |
| affinity | object | `{}` |  |
