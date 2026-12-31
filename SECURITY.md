# Security Policy

## Digital Signature Verification (REANE Trust PKI)

All official binary and script releases published by **REANE Network** are digitally signed with **REANE Official Release Signer** (issued by **REANE Ecosystem Trust Root CA**, SHA-1: `11E7E4087D771BE3FF4582C8E8045680A966ABDB`) with RFC 3161 Timestamping.

- Official Trust Verification & Releases Center: https://trust.reane.com.ua/releases.html
- Root CA Installation Guide: https://trust.reane.com.ua/install/

### Verify on Windows (PowerShell)
```powershell
Get-AuthenticodeSignature .\<filename> | Format-List Status, SignerCertificate, TimeStamperCertificate
Get-FileHash .\<filename> -Algorithm SHA256
```

## Privacy & Zero-PII Telemetry

Our smart launchers (`.cmd` / `.sh`) send a single optional, non-blocking, anonymous launch counter ping (`artifact_id`, `version`, `platform`) to `https://trust.reane.com.ua/api/verification/ecosystem/software/telemetry/launch` to count launches and notify about updates.
- **Zero PII**: No usernames, hostnames, file lists, keystrokes, or raw IP addresses are ever collected or stored.
- **Opt-out**: Set `REANE_NO_TELEMETRY=1` in your environment to disable the launch counter completely.

## Reporting a Vulnerability

Please report security issues responsibly via https://support.reane.com.ua/ or email `security@reane.com.ua`.
