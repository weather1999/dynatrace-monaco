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

`projects/labs-platform/workflow/problem-notification-workflow.json` sends email, Slack, and ServiceNow alerts on Davis AI problems. The email step ships pre-wired for **Mailjet** (suitable for trial tenants), but **licensed/production tenants should use the Dynatrace built-in email action** instead — no external API key required.

#### Option A — Mailjet (trial tenants)

Mailjet works on any tenant, including free trials, because it calls Mailjet's API over HTTPS from within the workflow JavaScript step.

1. Sign up at [mailjet.com](https://www.mailjet.com) and verify a sender domain.
2. Generate an API key pair under **Account → API Keys**.
3. Fill in `.env`:
   ```
   MAILJET_API_KEY=YOUR_MAILJET_API_KEY
   MAILJET_SECRET_KEY=YOUR_MAILJET_SECRET_KEY
   ALERT_FROM_EMAIL=alerts@yourdomain.com
   ALERT_TO_EMAIL=you@yourdomain.com
   ```
4. In `problem-notification-workflow.json`, the email step (`send_email_notification`) already uses these values — no JSON change needed beyond the placeholder replacements.

> The workflow uses `btoa(API_KEY:SECRET_KEY)` for Basic auth against `https://api.mailjet.com/v3.1/send`. If you prefer SendGrid or another provider, replace the fetch call in that step accordingly.

---

#### Option B — Dynatrace built-in email (licensed / production tenants)

Licensed Dynatrace tenants have access to the `dynatrace.automations:send-email` built-in action, which routes through Dynatrace's own email infrastructure — no external credentials needed.

**One-time setup in Dynatrace UI:**
1. Go to **Settings → Integration → Alerting → Email integration**
2. Configure your SMTP relay or enable the Dynatrace-managed mail service
3. Add recipient addresses to the allowed list if required by your org's settings

**Replace the Mailjet step in the workflow JSON:**

Open `projects/labs-platform/workflow/problem-notification-workflow.json` and replace the `send_email_notification` action block with:

```json
{
  "name": "send_email_notification",
  "description": "Send email via Dynatrace built-in mail daemon",
  "action": "dynatrace.automations:send-email",
  "input": {
    "to": ["YOUR_ALERT_EMAIL@example.com"],
    "subject": "[{{ result('extract_problem_details').severity }}] {{ result('extract_problem_details').title }}",
    "message": "Problem ID: {{ result('extract_problem_details').problemId }}\nImpacted: {{ result('extract_problem_details').entities }}\nSeverity: {{ result('extract_problem_details').severity }}\n\nView: {{ result('extract_problem_details').problemUrl }}",
    "contentType": "text/plain"
  },
  "conditions": {
    "states": {
      "extract_problem_details": "OK"
    },
    "custom": ""
  },
  "position": {
    "x": 0,
    "y": 2
  }
}
```

For HTML body, set `"contentType": "text/html"` and pass the full HTML string in `"message"`.

> The `dynatrace.automations:send-email` action requires the `automation:workflows:write` OAuth scope — already included in the scope list above. No additional `.env` keys are needed.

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
