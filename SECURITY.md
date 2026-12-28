# Security Policy

## Supported Versions

| Version | Supported | Platform |
| --- | --- | --- |
| `1.0.x` | Yes | macOS 14.0+ (Intel `x86_64` & Apple Silicon `arm64`) |
| `< 1.0.0` | No | — |

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report vulnerabilities privately via GitHub Security Advisories:

- **[Report a vulnerability privately](https://github.com/fabiandariusz/chrono/security/advisories/new)**

Please include:
- A clear description of the issue and potential impact
- Steps to reproduce or a minimal proof of concept
- Affected Chrono version and macOS version / architecture (`x86_64` or `arm64`)

## Verifying Release Integrity & Provenance

All official releases published from `v1.0.0` onward include SHA-256 checksums, and releases built after `.github/workflows/release.yml` attestation enablement also include GitHub SLSA build provenance attestations:

```bash
# Verify SHA-256 checksums
shasum -a 256 -c SHA256SUMS.txt

# Verify SLSA build provenance (via GitHub CLI)
gh attestation verify Chrono-<version>-macOS-universal.dmg --repo fabiandariusz/chrono
gh attestation verify Chrono-<version>-macOS-universal.zip --repo fabiandariusz/chrono
```

## Advisory Disclosure Policy

Whenever a shipped release fixes a confirmed security vulnerability affecting users, a corresponding GitHub Security Advisory (GHSA) will be published alongside the patched release. (`v1.0.0` was the initial release with no prior shipped vulnerability fixes.)
