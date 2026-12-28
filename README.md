# PulseDuty Infrastructure Agent

[![GitHub Release](https://img.shields.io/github/v/release/GadMugambi/pulseduty-agent-releases)](https://github.com/GadMugambi/pulseduty-agent-releases/releases/latest)
[![GitHub Downloads](https://img.shields.io/github/downloads/GadMugambi/pulseduty-agent-releases/total)](https://github.com/GadMugambi/pulseduty-agent-releases/releases)

PulseDuty Infrastructure Agent is a lightweight monitoring agent that collects system and infrastructure metrics from your servers and exposes them through an authenticated HTTP API.

It enables PulseDuty to monitor the health, performance and resource utilization of your infrastructure.

This repository contains official release binaries, installation scripts and deployment configurations.

## Features

- CPU utilization and processor information.
- Memory and swap utilization.
- Disk usage and disk performance metrics.
- Network interface statistics.
- Host information and system uptime.
- Docker container metrics.
- SMART disk health metrics.
- RAID information.
- Bearer token authentication.
- SHA-256 release archive verification.
- Native service installation on Linux, macOS and Windows.
- Docker and Kubernetes deployment support.

Metric availability depends on the operating system, hardware, permissions and deployment method.

## Supported platforms

| Operating system | Architectures |
| --- | --- |
| Linux | amd64, arm64, armv6, armv7 |
| macOS | amd64, arm64 |
| Windows | amd64, arm64 |
| Docker | linux/amd64, linux/arm64 |

The automated Linux installer requires systemd and supports amd64 and arm64. Other Linux architectures can be installed manually using the appropriate release archive.

## Installation

The installation methods below require a published release. If no release is available yet, wait for the first official release.

### Linux

Download and review the installation script:

```bash
curl -fsSL \
  https://raw.githubusercontent.com/GadMugambi/pulseduty-agent-releases/main/deployment/linux/install.sh \
  -o install-pulseduty-agent.sh
```

Run the installer:

```bash
sudo bash install-pulseduty-agent.sh
```

The installer downloads the latest release, verifies its SHA-256 checksum and configures a systemd service.

The service is named `pulseduty-agent`.

Check its status:

```bash
sudo systemctl status pulseduty-agent
```

View service logs:

```bash
sudo journalctl -u pulseduty-agent -f
```

### macOS

Download and review the installation script:

```bash
curl -fsSL \
  https://raw.githubusercontent.com/GadMugambi/pulseduty-agent-releases/main/deployment/macos/install.sh \
  -o install-pulseduty-agent.sh
```

Run the installer:

```bash
sudo bash install-pulseduty-agent.sh
```

The installer downloads the latest release, verifies its SHA-256 checksum and configures a launchd service.

The service identifier is `com.pulseduty.agent`.

Check its status:

```bash
sudo launchctl print system/com.pulseduty.agent
```

### Windows

Open PowerShell as Administrator.

Download and review the installation script:

```powershell
Invoke-WebRequest `
  -Uri "https://raw.githubusercontent.com/GadMugambi/pulseduty-agent-releases/main/deployment/windows/install.ps1" `
  -OutFile "install-pulseduty-agent.ps1"
```

Run the installer:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-pulseduty-agent.ps1
```

The installer downloads the latest release, verifies its SHA-256 checksum and configures a Windows service.

Check the service status:

```powershell
Get-Service -Name pulseduty-agent
```

### Docker

The official container image is:

```text
ghcr.io/gadmugambi/pulseduty-agent
```

Create a protected environment file containing a randomly generated API secret:

```bash
(
  umask 077
  set -C
  API_SECRET=$(openssl rand -hex 32) || exit 1
  printf 'API_SECRET=%s\n' "$API_SECRET" > pulseduty-agent.env
)
```

Start the agent:

```bash
docker run -d \
  --name pulseduty-agent \
  --restart unless-stopped \
  --env-file pulseduty-agent.env \
  -e GIN_MODE=release \
  -p 127.0.0.1:59232:59232 \
  -v /etc/os-release:/etc/os-release:ro \
  ghcr.io/gadmugambi/pulseduty-agent:latest
```

This example binds the published port to localhost. Configure a reverse proxy or another secure networking method to allow remote access from PulseDuty.

For reproducible deployments, replace `latest` with a published version tag.

Containerized deployments may provide a different view of system resources than native installations.

Docker container metrics require additional access to the Docker daemon. Mounting the Docker socket grants significant privileges and should only be done after reviewing the security implications.

SMART metrics are not supported by the standard container deployment.

Native SMART monitoring requires smartmontools 7.0 or newer, compatible storage devices and sufficient permissions to access those devices.

### Kubernetes

A Helm chart is available for Kubernetes deployments.

See the [Helm installation guide](deployment/helm/pulseduty-agent/INSTALLATION.md).

### HTTPS reverse proxy

A Docker Compose configuration using Caddy is available for deployments requiring HTTPS.

See the [Caddy reverse proxy configuration](deployment/reverse-proxy-compose/caddy.compose.yml).

Configure your domain, DNS records and API secret before starting the deployment.

## Connecting to PulseDuty

After installing the agent:

1. Confirm that the agent is running.
2. Ensure that PulseDuty can securely reach the agent.
3. Add an infrastructure monitor in PulseDuty.
4. Enter the agent's metrics endpoint.
5. Enter the API secret configured during installation.
6. Save the monitor and verify that metrics are being collected.

The default metrics endpoint is:

```text
http://YOUR_SERVER_ADDRESS:59232/api/v1/metrics
```

For remote monitoring over the internet, use HTTPS:

```text
https://agent.example.com/api/v1/metrics
```

PulseDuty polls the agent to retrieve infrastructure metrics. The agent does not independently push metrics to PulseDuty.

## Configuration

| Variable | Description | Default |
| --- | --- | --- |
| `API_SECRET` | API authentication secret | Unset |
| `API_SECRET_FILE` | Path to a file containing the API secret | Unset |
| `PORT` | HTTP server port | `59232` |
| `LISTEN` | HTTP server listen address | `0.0.0.0` |
| `GIN_MODE` | HTTP framework operating mode | Release mode |
| `SMART_DEVICES` | Optional SMART device configuration | Unset |

Configure exactly one of `API_SECRET` or `API_SECRET_FILE`.
The agent will reject startup if both are configured or if no usable secret is provided.

Secrets shorter than 16 characters generate a startup warning.
Use a unique, randomly generated API secret for each agent.
A 32-byte random secret generated with `openssl rand -hex 32` is recommended.

Do not commit API secrets, secret files or environment files to Git.

## API endpoints

| Endpoint | Authentication |
| --- | --- |
| `/health` | Not required |
| `/api/v1/metrics` | Required |
| `/api/v1/metrics/cpu` | Required |
| `/api/v1/metrics/memory` | Required |
| `/api/v1/metrics/disk` | Required |
| `/api/v1/metrics/host` | Required |
| `/api/v1/metrics/net` | Required |
| `/api/v1/metrics/smart` | Required |
| `/api/v1/metrics/raid` | Required |
| `/api/v1/metrics/docker` | Required |

Check the agent's health locally:

```bash
curl http://127.0.0.1:59232/health
```

Retrieve authenticated metrics from a Bash shell:

```bash
(
  read -r -s -p "Agent API secret: " API_SECRET
  printf '\n'

  if [[ -z "$API_SECRET" ]]; then
    echo "An API secret is required." >&2
    exit 1
  fi

  printf 'Authorization: Bearer %s\n' "$API_SECRET" |
    curl -fsS \
      --header @- \
      http://127.0.0.1:59232/api/v1/metrics
)
```

The secret is entered interactively without being displayed.
The authorization header is passed to curl through standard input
rather than exposing the secret in its command-line arguments.

An HTTP `207 Multi-Status` response indicates that some metrics were collected successfully while other metric collectors reported errors.

## Releases

Official release archives are available on the [GitHub Releases page](https://github.com/GadMugambi/pulseduty-agent-releases/releases).

Release assets include:

- Platform-specific executable archives.
- SHA-256 checksum manifests.
- Software bills of materials (SBOMs).

Native installation scripts verify the downloaded archive against the published checksum manifest before extracting or installing it.

For manual installation, download the appropriate archive and verify its SHA-256 checksum against `checksums.txt` before running the executable.

## Security

To report a potential security vulnerability, use
[confidential vulnerability reporting](https://github.com/GadMugambi/pulseduty-agent-releases/security/advisories/new).

See our [Security Policy](./SECURITY.md) for reporting
instructions and security update guidance.

Do not disclose unpatched vulnerabilities through public
issues or discussions.


- Use HTTPS or a trusted private network for remote monitoring.
- Restrict agent access using appropriate firewall rules.
- Use a strong, unique API secret for each installation.
- Keep secrets out of version control and public logs.
- Review installation scripts before executing them with elevated privileges.
- Keep the agent updated to a supported release.
- Grant only the permissions required by your deployment.

The agent's HTTP API uses bearer token authentication. Authentication alone does not encrypt network traffic.

SHA-256 verification detects archive corruption or modification relative to the published checksum manifest. It is not a substitute for independently signed release artifacts.

## Upgrading

For native installations, rerun the appropriate installation script to install the latest published release.

The installers are designed to preserve the existing API secret during upgrades.

For Docker and Kubernetes deployments, update the image to the desired published version and recreate or roll out the deployment.

## Acknowledgements

PulseDuty Infrastructure Agent is derived from [Capture](https://github.com/bluewave-labs/capture), originally developed by BlueWave Labs and its contributors.

We acknowledge the original project and the contributions of its maintainers.

## About this repository

This repository is the official public distribution channel for PulseDuty Infrastructure Agent.

It contains release artifacts, installation scripts and deployment configurations. It is not the agent's development source repository.

### Docker API compatibility

Docker container monitoring requires a Docker Engine supporting
API version 1.40 or newer.

The agent automatically negotiates the Docker API version unless
an explicit version is configured through the environment.

Docker is not required for other infrastructure metrics.
