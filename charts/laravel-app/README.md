# laravel-app

![Version: 3.1.0](https://img.shields.io/badge/Version-3.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square)

A Helm chart for running Laravel or Statamic Apps

**Homepage:** <https://github.com/okaufmann/helm-charts/tree/main/charts/laravel-app>

# Overview

This is a generic Helm Chart for Laravel Applications. It is based on the [serversideup/php](https://serversideup.net/open-source/docker-php/) Docker image.

## Installation

### Add Helm Repository

```
helm repo add olidev https://helm-charts.oli-the.dev
helm repo update
```

### Install to Kubernetes

In order to install laravel-app successfully you can just use this command.

```
helm install -n <NAMESPACE> laravel-app olidev/laravel-app
```

## Security

Version 2 defaults application pods to the Kubernetes restricted Pod Security
Standard: pods run as non-root, use the runtime-default seccomp profile, drop
all Linux capabilities, disable privilege escalation, and do not mount a
Kubernetes API token. The default `serversideup/php` Debian image runs as
`www-data` (UID/GID 33). Override the pod security context when using Alpine or
a custom image with a different user.

Values under `envs` are rendered into a ConfigMap and are not secret. Put
`APP_KEY`, database credentials, and other sensitive values under `secretEnvs`,
which renders into a Secret. Every pod carries a checksum of both, so changing a
value and upgrading the release restarts the pods with it. With Flux, keep
`secretEnvs` in a SOPS-encrypted values file passed through `valuesFrom`.

`existingEnvSecrets` adds pre-created Secrets by name. The chart cannot see
their content, so changing them does not restart the pods.

Valkey runs from the official [valkey-io/valkey](https://github.com/valkey-io/valkey-helm)
chart and `valkey/valkey` image. Authentication is on and the chart refuses to
render without a password for the `default` user: set
`valkey.auth.aclUsers.default.password` from a Secret-backed values file, or
`valkey.auth.usersExistingSecret` with the key `default`, and give the
application the same value as `REDIS_PASSWORD`.

`networkPolicy.enabled` applies default-deny ingress and egress to application
pods. Before enabling it, add egress rules for external databases, mail
providers, object storage, and any third-party APIs the application needs.

## Operations

CPU/memory HPAs require matching resource requests on the scaled component.
Configure `resources.requests` before enabling autoscaling.

The default migration mode runs `php artisan migrate --isolated --force` as an
init container. `--isolated` requires a shared cache driver that supports
atomic locks. For multi-replica releases, `app.migrate.mode: hook` instead runs
one Helm pre-install/pre-upgrade Job. Hook mode injects ConfigMap values
directly because pre-install hooks run before normal chart resources exist.

## Development

### Prerequisites

- [Docker](https://www.docker.com/)
- [Helm](https://helm.sh/)
- [Kubernetes](https://kubernetes.io/)
- [Minikube](https://minikube.sigs.k8s.io/docs/)

### Setup

Ensure dependencies are up to date:
  helm dependency update

Generate manifests into output directory:
  helm template --output-dir output . -f values.yaml --debug > output.txt

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| okaufmann |  | <https://github.com/okaufmann> |

## Requirements

Kubernetes: `>=1.25.0-0`

| Repository | Name | Version |
|------------|------|---------|
| https://valkey.io/valkey-helm/ | valkey | 1.1.x |

## Source Code

* <https://github.com/okaufmann/helm-charts>
* <https://github.com/serversideup/docker-php>

# Major Changes

Major Changes to functions are documented with the version affected. **Before upgrading the dependency version, check this section out!**

| **Change** | **Chart Version** | **Description** | **Commits/PRs** |
| :----------- | :---------------- | :--------------------- | :-------------- |
| Secure workload defaults | 2.0.0 | `securityContext` was replaced by global and per-component `podSecurityContext` / `containerSecurityContext`. API token automounting now defaults off. | |
| Secret environment sources | 2.0.0 | Replace `existingEnvSecret: name` with `existingEnvSecrets: [name]`. | |
| Registry credentials | 2.0.0 | `imagePullSecrets` now defaults to an empty list instead of the cluster-specific `regcred`. | |
| Non-root HTTP port | 2.0.0 | `app.service.targetPort` now defaults to `8080`, matching serversideup/php v3. | |
| Health endpoint | 2.0.0 | App probes now use Laravel's `/up` endpoint and include a startup probe. Override probe values for older applications. | |
| Scheduler safety | 2.0.0 | Scheduler replica/autoscaling values were removed; it always runs one replica with a `Recreate` strategy. | |
| Statamic Git image | 2.0.0 | Untagged `bitnamilegacy/git` was replaced by pinned, configurable `statamic.git.image` values. | |
| Statamic Git branch | 2.0.4 | `statamic.repo.branch` selects the clone/pull ref. Dirty PVC trees skip pull so in-cluster edits survive upgrades. | |
| Statamic Git push | 2.0.5 | `statamic.git.push: false` omits the commit CronJob. Sprig `default` treated `false` as empty, so the previous gate always stayed on. | |
| Statamic Git SSH | 2.0.6 | Clone and commit jobs keep `alpine/git`. A generated passwd/group is mounted and the deploy key is copied to `$HOME` so OpenSSH can run as uid 33. | |
| Statamic Git clone Job | 2.0.8 | The clone Job is no longer a `pre-upgrade` hook and is named per revision. As a hook it ran before the release manifest was applied, so it mounted the previous revision's scripts ConfigMap and SSH Secret. | |
| Statamic Git fetches | 2.0.10 | Pulls run with `statamic.git.unpackLimit`, so incremental fetches unpack loose objects instead of using `index-pack`. `index-pack` reopens `tmp_pack_*` while it is still open for writing and NFSv4 denies that, failing the pull with a permission error. The initial clone keeps the default and still lands as one pack. | |
| Statamic Git clone on NFS | 2.0.11 | The initial clone runs `index-pack` on an `emptyDir`, then copies the packed repo onto the PVC. Cloning straight onto NFSv4 hits the same `tmp_pack_*` reopen denial as pulls. | |
| Statamic content links | 2.0.9 | Workloads wait `statamic.contentWaitSeconds` for the checkout and fail instead of serving image content. Components setting `command` (queue, scheduler, Octane) now run the linker explicitly, because overriding the entrypoint skips the s6 service that honours `STARTUP_SCRIPT_PATH`. | |
| Statamic content linker | 2.0.12 | The linker is the container entrypoint whenever Statamic is enabled. FrankenPHP classic has no s6, so `STARTUP_SCRIPT_PATH` never ran and `content` stayed as the image directory unless `command` or Octane was set. | |
| Statamic web command | 2.0.13 | The linker always gets args (`statamic.webCommand` when `app.command` and Octane are unset). Kubernetes drops the image CMD if `command` is set without `args`, so 2.0.12 exited after linking and the web pod crash-looped. | |
| Valkey authentication | 2.0.0 | Authentication now defaults on and the insecure `yourpassword` placeholder was removed. | |
| Official Valkey chart | 3.0.0 | Bitnami's Valkey chart (image `bitnami/valkey:latest`) was replaced by the official `valkey-io/valkey` chart with `valkey/valkey` pinned through `Chart.lock`. See [Upgrading to 3.0.0](#upgrading-to-300). | |
| Statamic Stache after pulls | 3.0.2 | The commit CronJob runs `commit.sh` as an init container, then a `stache-refresh` container with the app image. When the pull brought commits from origin, that container rebuilds the Stache, so content pushed to the repository goes live within `statamic.schedule` instead of at the next rollout. This needs a cache store the web pods share, such as `CACHE_STORE=redis`; with a file cache the rebuilt Stache stays in the CronJob pod. | |
| Secret environment values | 3.1.0 | `secretEnvs` renders into a Secret and restarts the pods when a value changes. Move sensitive keys from `envs`, which renders into a ConfigMap. | |

### Upgrading to 3.0.0

Releases without `valkey.enabled` need no changes. With Valkey:

1. Rename the Valkey values: `valkey.auth.password` becomes
   `valkey.auth.aclUsers.default.password` (or `valkey.auth.usersExistingSecret`
   with the key `default`); `valkey.primary.persistence.*` becomes
   `valkey.persistence.*`; `valkey.architecture` and `valkey.primary.*` go away.
2. The Service is now named `<fullname>` instead of `<fullname>-primary`.
   With `valkey.fullnameOverride: app-valkey`, set `REDIS_HOST: app-valkey`.
3. To keep the data, set `valkey.persistence.existingClaim` to the Bitnami
   volume, `valkey-data-<fullname>-primary-0`. Both charts keep the AOF at the
   root of that volume. The official image runs as uid 1000 and `fsGroup: 1000`
   makes the old files writable on volumes that support `fsGroup` (hcloud
   volumes do; NFS does not). Without `existingClaim` the chart creates a new,
   empty volume.

Helm deletes the Bitnami StatefulSet and starts a Deployment with the
`Recreate` strategy, so Valkey is down for the few seconds it takes to move
the volume.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| app.affinity | object | `{}` |  |
| app.autoscaling.behavior | object | `{}` |  |
| app.autoscaling.enabled | bool | `false` |  |
| app.autoscaling.maxReplicas | int | `100` |  |
| app.autoscaling.minReplicas | int | `1` |  |
| app.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| app.autoscaling.targetMemoryUtilizationPercentage | int | `80` |  |
| app.command | string | `nil` |  |
| app.containerSecurityContext | object | `{}` |  |
| app.enabled | bool | `true` |  |
| app.extraVolumeMounts | list | `[]` |  |
| app.extraVolumes | list | `[]` |  |
| app.image.pullPolicy | string | `"Always"` |  |
| app.image.repository | string | `"serversideup/php"` |  |
| app.image.tag | string | `"8.6-cli"` |  |
| app.ingress.annotations | object | `{}` |  |
| app.ingress.enabled | bool | `false` |  |
| app.ingress.hosts[0].host | string | `"chart-example.local"` |  |
| app.ingress.hosts[0].paths[0] | string | `"/"` |  |
| app.ingress.ingressClassName | string | `""` |  |
| app.ingress.tls[0].hosts[0] | string | `"app.example.com"` |  |
| app.ingress.tls[0].secretName | string | `"app.example.com"` |  |
| app.initCommands[0] | string | `"php artisan optimize"` |  |
| app.initCommands[1] | string | `"php artisan view:cache"` |  |
| app.lifecycle | object | `{}` |  |
| app.livenessProbe.failureThreshold | int | `5` |  |
| app.livenessProbe.httpGet.path | string | `"/up"` |  |
| app.livenessProbe.httpGet.port | string | `"http"` |  |
| app.livenessProbe.initialDelaySeconds | int | `60` |  |
| app.livenessProbe.periodSeconds | int | `15` |  |
| app.livenessProbe.timeoutSeconds | int | `5` |  |
| app.migrate.backoffLimit | int | `3` |  |
| app.migrate.command | string | `"php artisan migrate --isolated --force"` |  |
| app.migrate.enabled | bool | `true` |  |
| app.migrate.mode | string | `"initContainer"` |  |
| app.migrate.resources | object | `{}` |  |
| app.migrate.ttlSecondsAfterFinished | int | `300` |  |
| app.nodeSelector | object | `{}` |  |
| app.octane.enabled | bool | `false` |  |
| app.octane.host | string | `"0.0.0.0"` |  |
| app.octane.livenessProbe.failureThreshold | int | `5` |  |
| app.octane.livenessProbe.httpGet.path | string | `"/up"` |  |
| app.octane.livenessProbe.httpGet.port | string | `"http"` |  |
| app.octane.livenessProbe.initialDelaySeconds | int | `15` |  |
| app.octane.livenessProbe.periodSeconds | int | `15` |  |
| app.octane.livenessProbe.timeoutSeconds | int | `5` |  |
| app.octane.logLevel | string | `"info"` |  |
| app.octane.maxRequests | int | `500` |  |
| app.octane.port | int | `8080` |  |
| app.octane.readinessProbe.httpGet.path | string | `"/up"` |  |
| app.octane.readinessProbe.httpGet.port | string | `"http"` |  |
| app.octane.readinessProbe.initialDelaySeconds | int | `5` |  |
| app.octane.readinessProbe.periodSeconds | int | `10` |  |
| app.octane.readinessProbe.timeoutSeconds | int | `5` |  |
| app.octane.server | string | `"frankenphp"` |  |
| app.octane.workers | string | `""` |  |
| app.podAnnotations | object | `{}` |  |
| app.podDisruptionBudget.enabled | bool | `false` |  |
| app.podDisruptionBudget.maxUnavailable | string | `nil` |  |
| app.podDisruptionBudget.minAvailable | int | `1` |  |
| app.podSecurityContext | object | `{}` |  |
| app.priorityClassName | string | `""` |  |
| app.readinessProbe.httpGet.path | string | `"/up"` |  |
| app.readinessProbe.httpGet.port | string | `"http"` |  |
| app.readinessProbe.initialDelaySeconds | int | `10` |  |
| app.readinessProbe.periodSeconds | int | `10` |  |
| app.readinessProbe.timeoutSeconds | int | `5` |  |
| app.replicaCount | int | `1` |  |
| app.resources | object | `{}` |  |
| app.revisionHistoryLimit | int | `10` |  |
| app.runtimeCache.sizeLimit | string | `"64Mi"` |  |
| app.service.annotations | object | `{}` |  |
| app.service.externalTrafficPolicy | string | `"Cluster"` |  |
| app.service.labels | object | `{}` |  |
| app.service.loadBalancerIP | string | `""` |  |
| app.service.loadBalancerSourceRanges | list | `[]` |  |
| app.service.nodePort | string | `nil` |  |
| app.service.port | int | `80` |  |
| app.service.targetPort | int | `8080` |  |
| app.service.type | string | `"ClusterIP"` |  |
| app.serviceMonitor.enabled | bool | `false` |  |
| app.startupProbe.failureThreshold | int | `30` |  |
| app.startupProbe.httpGet.path | string | `"/up"` |  |
| app.startupProbe.httpGet.port | string | `"http"` |  |
| app.startupProbe.periodSeconds | int | `5` |  |
| app.startupProbe.timeoutSeconds | int | `5` |  |
| app.strategy.rollingUpdate.maxSurge | int | `1` |  |
| app.strategy.rollingUpdate.maxUnavailable | int | `0` |  |
| app.strategy.type | string | `"RollingUpdate"` |  |
| app.terminationGracePeriodSeconds | int | `30` |  |
| app.tolerations | list | `[]` |  |
| app.topologySpreadConstraints | list | `[]` |  |
| automountServiceAccountToken | bool | `false` |  |
| containerSecurityContext.allowPrivilegeEscalation | bool | `false` |  |
| containerSecurityContext.capabilities.drop[0] | string | `"ALL"` |  |
| containerSecurityContext.readOnlyRootFilesystem | bool | `false` |  |
| envs | object | `{}` |  |
| existingEnvSecrets | list | `[]` |  |
| global | object | `{}` |  |
| httpRoute.annotations | object | `{}` |  |
| httpRoute.enabled | bool | `false` |  |
| httpRoute.hostnames | list | `[]` |  |
| httpRoute.listenerSet.annotations | object | `{}` |  |
| httpRoute.listenerSet.clusterIssuer | string | `""` |  |
| httpRoute.listenerSet.enabled | bool | `false` |  |
| httpRoute.listenerSet.gateway.name | string | `""` |  |
| httpRoute.listenerSet.gateway.namespace | string | `""` |  |
| httpRoute.listenerSet.name | string | `""` |  |
| httpRoute.listenerSet.port | int | `443` |  |
| httpRoute.listenerSet.secretName | string | `""` |  |
| httpRoute.name | string | `""` |  |
| httpRoute.parentRefs | list | `[]` |  |
| httpRoute.rules | list | `[]` |  |
| httpRoute.uptimeBridge.annotations | object | `{}` |  |
| httpRoute.uptimeBridge.enabled | bool | `false` |  |
| httpRoute.uptimeBridge.name | string | `""` |  |
| httpRoute.uptimeBridge.service.name | string | `""` |  |
| httpRoute.uptimeBridge.service.port | int | `80` |  |
| imagePullSecrets | list | `[]` |  |
| networkPolicy.egress.additionalRules | list | `[]` |  |
| networkPolicy.enabled | bool | `false` |  |
| networkPolicy.ingress.namespaceSelector.matchLabels."kubernetes.io/metadata.name" | string | `"ingress-nginx"` |  |
| networkPolicy.ingress.podSelector.matchLabels."app.kubernetes.io/name" | string | `"ingress-nginx"` |  |
| podSecurityContext.fsGroup | int | `33` |  |
| podSecurityContext.fsGroupChangePolicy | string | `"OnRootMismatch"` |  |
| podSecurityContext.runAsGroup | int | `33` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `33` |  |
| podSecurityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| queue.affinity | object | `{}` |  |
| queue.autoscaling.behavior | object | `{}` |  |
| queue.autoscaling.enabled | bool | `false` |  |
| queue.autoscaling.maxReplicas | int | `100` |  |
| queue.autoscaling.minReplicas | int | `1` |  |
| queue.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| queue.autoscaling.targetMemoryUtilizationPercentage | int | `80` |  |
| queue.command | string | `"php artisan horizon"` |  |
| queue.containerSecurityContext | object | `{}` |  |
| queue.enabled | bool | `false` |  |
| queue.extraVolumeMounts | list | `[]` |  |
| queue.extraVolumes | list | `[]` |  |
| queue.image.pullPolicy | string | `"Always"` |  |
| queue.image.repository | string | `"serversideup/php"` |  |
| queue.image.tag | string | `"8.6-cli"` |  |
| queue.initCommands[0] | string | `"php artisan optimize"` |  |
| queue.initCommands[1] | string | `"php artisan view:cache"` |  |
| queue.lifecycle | object | `{}` |  |
| queue.nodeSelector | object | `{}` |  |
| queue.podAnnotations | object | `{}` |  |
| queue.podDisruptionBudget.enabled | bool | `false` |  |
| queue.podDisruptionBudget.maxUnavailable | string | `nil` |  |
| queue.podDisruptionBudget.minAvailable | int | `1` |  |
| queue.podSecurityContext | object | `{}` |  |
| queue.priorityClassName | string | `""` |  |
| queue.replicaCount | int | `1` |  |
| queue.resources | object | `{}` |  |
| queue.revisionHistoryLimit | int | `10` |  |
| queue.runtimeCache.sizeLimit | string | `"64Mi"` |  |
| queue.strategy.rollingUpdate.maxSurge | int | `1` |  |
| queue.strategy.rollingUpdate.maxUnavailable | string | `"50%"` |  |
| queue.strategy.type | string | `"RollingUpdate"` |  |
| queue.terminationGracePeriodSeconds | int | `90` |  |
| queue.tolerations | list | `[]` |  |
| queue.topologySpreadConstraints | list | `[]` |  |
| reverb.affinity | object | `{}` |  |
| reverb.autoscaling.behavior | object | `{}` |  |
| reverb.autoscaling.enabled | bool | `false` |  |
| reverb.autoscaling.maxReplicas | int | `20` |  |
| reverb.autoscaling.minReplicas | int | `1` |  |
| reverb.autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| reverb.autoscaling.targetMemoryUtilizationPercentage | int | `80` |  |
| reverb.command | string | `"php artisan reverb:start --host=0.0.0.0 --port=8080"` |  |
| reverb.containerSecurityContext | object | `{}` |  |
| reverb.enabled | bool | `false` |  |
| reverb.extraVolumeMounts | list | `[]` |  |
| reverb.extraVolumes | list | `[]` |  |
| reverb.image.pullPolicy | string | `"Always"` |  |
| reverb.image.repository | string | `"serversideup/php"` |  |
| reverb.image.tag | string | `"8.6-cli"` |  |
| reverb.ingress.annotations | object | `{}` |  |
| reverb.ingress.enabled | bool | `false` |  |
| reverb.ingress.hosts[0].host | string | `"reverb.example.com"` |  |
| reverb.ingress.hosts[0].paths[0] | string | `"/"` |  |
| reverb.ingress.ingressClassName | string | `""` |  |
| reverb.ingress.tls | list | `[]` |  |
| reverb.lifecycle | object | `{}` |  |
| reverb.livenessProbe.initialDelaySeconds | int | `15` |  |
| reverb.livenessProbe.periodSeconds | int | `20` |  |
| reverb.livenessProbe.tcpSocket.port | string | `"http"` |  |
| reverb.livenessProbe.timeoutSeconds | int | `5` |  |
| reverb.nodeSelector | object | `{}` |  |
| reverb.podAnnotations | object | `{}` |  |
| reverb.podDisruptionBudget.enabled | bool | `false` |  |
| reverb.podDisruptionBudget.maxUnavailable | string | `nil` |  |
| reverb.podDisruptionBudget.minAvailable | int | `1` |  |
| reverb.podSecurityContext | object | `{}` |  |
| reverb.priorityClassName | string | `""` |  |
| reverb.readinessProbe.initialDelaySeconds | int | `5` |  |
| reverb.readinessProbe.periodSeconds | int | `10` |  |
| reverb.readinessProbe.tcpSocket.port | string | `"http"` |  |
| reverb.readinessProbe.timeoutSeconds | int | `5` |  |
| reverb.replicaCount | int | `1` |  |
| reverb.resources | object | `{}` |  |
| reverb.revisionHistoryLimit | int | `10` |  |
| reverb.runtimeCache.sizeLimit | string | `"64Mi"` |  |
| reverb.service.annotations | object | `{}` |  |
| reverb.service.externalTrafficPolicy | string | `"Cluster"` |  |
| reverb.service.labels | object | `{}` |  |
| reverb.service.loadBalancerIP | string | `""` |  |
| reverb.service.loadBalancerSourceRanges | list | `[]` |  |
| reverb.service.nodePort | string | `nil` |  |
| reverb.service.port | int | `8080` |  |
| reverb.service.targetPort | int | `8080` |  |
| reverb.service.type | string | `"ClusterIP"` |  |
| reverb.startupProbe.failureThreshold | int | `30` |  |
| reverb.startupProbe.periodSeconds | int | `2` |  |
| reverb.startupProbe.tcpSocket.port | string | `"http"` |  |
| reverb.strategy.rollingUpdate.maxSurge | int | `1` |  |
| reverb.strategy.rollingUpdate.maxUnavailable | int | `0` |  |
| reverb.strategy.type | string | `"RollingUpdate"` |  |
| reverb.terminationGracePeriodSeconds | int | `30` |  |
| reverb.tolerations | list | `[]` |  |
| reverb.topologySpreadConstraints | list | `[]` |  |
| scheduler.affinity | object | `{}` |  |
| scheduler.command | string | `"php artisan schedule:work"` |  |
| scheduler.containerSecurityContext | object | `{}` |  |
| scheduler.enabled | bool | `false` |  |
| scheduler.extraVolumeMounts | list | `[]` |  |
| scheduler.extraVolumes | list | `[]` |  |
| scheduler.image.pullPolicy | string | `"Always"` |  |
| scheduler.image.repository | string | `"serversideup/php"` |  |
| scheduler.image.tag | string | `"8.6-cli"` |  |
| scheduler.initCommands[0] | string | `"php artisan optimize"` |  |
| scheduler.initCommands[1] | string | `"php artisan view:cache"` |  |
| scheduler.lifecycle | object | `{}` |  |
| scheduler.nodeSelector | object | `{}` |  |
| scheduler.podAnnotations | object | `{}` |  |
| scheduler.podSecurityContext | object | `{}` |  |
| scheduler.priorityClassName | string | `""` |  |
| scheduler.resources | object | `{}` |  |
| scheduler.revisionHistoryLimit | int | `10` |  |
| scheduler.runtimeCache.sizeLimit | string | `"64Mi"` |  |
| scheduler.terminationGracePeriodSeconds | int | `30` |  |
| scheduler.tolerations | list | `[]` |  |
| scheduler.topologySpreadConstraints | list | `[]` |  |
| secretEnvs | object | `{}` |  |
| serviceAccount.annotations | object | `{}` |  |
| serviceAccount.automountServiceAccountToken | bool | `false` |  |
| serviceAccount.create | bool | `false` |  |
| serviceAccount.name | string | `""` |  |
| statamic.contentWaitSeconds | int | `120` |  |
| statamic.enabled | bool | `false` |  |
| statamic.git.affinity | object | `{}` |  |
| statamic.git.backoffLimit | int | `1` |  |
| statamic.git.containerSecurityContext.allowPrivilegeEscalation | bool | `false` |  |
| statamic.git.containerSecurityContext.capabilities.drop[0] | string | `"ALL"` |  |
| statamic.git.containerSecurityContext.readOnlyRootFilesystem | bool | `false` |  |
| statamic.git.email | string | `"statamic@example.com"` |  |
| statamic.git.image.pullPolicy | string | `"IfNotPresent"` |  |
| statamic.git.image.repository | string | `"alpine/git"` |  |
| statamic.git.image.tag | string | `"v2.54.1"` |  |
| statamic.git.message | string | `"Update from production [ci skip]"` |  |
| statamic.git.nodeSelector | object | `{}` |  |
| statamic.git.podSecurityContext.fsGroup | int | `33` |  |
| statamic.git.podSecurityContext.fsGroupChangePolicy | string | `"OnRootMismatch"` |  |
| statamic.git.podSecurityContext.runAsGroup | int | `33` |  |
| statamic.git.podSecurityContext.runAsNonRoot | bool | `true` |  |
| statamic.git.podSecurityContext.runAsUser | int | `33` |  |
| statamic.git.podSecurityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| statamic.git.push | bool | `true` |  |
| statamic.git.resources | object | `{}` |  |
| statamic.git.sync | string | `"commit"` | rebase, then push when `push` is true so a deploy does not leave the volume ahead of origin. The CronJob still commits Control Panel saves between deploys. Never Statamic PHP. reset: discard local PVC edits and match origin (staging). preserve: skip pull when dirty. |
| statamic.git.tolerations | list | `[]` |  |
| statamic.git.ttlSecondsAfterFinished | int | `300` |  |
| statamic.git.unpackLimit | int | `100000` |  |
| statamic.git.user | string | `"statamic"` |  |
| statamic.persistence.accessMode | string | `"ReadWriteOnce"` |  |
| statamic.persistence.size | string | `"10Gi"` |  |
| statamic.persistence.storageClass | string | `""` |  |
| statamic.repo.branch | string | `""` |  |
| statamic.repo.existingSecret | string | `""` |  |
| statamic.repo.knownHosts | string | `""` |  |
| statamic.repo.sshPrivateKey | string | `""` |  |
| statamic.repo.sshUrl | string | `"git@github.com:org/repository.git"` |  |
| statamic.schedule | string | `"*/10 * * * *"` |  |
| statamic.webCommand | string | `"exec frankenphp run --config /etc/frankenphp/Caddyfile --adapter caddyfile"` |  |
| valkey.auth.aclUsers.default.permissions | string | `"~* &* +@all"` |  |
| valkey.auth.enabled | bool | `true` |  |
| valkey.enabled | bool | `false` |  |
| valkey.extraConfig | string | `"appendonly yes\nsave \"\"\n"` |  |
| valkey.persistence.enabled | bool | `true` |  |
| valkey.persistence.existingClaim | string | `""` |  |
| valkey.persistence.size | string | `"8Gi"` |  |
| valkey.persistence.storageClass | string | `""` |  |
| webRoot | string | `"/var/www/html"` |  |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.14.2](https://github.com/norwoodj/helm-docs/releases/v1.14.2)
