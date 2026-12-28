# Security Policy

## Scope

This policy applies to PulseDuty Infrastructure Agent,
including its published binaries, authenticated HTTP API,
container images, installation scripts and deployment
configurations.

## Reporting a Vulnerability

Please report potential security vulnerabilities
confidentially using
[GitHub private vulnerability reporting](https://github.com/GadMugambi/pulseduty-agent-releases/security/advisories/new).

Do not report unpatched security vulnerabilities through
public GitHub issues, discussions or release comments.

When submitting a report, please include:

- A description of the vulnerability and its potential impact.
- Steps to reproduce the issue or a proof of concept.
- The affected agent version.
- Operating system and CPU architecture.
- Installation or deployment method.
- Relevant API endpoints or affected components.
- Relevant logs with sensitive information removed.

Never include production API secrets, access tokens,
customer data or other confidential credentials.

Only perform security testing against systems you own
or have explicit authorization to test.

## Vulnerability Handling

Reports will be reviewed by authorized maintainers.

Where appropriate, maintainers will investigate the issue,
develop and test a fix, and distribute corrected release
artifacts.

Please allow maintainers an opportunity to investigate
and address the vulnerability before public disclosure.

## Security Updates

Security updates are distributed through the
[official releases](https://github.com/GadMugambi/pulseduty-agent-releases/releases)
and applicable container images.

We recommend installing the latest applicable security
updates.

This policy does not establish a fixed support lifetime
or guaranteed response time.

## Secure Deployment

- Use HTTPS or a trusted private network for remote monitoring.
- Restrict agent access using appropriate firewall rules.
- Use a strong, unique API secret for each installation.
- Keep secrets out of version control and public logs.
- Verify downloaded archives against published checksums.
- Review installation scripts before executing them with
  elevated privileges.
- Grant only the permissions required by your deployment.

See [README.md](./README.md) for installation and deployment
guidance.

Thank you for helping us maintain a secure and reliable
PulseDuty Infrastructure Agent.
