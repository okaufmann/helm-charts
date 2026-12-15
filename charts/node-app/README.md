# node-app

A Helm chart for running Node.js HTTP applications (Nuxt, Nitro, and similar)
on Kubernetes.

## Install

```sh
helm repo add olidev https://helm-charts.oli-the.dev
helm install my-app olidev/node-app
```

## Values

Put non-secret configuration in `envs`. Inject secrets with
`existingEnvSecrets`. The default rollout is `RollingUpdate` with
`maxUnavailable: 0`. Liveness uses `/health`; startup and readiness use
`/ready` so a warmup can finish before the pod takes traffic.

Optional Valkey, gated by `valkey.enabled`, runs from the official
[valkey-io/valkey](https://github.com/valkey-io/valkey-helm) chart and
`valkey/valkey` image. Authentication is on and the chart refuses to render
without a password for the `default` user: set
`valkey.auth.aclUsers.default.password` from a Secret-backed values file, or
`valkey.auth.usersExistingSecret` with the key `default`, and give the
application the same value.

## Upgrading to 2.0.0

Releases without `valkey.enabled` need no changes. 2.0.0 replaces Bitnami's
Valkey chart with the official one. With Valkey:

1. Rename the Valkey values: `valkey.auth.password` becomes
   `valkey.auth.aclUsers.default.password` (or `valkey.auth.usersExistingSecret`
   with the key `default`); `valkey.primary.persistence.*` becomes
   `valkey.persistence.*`; `valkey.architecture` and `valkey.primary.*` go away.
2. The Service is now named `<fullname>` instead of `<fullname>-primary`.
   With `valkey.fullnameOverride: app-valkey`, point the app at `app-valkey`.
3. To keep the data, set `valkey.persistence.existingClaim` to the Bitnami
   volume, `valkey-data-<fullname>-primary-0`. Both charts keep the AOF at the
   root of that volume. The official image runs as uid 1000 and `fsGroup: 1000`
   makes the old files writable on volumes that support `fsGroup` (hcloud
   volumes do; NFS does not). Without `existingClaim` the chart creates a new,
   empty volume.

Helm deletes the Bitnami StatefulSet and starts a Deployment with the
`Recreate` strategy, so Valkey is down for the few seconds it takes to move
the volume. Scale the StatefulSet to 0 first, so the new pod cannot open the
AOF while the old one still writes it.

`httpRoute` attaches the release to a Gateway. `app.ingress` remains the
Ingress API. `httpRoute.uptimeBridge` adds an Ingress of class `uptime-only`
with `tls.hosts` and no secret.

`httpRoute.listenerSet` adds a ListenerSet with one HTTPS listener per
hostname on the given Gateway. Its `clusterIssuer` annotation makes
cert-manager issue `secretName` (default `<fullname>-tls`) in the release namespace, and
the route attaches to the set unless `parentRefs` is given.
