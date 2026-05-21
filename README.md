# Dynatrace Monaco Configuration as Code

Deploy Dynatrace observability configurations (dashboards, SLOs, alerting, workflows, openpipeline, auto-tags) to any Dynatrace SaaS tenant using [Monaco CLI](https://github.com/Dynatrace/dynatrace-configuration-as-code).

---

## What's Included

```
dynatrace-monaco/
├── manifest.yaml                        # Environment + project definitions
├── deploy.sh                            # Deployment wrapper
├── .env.example                         # Credentials template (copy → .env)
└── projects/
    ├── labs/                            # Classic API configs (HTTP API v1/v2)
    │   ├── alerting/                    # Alerting profiles, anomaly detection, notifications
    │   ├── auto-tag/                    # Auto-tagging rules
    │   ├── davis-problems/              # Davis problem routing + pipelines
    │   ├── document/                    # Classic dashboards
    │   ├── openpipeline/                # Log ingestion pipelines + PII masking
    │   ├── slo/                         # Service Level Objectives
    │   ├── synthetic/                   # HTTP synthetic monitors
    │   └── workflow/                    # Automation workflows (classic)
    └── labs-platform/                   # Platform API configs (Grail + Automation)
        ├── document/                    # Platform dashboards (DQL-powered)
        └── workflow/                    # Automation workflows (problem notification)
```

---

## Prerequisites

| Requirement | Notes |
|---|---|
| Monaco CLI ≥ 2.28 | Install: `curl -L https://github.com/Dynatrace/dynatrace-configuration-as-code/releases/latest/download/monaco-linux-amd64 -o /usr/local/bin/monaco && chmod +x /usr/local/bin/monaco` |
| Dynatrace SaaS tenant | Classic (`*.live.dynatrace.com`) + Platform (`*.apps.dynatrace.com`) |
| Classic API Token | See scopes in `.env.example` |
| Platform OAuth Client | See scopes in `.env.example` |

---

## Setup

### Step 1 — Clone

```bash
git clone git@github.com:weather1999/dynatrace-monaco.git
cd dynatrace-monaco
chmod +x deploy.sh
```

### Step 2 — Configure credentials

```bash
cp .env.example .env
nano .env   # Fill in your tenant URLs and tokens
```

All tokens are read from `.env` at deploy time — the file is gitignored and never committed.

**Classic API token scopes** (create in Dynatrace UI → Access Tokens):
`ReadConfig, WriteConfig, settings.read, settings.write, entities.read, entities.write, slo.read, slo.write, syntheticLocations.read, syntheticLocations.write, ExternalSyntheticIntegration, problems.read, problems.write, apiTokens.read, apiTokens.write`

**Platform OAuth client scopes** (create in Dynatrace UI → Account Management → OAuth clients):
`app-engine:apps:run, automation:workflows:read, automation:workflows:write, document:documents:read, document:documents:write, document:documents:trash.delete, settings:objects:read, settings:objects:write`

### Step 3 — Adapt to your environment

Replace all placeholder values in the config files with your own:

| Placeholder | What to replace with |
|---|---|
| `YOUR_HOST_GROUP` | Your OneAgent host group name (e.g. `my_app_cluster`) |
| `YOUR_NETWORK_ZONE` | Your ActiveGate network zone (e.g. `us-east`) |
| `YOUR-TENANT-ID` | Your Dynatrace tenant ID |
| `YOUR_APP_SERVER_IP` | IP of your app server (for synthetic monitor) |
| `YOUR_INVENTORY_SERVER_IP` | IP of your inventory/backend server |
| `YOUR_BANK_SERVER_IP` | IP of your payment/third-party server |

Quick replace for host group and network zone:
```bash
# Replace YOUR_HOST_GROUP with your actual host group
find projects/ -type f | xargs sed -i 's/YOUR_HOST_GROUP/my_app_cluster/g'

# Replace YOUR_NETWORK_ZONE with your actual network zone
find projects/ -type f | xargs sed -i 's/YOUR_NETWORK_ZONE/us-east/g'
```

### Step 4 — Configure notification integrations (optional)

`projects/labs-platform/workflow/problem-notification-workflow.json` sends email (Mailjet), Slack, and ServiceNow alerts. Fill in the corresponding values in `.env` or remove the steps you don't need.

---

## Deploy

```bash
# Platform configs (dashboards, workflows, documents):
./deploy.sh --environment my-sandbox-platform --project labs-platform

# Classic configs (SLOs, alerting, anomaly detection, openpipeline):
./deploy.sh --environment my-sandbox --project labs

# Dry run (validate without applying):
./deploy.sh --environment my-sandbox --project labs --dry-run
```

> **Note:** Always deploy `labs-platform` and `labs` separately. Classic and Platform environments use different auth mechanisms — Monaco handles them independently via the manifest.

---

## Environment Names

The manifest defines two environments. These names are used in `--environment` flags:

| CLI name | Maps to |
|---|---|
| `my-sandbox` | Classic API — `DT_CLASSIC_URL` + `DT_API_TOKEN` |
| `my-sandbox-platform` | Platform API — `DT_PLATFORM_URL` + OAuth client |

Rename these in `manifest.yaml` to match your org naming convention.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `ERROR: .env not found` | Run `cp .env.example .env` and fill in values |
| `401 Unauthorized` | Check token scopes; ensure token is not expired |
| `monaco: command not found` | Install Monaco CLI — see Prerequisites |
| Platform deploy fails, classic succeeds | Ensure OAuth client has the document/automation scopes |
| SLOs not created | `slo.read` + `slo.write` scopes required on Classic token |
| Synthetic monitor fails to deploy | `syntheticLocations.read/write` + `ExternalSyntheticIntegration` scopes required |
