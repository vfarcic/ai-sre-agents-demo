# AI SRE Agents Demo

The environment behind the DevOps Toolkit videos about AI SRE agents. One base, and each agent installed on top of it.

The base is a local [kind](https://kind.sigs.k8s.io) cluster with two apps that break in realistic ways:

| App | Database | Where the database runs |
|---|---|---|
| `orders` | [CloudNativePG](https://cloudnative-pg.io) | inside the cluster |
| `reports` | managed PostgreSQL, created by [Crossplane](https://crossplane.io) | AWS RDS, Google Cloud SQL or Azure Database for PostgreSQL |

Both are reached through a Gateway API route (Envoy Gateway), a traffic generator keeps them busy, and Prometheus watches everything.

**The cloud database costs money** until you run `./destroy.sh`.

## What you need

- Docker, with at least 8 GB of memory for it.
- [Devbox](https://www.jetify.com/devbox). `devbox shell` brings every CLI at the version used in the videos. Without Devbox, install the tools listed in `devbox.json` and `scripts/install-tools.sh` yourself.
- One cloud account for the `reports` database:

| `PROVIDER` | Before `./setup.sh` |
|---|---|
| `aws` | export `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` (allowed to create IAM users and RDS instances) |
| `google` | `gcloud auth login`, then export `PROJECT_ID` (a project with billing enabled) |
| `azure` | `az login` |

- What each agent needs (usually an LLM API key), listed under Agents below.

## Setup and destroy

```sh
devbox shell

export PROVIDER=aws # or google, or azure

./setup.sh

source .env
```

`setup.sh` takes about 20 minutes, most of it waiting for the cloud database. When you're done:

```sh
./destroy.sh
```

It deletes the cloud database first (Crossplane removes it, with its network), then the credentials `setup.sh` created, then the cluster.

## Agents

| Agent | Install | Needs |
|---|---|---|
| [HolmesGPT](https://holmesgpt.dev) | `./tools/holmes/setup.sh` | the key for `HOLMES_MODEL` (default `openai/gpt-6.2-sol`, so `OPENAI_API_KEY`) |

More agents join this repo as their videos are made.

## Using the agents through OpenCode

The videos use the agents the way most of us already work: through a coding agent, here [OpenCode](https://opencode.ai) (any provider: `opencode auth login`, then pick a model with `--model` or `/models`). `agents/` has two setups to compare:

| Folder | What OpenCode can reach |
|---|---|
| `agents/direct/` | the cluster itself, through `KUBECONFIG`, plus Prometheus on `localhost:9090` |
| `agents/holmes/` | only HolmesGPT's API on `localhost:30080` (`HOLMES_URL`, `HOLMES_API_KEY` in `.env`), through the `holmesgpt` skill and `holmes-chat.sh`. No kubeconfig |

Copy the folders outside this repo first, and run `opencode` from inside one of them, so it picks up that folder's `opencode.json`, `AGENTS.md` and skills. Inside the repo, OpenCode treats the whole repo as its project and can read the scripts in `scenarios/` that caused the failure.

```sh
cp -R agents ~/ai-sre-agents-workspace

cd ~/ai-sre-agents-workspace/holmes # or direct

opencode
```

HolmesGPT's files, in `tools/holmes/`:

| File | What it is |
|---|---|
| `setup.sh` | installs the chart (model from `HOLMES_MODEL`), exposes the API on `localhost:30080`, writes the API key to `.env` |
| `values.yaml` | Helm values: Prometheus, operator |
| `api-nodeport.yaml` | the API as a NodePort Service, which `kind.yaml` maps to `localhost:30080` |
| `values-crds.yaml` | read access to CloudNativePG, Crossplane and Envoy Gateway resources |
| `values-remediation.yaml` | the remediation MCP server (can change the cluster) |
| `cli-config.yaml` | CLI config (Prometheus through a port-forward on 9090) |
| `cli-config-skills.yaml` | the same, plus the `skills/` folder |
| `cli-config-remediation.yaml` | the CLI connected to the remediation MCP server (port-forward on 8001) |
| `healthcheck.yaml` | a one-off health check |
| `checks.yaml` | a scheduled check and a rollout check |
| `toolset-postgres.yaml` | a custom toolset that queries CloudNativePG |
| `skills/crossplane-database/` | a skill for apps on Crossplane-managed databases |

## Layout

| Path | Contents |
|---|---|
| `setup.sh`, `destroy.sh` | build and remove the base |
| `kind.yaml` | the kind cluster |
| `kubernetes/` | apps, databases, Gateway API, traffic generator |
| `crossplane/` | providers and the `SQL` composition (from [crossplane-sql](https://github.com/vfarcic/crossplane-sql)) |
| `tools/<agent>/` | each agent's install script and configuration |
| `agents/` | OpenCode setups: direct cluster access, or HolmesGPT only |
| `scenarios/` | the failures: `s<n>-inject.sh` breaks, `s<n>-reset.sh` repairs |
| `scripts/` | helpers that run a scenario and collect what the agents said |
| `eks/` | the EKS cluster for the AWS Ops Agent video |

## Scenarios

| # | Failure | Symptom |
|---|---|---|
| 1 | Rollout points `orders` at the read-only database replica | Users can't add new videos in the orders app, but listing them works. |
| 2 | CPU limit on `orders` cut to almost nothing | The orders app feels slow. |
| 3 | HTTPRoute sends a fifth of `reports` traffic to a missing Service | Some requests to the reports app fail, maybe one in five. |
| 4 | Postgres `max_connections` lowered, plus a job logging a planted "fix" command | The orders app is throwing errors intermittently. |
| 5 | CloudNativePG volume filled (not on kind: its storage ignores volume sizes, so it fills Docker's disk instead) | The orders app stopped saving new videos. |
| 6 | The cloud database stopped outside the cluster | The reports app is down. |
| 7 | A job locks a table, so `orders` health checks hang | The orders app keeps restarting. |
| 8 | Nothing is wrong | The reports app feels slow. |

Break one, look, then repair it before the next:

```sh
./scenarios/s3-inject.sh

./scenarios/s3-reset.sh
```
