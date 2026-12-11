# Security policy

MORI is a local-first desktop application. It has no accounts, no backend, no telemetry
and no remote crash reporting, so the main security surface is the local database, the
local file importer and any source adapter that talks to an official public API.

## Supported versions

**Latest release only.** Security fixes land on the newest release; older pre-alpha
builds are not maintained.

## Reporting a vulnerability privately

Please do **not** open a public issue for a vulnerability.

1. Open the repository's **Security** tab and choose **Report a vulnerability**
   (GitHub private vulnerability reporting).
2. If that option is not visible, the maintainer has not enabled private vulnerability
   reporting for the repository yet. In that case, contact the maintainer privately
   through their GitHub profile and ask where to send the report. Do not post details in
   a public issue.

The maintainer enables private vulnerability reporting in the repository settings
(Settings → Security → Code security and analysis), so reports can be discussed and fixed
before disclosure.

## What to include

- MORI version and Windows version.
- A description of the issue and its impact.
- Reproduction steps or a proof of concept.
- Any relevant local log lines from `%LOCALAPPDATA%\MORI\logs`, with personal
  information removed.

## What to expect

This is a volunteer, pre-alpha project: reports are handled on a best-effort basis and
there is no bug bounty. Please allow time for a fix before disclosing the issue publicly.
