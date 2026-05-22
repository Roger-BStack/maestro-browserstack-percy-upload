# maestro-browserstack-percy-upload

A shell script that automates running [Maestro](https://maestro.mobile.dev/) UI tests on [BrowserStack App Automate](https://www.browserstack.com/app-automate) and uploading the resulting screenshots to [Percy](https://percy.io/) for visual review.

---

## What It Does

`maestro_browserstack_percy_upload.sh` performs the following steps end-to-end:

1. **Upload APK** — Uploads your Android app to BrowserStack App Automate.
2. **Upload Test Suite** — Uploads your Maestro test suite ZIP to BrowserStack.
3. **Trigger Build** — Starts a Maestro build on the configured device.
4. **Poll Build Status** — Checks build status every 30 seconds, with a 30-minute timeout.
5. **Wait for Screenshots** — Waits 5 minutes for BrowserStack to package screenshot ZIPs.
6. **Download & Upload to Percy** — For every device → session → test class → test case, downloads the screenshot ZIP from BrowserStack and uploads all images to Percy using `npx percy upload`.
7. **Exit with Build Result** — Exits `0` if the build passed, `1` if it failed or timed out.

---

## Prerequisites

| Requirement | Notes |
|---|---|
| `bash` | Standard on macOS and Linux |
| `curl` | For BrowserStack API calls |
| `jq` | For JSON parsing (`brew install jq` / `apt-get install -y jq`) |
| `npx` / Node.js | Required for `percy upload` |
| BrowserStack account | App Automate plan |
| Percy account | For visual screenshot uploads |

---

## Environment Variables

Set the following before running the script:

| Variable | Description |
|---|---|
| `BROWSERSTACK_USERNAME` | Your BrowserStack username |
| `BROWSERSTACK_ACCESS_KEY` | Your BrowserStack access key |
| `PERCY_TOKEN` | Your Percy project token |

```bash
export BROWSERSTACK_USERNAME=your_username
export BROWSERSTACK_ACCESS_KEY=your_access_key
export PERCY_TOKEN=your_percy_token
```

---

## Configuration

Edit the variables at the top of `maestro_browserstack_percy_upload.sh` to match your project:

| Variable | Default | Description |
|---|---|---|
| `APK_PATH` | `./WikipediaSample.apk` | Path to your Android APK |
| `TEST_ZIP_PATH` | `./SAMPLE_ANDROID_TEST.zip` | Path to your Maestro test suite ZIP |

The target device, project name, and build name are set in the `browserstack_build_request` JSON block inside the script (step 3). Update `devices`, `project`, and `build` as needed.

---

## Installation

Install the Node.js dependencies (Percy CLI) before running the script:

```bash
npm install
```

This installs `@percy/cli`, which provides the `npx percy upload` command used to push screenshots to Percy.

---

## Usage

```bash
chmod +x maestro_browserstack_percy_upload.sh
./maestro_browserstack_percy_upload.sh
```

The script prints progress to stdout and exits with `0` (passed) or `1` (failed/timeout).

---

## Output

- **BrowserStack dashboard**: `https://app-automate.browserstack.com/dashboard/v2/builds/<BUILD_ID>`
- **Percy visual review**: `https://percy.io/<your-org>/<your-project>`

---

## CI/CD — Bitrise Setup

For running this script in a Bitrise pipeline, see **[BITRISE.md](./BITRISE.md)**.

That document covers:
- The full `bitrise.yml` workflow configuration
- How to set BrowserStack and Percy secrets in Bitrise
- Triggering builds automatically on push or pull request
- Recommended Bitrise stacks
- Troubleshooting common issues

---

## File Structure

```
.
├── maestro_browserstack_percy_upload.sh   # Main script
├── BITRISE.md                             # Bitrise CI/CD setup guide
├── bitrise.yml                            # Bitrise workflow definition
├── package.json                           # Node.js deps (Percy CLI)
├── WikipediaSample.apk                    # Sample Android app
└── SAMPLE_ANDROID_TEST.zip                # Sample Maestro test suite