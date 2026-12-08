# laravel-go-app

A Helm chart for running [Laravel for Go](https://go.laravel.com) applications
on Kubernetes.

## Install

```sh
helm repo add olidev https://helm-charts.oli-the.dev
helm install my-app olidev/laravel-go-app --set image.repository=ghcr.io/org/app --set image.tag=main-20260101000000
```

## How it runs the app

A Laravel for Go app is one binary, and its first argument picks the command.
The chart starts the same `image` as three components:

- `app` serves HTTP (no arguments). `migrate --force` runs first as an init
  container of every app pod. The chart sets `SERVER_HOST=0.0.0.0` and
  `SERVER_PORT` to `app.port`, and probes `/up`.
- `scheduler` runs `schedule:work`, always as one replica with `Recreate`, so no
  task runs twice during a rollout.
- `queue` runs `queue:work` when `queue.enabled` is true.

No container runs a shell, so distroless images work. The root filesystem is
read-only; `storage` mounts a writable volume at `/app/storage`.

## Values and secrets

Put non-secret configuration in `envs` (a ConfigMap) and secrets in
`secretEnvs` (a Secret). Every pod carries a checksum of both, so changing a
value and upgrading the release restarts the pods with it. With Flux, keep
`secretEnvs` in a SOPS-encrypted values file passed through `valuesFrom`.

`existingEnvSecrets` adds Secrets the chart does not manage. The chart cannot
see their content, so changing them does not restart the pods.
