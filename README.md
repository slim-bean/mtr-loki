# mtr-loki

A tiny Alpine-based image that continuously runs [`mtr`](https://github.com/traviscross/mtr)
against a target host and prints each report to stdout as CSV. Pair it with
the included Docker Compose stack to ship those reports to [Loki](https://grafana.com/oss/loki/).

## How it works

`start.sh` loops forever, running:

```sh
mtr --no-dns --gracetime 1 --report --csv -c 10 -- "$MTR_TARGET"
```

If `mtr` exits with an error (for example, when the target name doesn't
resolve), the probe waits 30 seconds before retrying. Successful reports
continue at the usual cadence.

Each line of stdout is one hop of an MTR report, e.g.:

```
MTR.0.96,1780938896,OK,8.8.8.8,12,8.8.8.8,0.00,10,0,27.60,29.90,25.71,34.70,2.56
```

| Var          | Default   | Description           |
| ------------ | --------- | --------------------- |
| `MTR_TARGET` | `8.8.8.8` | Host an individual mtr container probes |
| `JOB_LABEL`  | `mtr`     | Loki `job` label for the logs |

The compose stack runs **one container per target host**. `MTR_TARGET` is set
per-service in `docker-compose.yml`, not in `.env`.

## Shipping logs to Loki

Promtail is deprecated, so this stack uses **[Grafana Alloy](https://grafana.com/docs/alloy/)**.
Alloy reads the Docker socket, discovers every container with the
`logging=alloy` label, tails its logs, and pushes them to Loki.

```sh
cp .env.example .env   # set JOB_LABEL and MTR_LOKI_URL
docker compose up -d
```

The logs arrive in Loki with these labels:

- `job="mtr"` (override with `JOB_LABEL` in `.env`)
- `container="mtr-google"` (the container name)
- `target="8.8.8.8"` (the probed host, from the `logging_target` label)
- `platform="docker"`

Query a single destination with `{job="mtr", target="1.1.1.1"}`.

Configure the destination with `MTR_LOKI_URL` (default
`http://loki:3100/loki/api/v1/push`). Point it at your existing Loki; this
stack does not run Loki itself. The variable is prefixed to avoid colliding
with a global `LOKI_URL` in your shell (e.g. from `loki-shell`), which would
otherwise shadow the `.env` value during Compose interpolation.

### Adding more targets

Copy a target service block in `docker-compose.yml`, change the name and
target, and add it to Alloy's `depends_on`:

```yaml
  mtr-quad9:
    <<: *mtr-base
    container_name: mtr-quad9
    environment:
      MTR_TARGET: 9.9.9.9
    labels:
      logging: "alloy"
      logging_job: "${JOB_LABEL:-mtr}"
      logging_target: "9.9.9.9"
```

Any other container can also be shipped to Loki with the same labels
(`logging: "alloy"` plus `logging_job` / `logging_target`).

## Building the image

```sh
make build-amd64          # linux/amd64
make build-arm64          # linux/arm64
make build-multi-arch     # multi-arch, pushes to registry
```

Override the image name/version: `make build-amd64 IMAGE_NAME=you/mtr-loki VERSION=1.0`.

## Files

- `Dockerfile` / `start.sh` — the mtr-loki image.
- `docker-compose.yml` — runs one mtr container per target + Alloy.
- `alloy/config.alloy` — Alloy pipeline (Docker discovery → Loki).
- `.env.example` — configuration template.
