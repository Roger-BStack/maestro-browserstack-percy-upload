# Bitrise CI/CD — Maestro BrowserStack Workflow

This document describes how to implement and configure `bitrise.yml` to run Maestro UI tests on BrowserStack App Automate with Percy screenshot uploads.

---

## Overview

The `maestro-browserstack` workflow automates the following pipeline:

1. Upload the Android APK to BrowserStack
2. Upload the Maestro test suite ZIP to BrowserStack
3. Trigger a Maestro build on BrowserStack App Automate
4. Poll the build status every 30 seconds (30-minute timeout)
5. Wait 5 minutes for screenshot ZIPs to become available
6. Download screenshots per device/session/test and upload to Percy
7. Exit with the build result code (0 = passed, 1 = failed/timeout)

---

## Prerequisites

| Requirement | Notes |
|---|---|
| [Bitrise account](https://app.bitrise.io) | Free tier sufficient for getting started |
| BrowserStack account | App Automate plan required |
| Percy account | For visual screenshot uploads |
| `jq` installed on the Bitrise stack | Available on all standard Bitrise stacks |
| `curl` installed on the Bitrise stack | Available on all standard Bitrise stacks |
| `npx` / Node.js on the Bitrise stack | Required for `percy upload`; use a stack with Node.js pre-installed |
| Android APK file | `WikipediaSample.apk` (or your own APK) committed to the repo or fetched in a prior step |
| Maestro test suite ZIP | `SAMPLE_ANDROID_TEST.zip` committed to the repo or built in a prior step |

---

## Secret Environment Variables

Set the following as **Secrets** in Bitrise (never commit them to the repo):

| Secret Key | Where to get it |
|---|---|
| `BROWSERSTACK_USERNAME` | BrowserStack → Account → Settings → Username |
| `BROWSERSTACK_ACCESS_KEY` | BrowserStack → Account → Settings → Access Key |
| `PERCY_TOKEN` | Percy → Project Settings → Token |

**How to add secrets in Bitrise:**
1. Open your app in [app.bitrise.io](https://app.bitrise.io).
2. Go to **Workflows** → **Env Vars** → **Secrets** tab.
3. Click **Add new** and enter each key/value pair.
4. Ensure **Expose for Pull Requests** is **OFF** for all three secrets.

---

## Configuration Variables (`app.envs`)

These non-secret values are set at the top of `bitrise.yml` and can be overridden per workflow or per build:

| Variable | Default Value | Description |
|---|---|---|
| `APK_PATH` | `./WikipediaSample.apk` | Relative path to the APK inside the repo |
| `TEST_ZIP_PATH` | `./SAMPLE_ANDROID_TEST.zip` | Relative path to the Maestro test suite ZIP |
| `BROWSERSTACK_PROJECT` | `BrowserStack Maestro Samples` | Project name shown in BrowserStack dashboard |
| `BROWSERSTACK_BUILD` | `BrowserStack Maestro Sample Android Build` | Build name shown in BrowserStack dashboard |
| `BROWSERSTACK_DEVICE` | `Google Pixel 6-12.0` | Target device + OS version |
| `MAESTRO_VERSION` | `latest` | Maestro CLI version used by BrowserStack |
| `POLL_INTERVAL` | `30` | Seconds between status poll requests |
| `TIMEOUT_SECS` | `1800` | Max seconds to wait before declaring timeout (30 min) |

To change the target device, update `BROWSERSTACK_DEVICE` to any value from the [BrowserStack device list](https://www.browserstack.com/list-of-browsers-and-platforms/app_automate).

---

## Workflow Steps

### Step 1 — Upload App (APK)
Uploads the APK to BrowserStack and stores the returned `app_url` as the `APP_URL` env var for use in subsequent steps.

### Step 2 — Upload Test Suite (ZIP)
Uploads the Maestro test suite ZIP and stores the returned `test_suite_url` as `TEST_URL`.

### Step 3 — Trigger Maestro Build
Sends a POST request to the BrowserStack Maestro build API with the device, app URL, test suite URL, and project/build metadata. Stores the returned `build_id` as `BUILD_ID`.

### Step 4 — Poll Build Status
Polls `GET /builds/{build_id}` every `POLL_INTERVAL` seconds until:
- Status is `passed` → sets `BUILD_EXIT_CODE=0`
- Status is anything else (e.g. `failed`, `error`) → sets `BUILD_EXIT_CODE=1`
- `TIMEOUT_SECS` is exceeded → sets `BUILD_EXIT_CODE=1`

Stores final `BUILD_STATUS` and `BUILD_EXIT_CODE` for the last step.

### Step 5 — Wait for Screenshot ZIPs
Sleeps 300 seconds (5 minutes) to allow BrowserStack to package screenshot ZIPs before attempting download.

### Step 6 — Download Screenshots & Upload to Percy
For each device → session → test class → test case in the build response:
- Downloads the screenshot ZIP from BrowserStack (authenticated)
- Extracts the ZIP locally
- Runs `npx percy upload --verbose --strip-extensions <dir>` to upload all images

Screenshot ZIP filenames follow the pattern:
```
screens-<device>-<test_case_name>-<session_id>.zip
```

### Step 7 — Propagate Build Exit Code
Exits with `BUILD_EXIT_CODE` so Bitrise marks the build as **green** (passed) or **red** (failed) correctly.

---

## Adding the Workflow to Bitrise

### Option A — Upload `bitrise.yml` via the Bitrise website
1. In your Bitrise app, go to **Workflows** → **bitrise.yml** tab.
2. Paste or upload the contents of `bitrise.yml`.
3. Click **Save**.

### Option B — Store `bitrise.yml` in the repository (recommended)
1. Commit `bitrise.yml` to the root of your repository.
2. In Bitrise app settings → **Settings** → **Repository**, set **bitrise.yml location** to `bitrise.yml` (repo root).
3. Bitrise will read the file directly from the repo on every build.

---

## Triggering the Workflow

### Manual trigger
1. Go to your Bitrise app → **Start/Schedule a Build**.
2. Select the `maestro-browserstack` workflow.
3. Click **Start Build**.

### Automatic trigger (push / PR)
Add a `trigger_map` to `bitrise.yml`:

```yaml
trigger_map:
  - push_branch: main
    workflow: maestro-browserstack
  - pull_request_source_branch: "*"
    workflow: maestro-browserstack
```

---

## Recommended Bitrise Stack

Use a stack that includes Node.js, as `npx percy upload` requires it:

- **macOS** stacks: `macos-xcode-15` or later (Node.js pre-installed)
- **Linux** stacks: `ubuntu-22.04` with Node.js (set in **Stacks & Machines** in the Bitrise workflow editor)

---

## Viewing Results

| Resource | URL pattern |
|---|---|
| BrowserStack build dashboard | `https://app-automate.browserstack.com/dashboard/v2/builds/<BUILD_ID>` |
| Percy visual review | `https://percy.io/<your-org>/<your-project>` |

The BrowserStack dashboard URL is printed to the Bitrise build log at the end of Step 4.

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `app_url` is empty | APK path wrong or upload failed | Check `APK_PATH` and ensure the file is present in the workspace |
| `test_suite_url` is empty | ZIP path wrong or upload failed | Check `TEST_ZIP_PATH` |
| Build stuck in `running` forever | BrowserStack issue or device queue | Check BrowserStack dashboard; increase `TIMEOUT_SECS` if needed |
| Percy upload fails | `PERCY_TOKEN` not set or Node.js missing | Verify secret and stack |
| `jq: command not found` | Stack missing `jq` | Add a **Script** step before Step 1 to install: `brew install jq` (macOS) or `apt-get install -y jq` (Linux) |