@echo off
chcp 65001 >nul
setlocal EnableExtensions
title REANE Wi-Fi Rollback v1.0.0
set "SCRIPT_DIR=%~dp0"
set "TARGET=%SCRIPT_DIR%Fix-Wifi.ps1"
set "VERIFIER=%SCRIPT_DIR%REANE-Verify-Integrity.ps1"

if not exist "%TARGET%" (
    echo [ERROR] File not found: Fix-Wifi.ps1
    echo Please extract ALL files from the ZIP archive into one folder.
    pause
    exit /b 1
)

:: Step 1: Unblock downloaded ZIP files on any Windows 10/11 PC
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Get-ChildItem -LiteralPath '%SCRIPT_DIR%' -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue" >nul 2>&1

:: Step 2: Mandatory REANE Trust Digital Signature, Root CA & Anti-Tamper SHA-256 Verification
if not exist "%VERIFIER%" (
    echo [!] CRITICAL: REANE-Verify-Integrity.ps1 is missing! Archive is incomplete or tampered.
    pause
    exit /b 99
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%VERIFIER%" -TargetPath "%TARGET%" -ArtifactId "VRF-SW-WF2026" -ExpectedSha256 "0367173e7aee53befb060e84ef6c64d2e57884b61ed9390d6caf12c8150954a3" -AppSlug "wifi-fix" -FileMode "Authenticode"
if errorlevel 1 (
    pause
    exit /b 99
)

:: Step 3: Transparent Zero-PII launch counter (opt-out: set REANE_NO_TELEMETRY=1)
if /I not "%REANE_NO_TELEMETRY%"=="1" (
    start "" /B powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command "try { $b = @{ artifact_id='VRF-SW-WF2026'; version='1.0.0'; platform='windows'; launcher='Rollback-Wifi.cmd'; os_ver=[Environment]::OSVersion.Version.ToString() } | ConvertTo-Json -Compress; Invoke-RestMethod -Uri 'https://trust.reane.com.ua/api/verification/ecosystem/software/telemetry/launch' -Method Post -ContentType 'application/json' -Body $b -TimeoutSec 2 | Out-Null } catch { }" >nul 2>&1
)

:: Step 4: Launch verified official release
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%TARGET%" -Rollback %*
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
    echo.
    echo [REANE Launcher] Exited with code %RC%.
    pause
)
exit /b %RC%

:: SIG # Begin signature block
:: MIIM3wYJKoZIhvcNAQcCoIIM0DCCDMwCAQExDzANBglghkgBZQMEAgEFADALBgkq
:: hkiG9w0BBwGgggpQMIIEojCCAoqgAwIBAgIUdCEoYlyzaebGy0C7ysV6LDXAL3ww
:: DQYJKoZIhvcNAQELBQAwazELMAkGA1UEBhMCVUExFjAUBgNVBAoMDVJFQU5FIE5l
:: dHdvcmsxHDAaBgNVBAsME1JFQU5FIFRydXN0IE5ldHdvcmsxJjAkBgNVBAMMHVJF
:: QU5FIEVjb3N5c3RlbSBUcnVzdCBSb290IENBMB4XDTI2MTAyNDExNDkxNVoXDTMx
:: MTAyMzExNTQxNVowdDELMAkGA1UEBhMCVUExFjAUBgNVBAoMDVJFQU5FIE5ldHdv
:: cmsxJTAjBgNVBAsMHFJFQU5FIENvZGUgU2lnbmluZyBBdXRob3JpdHkxJjAkBgNV
:: BAMMHVJFQU5FIE9mZmljaWFsIFJlbGVhc2UgU2lnbmVyMIIBIjANBgkqhkiG9w0B
:: AQEFAAOCAQ8AMIIBCgKCAQEAvMnp8ULgyWh3qQP1YdiECvHPR+f9sZ3rxTMlj2UF
:: Brx84LObTEkl7o4A/6S8ufvJtqJk4kRvYJXEWb6wySf9vKq+U7gVcJWoMOKeoHRm
:: gzNRikenOJ5J+xTixW7hwHP9i02+39LQwB+/ISurwU6EYhZ5xugYgKdNjL4bXysP
:: X8JSThcp/S+tlHKnhIarh59Fz48dxw4AiaYnwALXyGZ2ZumyU86H9vzs4w0ODW6X
:: 5nYOoglpMb2Ae+s1t8lQWxAU4R/Soku8V9Z5Si6IPjZ0BzHNbH/uMilAFxPk2nHi
:: aqPO9lbTb9ckUd+WYuUuBYiPgXUKSkVQ3BZcpDG6Cf7AAQIDAQABozUwMzAOBgNV
:: HQ8BAf8EBAMCB4AwEwYDVR0lBAwwCgYIKwYBBQUHAwMwDAYDVR0TAQH/BAIwADAN
:: BgkqhkiG9w0BAQsFAAOCAgEAxYfvnbBBR7UGAqn9uIBTkZVYj/riLKxhGwf9xovJ
:: SSOaoR/3UScHy22Ih5C3nnWgV8+0b3S2Qjti+q+T2PZT+CjZPILhLp+7TT7xk5Vg
:: A0MMr5EuFMaM0AYsUlZBY+vrTKWN1x+fJxSW6qtDv1r8kAyXx7g6rHSNFpWh+4T1
:: /oj5/OtAxueRrbPR5mEtl03Blyv0OTnagSsKzBuGw3K/tcVs+P21PADD8aNROlps
:: VAWevzUMwbW02s9L8tyDXOUkHc3ry/DERB5KmNbgTm/Yua+IlUVvbWpCRVJ8ZMOx
:: iLSoOHdmXOTBalw7E1zx/vv7T1nBbzIYTaLHAojcXdOZ8WG7XzCuzoBvw2gbqd8a
:: kQYh0yjUt4FkSLH6PvJxC7V3O6yzMp6zZgE41SEST0Dn517FivRECgpd6QPa8fpv
:: lfj4HGpoBQ+5svnBhmx98yaXutETQdmPcMrFSvmuTbcm8KAcHfCQYUSjtkIP3WWE
:: p82NsD6aG/FR+cFF/OADr+g3KnBGckZaGG/GSuN9qC/n4ZO/tJsyhGDMrZf0oo4u
:: QjTTnQTcFHbWo1FXdpITAH0wXgX0eRdI6p4jMJPfTd3gNaTwiZs/LCO8j6LRADxA
:: D7eU8OsiELqK3mZ7RtjoPEq/ZjQd/Xmc6q53MnCIj3ECNRF7r+cVKQOnHmmqXZ+B
:: UcEwggWmMIIDjqADAgECAhRUZ/FS0x2MVxcglF8sFtWvR3RHxDANBgkqhkiG9w0B
:: AQsFADBrMQswCQYDVQQGEwJVQTEWMBQGA1UECgwNUkVBTkUgTmV0d29yazEcMBoG
:: A1UECwwTUkVBTkUgVHJ1c3QgTmV0d29yazEmMCQGA1UEAwwdUkVBTkUgRWNvc3lz
:: dGVtIFRydXN0IFJvb3QgQ0EwHhcNMjYxMDE3MDgyOTU1WhcNMzYxMDE0MDgzNDU1
:: WjBrMQswCQYDVQQGEwJVQTEWMBQGA1UECgwNUkVBTkUgTmV0d29yazEcMBoGA1UE
:: CwwTUkVBTkUgVHJ1c3QgTmV0d29yazEmMCQGA1UEAwwdUkVBTkUgRWNvc3lzdGVt
:: IFRydXN0IFJvb3QgQ0EwggIiMA0GCSqGSIb3DQEBAQUAA4ICDwAwggIKAoICAQDP
:: 24QM6wdsBj2pD8paMf04X8EHNL2NUIN0Ccanv8gdsuyywlc12hIjJq4LQ8g6rUuK
:: gKTDluRrpjTA0vwrz0KhnyqYTf42V+lybrnZHWnBzr13HZfeYnuoEAhB9lMWBpaQ
:: DcnOQLi42/BVB0nsGDDuDbtvBRDZfLofpe/N/F9WbiL8hMtAsr4uDUNBc2Cau3Vj
:: v9U8cIqtu+O3MC5opEvt4qM1PMYklXdDm+Sr1nW5nfL8i9ct2/0IXoKWGC5eVd1x
:: SHyZqAogzvqDdmIFx+L5tJkrFXR5Jvq+Dn/te2qgYs52J9Eu07o5yO59c6ZKSYsN
:: wubXkff6oP4Wohe1YvuQ5fBMaeE0vqu7dUSsjqReGRfPO7kpAidwe4Ornsud7BIs
:: /PlTc57heTwHvfvY8XR/RDx7i9WxbmkvH8WaiJ6Hf5oHZVEeiKLG/UEymIDKa/J2
:: BggUsOADEvOhV8NOViMeFcugL/BcKo9ekBb1NAdSx5Czl7wEFOL7mBNDWjSkUzW7
:: uZtBXW8eTUMJqKNXgcv3Nomz6g5HNqVVs8NocnmUCbWdSgmSQEMuSv5dp/epDivp
:: gaYjxwz70C6clcBUuWPbyAwwECxcBh3JFojc1QutBHnxS0EPIa/e7n060GXQ4sGe
:: ao/QkkLoSDaTBEYhMCvx9nn3I8Oo3LLS3KRaEsekbwIDAQABo0IwQDAPBgNVHRMB
:: Af8EBTADAQH/MA4GA1UdDwEB/wQEAwIBhjAdBgNVHQ4EFgQUEgAewy37m2q25xCo
:: VTaWf4aFfoIwDQYJKoZIhvcNAQELBQADggIBABh74xrsKI/Np+bzb07aK92ZGKeS
:: jQXKkeTdJo4EszlrjTr0qFW6L7yK7tWBO+eJcj1yFckg+gciahBYOBKRGv0nWPcu
:: cwMOwo/MUSd9aoe2DkV75LKkRfVCk6NvlqQKW9EOkEinsBhx3NRJtBcurJfXb1Xn
:: wJT1KSXR/kOn5IsLkYiM43agK7JtQ443dHEac9YDedg5SGRAap0njPimHwvIXOEk
:: XPRncHUatQjlLNJRbjl4GIYvPO7vV7QjbO3+Kg+XGS/j4pox83a6U3cS/mEvT0Cc
:: LTLCYLVJNwNu3erRlSBXGWRjHn0TwautQ73TCIP7Hde5V46Y1XPw25A0dNo+SjRy
:: 87iUqVNoh0daFpBt2dSw4NebtMgGJUAAYtyLOFljj63ewDztVNb5d+Wvk+p+Y7y1
:: TZLfIA5vHIIcbBaW8mUVDTcGFEB4gRmz7snsQlBN5QeBwkIRBVN1f9+vIUNZiIwy
:: R3THBvsjnQvVVkDGWafjpRqNMSV9wzhO9kQQj2mavssPSUPMja5gcfdwsuMe9bdS
:: /5dvqF3NdVWQv15HXBFUzWrbNsvj9KiQJJtG/7DiWJ2d237N35zSwFBPdAldJOVY
:: A8WUOnYnuETqX/Kdszd5T15t+rUgoos/dS8Beyms+fU8jS37pgDMPXELz9Dnuikl
:: 2Dg6QIIRMUW3d6ktMYICUzCCAk8CAQEwgYMwazELMAkGA1UEBhMCVUExFjAUBgNV
:: BAoMDVJFQU5FIE5ldHdvcmsxHDAaBgNVBAsME1JFQU5FIFRydXN0IE5ldHdvcmsx
:: JjAkBgNVBAMMHVJFQU5FIEVjb3N5c3RlbSBUcnVzdCBSb290IENBAhR0IShiXLNp
:: 5sbLQLvKxXosNcAvfDANBglghkgBZQMEAgEFAKCBoTAYBgkqhkiG9w0BCQMxCwYJ
:: KoZIhvcNAQcBMBwGCSqGSIb3DQEJBTEPFw0yNjEyMzExMTI2NTZaMC8GCSqGSIb3
:: DQEJBDEiBCAdXZ0sdsq8Sb6zMAARqBBP8vdwwhtH0vZ53SjrF68GKDA2BgkqhkiG
:: 9w0BCQ8xKTAnMAsGCWCGSAFlAwQBKjALBglghkgBZQMEARYwCwYJYIZIAWUDBAEC
:: MA0GCSqGSIb3DQEBAQUABIIBAJZqnmWbR0zmbsQvkkvdIyFX2ZUx3RxgAwM38MgH
:: iJFqbw71o7UQHJSRyK0eun08sow2+tD6ob9HFG8QUTZPZRwSUTcBv5mw1Zi+zSIZ
:: KkX71XN/u3q6HCI65vqCzQirXcLHSovCUCYJqDITNBdt//GSaMRCstZh+gBUyeYk
:: rR0RPwQdo73P+slLJ52PGWdkLytUkUZR1GQrwxn9YxRu/e4A336hymclQyeoBOLu
:: D3U4644jebAwVXQVv+I7ffOpqMm253KgO22MBDQJbfZueYhezSe/cEAe21xQwpwE
:: SpW7ryE4xyE6PHW3nAN74M2hSupw3MIBlxyCNVFbawdRpcs=
:: SIG # End signature block
