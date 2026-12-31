<#
.SYNOPSIS
    REANE Trust Integrity & Anti-Tamper Gate v2.0
    Verifies Authenticode / PKCS#7 signature, offers Root CA installation if missing,
    and enforces SHA-256 parity against pinned release hash & live REANE Trust Registry.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$TargetPath,
    [Parameter(Mandatory=$true)][string]$ArtifactId,
    [Parameter(Mandatory=$true)][string]$ExpectedSha256,
    [Parameter(Mandatory=$true)][string]$AppSlug,
    [ValidateSet("Authenticode","BatchCms")][string]$FileMode = "Authenticode",
    [switch]$OfflineOnly,
    [switch]$NonInteractive
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$SignerThumb = '42AE337126B66622E972AB9C1821848B9A90219A'
$RootThumb   = '11E7E4087D771BE3FF4582C8E8045680A966ABDB'
$ReleaseUrl  = "https://trust.reane.com.ua/releases.html?app=$AppSlug"

function Show-TamperBlock([string]$Title, [string]$Reason, [string]$ActualSha = '') {
    Write-Host ""
    Write-Host "======================================================================" -ForegroundColor Red
    Write-Host "  [!] $Title" -ForegroundColor Red
    Write-Host "======================================================================" -ForegroundColor Red
    Write-Host "  Файл:        $(Split-Path -Leaf $TargetPath)" -ForegroundColor Yellow
    Write-Host "  Релиз:       $ArtifactId" -ForegroundColor Yellow
    Write-Host "  Причина:     $Reason" -ForegroundColor White
    if ($ExpectedSha256) {
        Write-Host "  Оригинал:    $($ExpectedSha256.ToLowerInvariant())" -ForegroundColor Cyan
    }
    if ($ActualSha) {
        Write-Host "  Фактический: $($ActualSha.ToLowerInvariant())" -ForegroundColor Magenta
    }
    Write-Host ""
    Write-Host "  Возможные причины:" -ForegroundColor Gray
    Write-Host "   1. Открытый исходный код (MIT) был изменён или доработан вручную," -ForegroundColor Gray
    Write-Host "      поэтому его хеш и цифровая подпись больше не совпадают с релизом." -ForegroundColor Gray
    Write-Host "   2. Файл повреждён при загрузке или подменён третьим лицом." -ForegroundColor Gray
    Write-Host ""
    Write-Host "  Запуск ЗАБЛОКИРОВАН защитой REANE Trust Integrity Guard." -ForegroundColor Red
    Write-Host "  Скачать оригинальный подписанный релиз: $ReleaseUrl" -ForegroundColor Cyan
    Write-Host "======================================================================" -ForegroundColor Red
    Write-Host ""
    exit 99
}

function Test-ReaneRootInstalled {
    $found = $false
    foreach ($storePath in @('Cert:\LocalMachine\Root', 'Cert:\CurrentUser\Root')) {
        try {
            if (Get-ChildItem -Path $storePath -ErrorAction SilentlyContinue | Where-Object { $_.Thumbprint -eq $RootThumb }) {
                $found = $true
                break
            }
        } catch {}
    }
    return $found
}

function Offer-InstallReaneRoot([string]$ScriptDir) {
    Write-Host ""
    Write-Host "----------------------------------------------------------------------" -ForegroundColor Yellow
    Write-Host "  [!] Цифровая подпись REANE Official Release Signer ПОДТВЕРЖДЕНА," -ForegroundColor Yellow
    Write-Host "      но на этом ПК ещё не установлен корневой сертификат:" -ForegroundColor Yellow
    Write-Host "      REANE Ecosystem Trust Root CA ($RootThumb)" -ForegroundColor Cyan
    Write-Host "----------------------------------------------------------------------" -ForegroundColor Yellow
    if ($NonInteractive) { return }
    $ans = ''
    try { $ans = Read-Host "  Установить сертификат REANE Root CA для проверки подписи? [Y/n] (Enter = Да)" } catch { return }
    if (-not [string]::IsNullOrWhiteSpace($ans) -and $ans.Trim() -notmatch '^(y|yes|д|да|т|так)$') {
        Write-Host "  [i] Установка сертификата пропущена пользователем." -ForegroundColor DarkYellow
        return
    }
    $cerPath = Join-Path $ScriptDir 'REANE-Root-CA.cer'
    if (-not (Test-Path -LiteralPath $cerPath) -and (-not $OfflineOnly)) {
        try {
            $tmpCer = Join-Path $env:TEMP 'REANE-Root-CA.cer'
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
            Invoke-WebRequest -Uri 'https://trust.reane.com.ua/install/reane-root-ca.der' -OutFile $tmpCer -UseBasicParsing -TimeoutSec 5
            $cerPath = $tmpCer
        } catch {}
    }
    if (-not (Test-Path -LiteralPath $cerPath)) {
        Write-Host "  [!] Файл REANE-Root-CA.cer не найден. Установите его вручную: https://trust.reane.com.ua/install/" -ForegroundColor Yellow
        return
    }
    try {
        $certObj = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($cerPath)
        if ($certObj.Thumbprint.ToUpperInvariant() -ne $RootThumb) {
            Show-TamperBlock "ПОДМЕНА СЕРТИФИКАТА ROOT CA!" "Отпечаток REANE-Root-CA.cer ($($certObj.Thumbprint)) не совпадает с официальным ($RootThumb)."
        }
        & certutil.exe -user -f -addstore Root $cerPath | Out-Null
        if (Test-ReaneRootInstalled) {
            Write-Host "  [OK] Корневой сертификат REANE Ecosystem Trust Root CA успешно установлен!" -ForegroundColor Green
        }
    } catch {
        Write-Host "  [!] Не удалось установить сертификат автоматически: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

if (-not (Test-Path -LiteralPath $TargetPath)) {
    Show-TamperBlock "ФАЙЛ РЕЛИЗА НЕ НАЙДЕН!" "Не найден файл: $TargetPath"
}

$ScriptDir = Split-Path -Parent $TargetPath
$ActualSha = (Get-FileHash -LiteralPath $TargetPath -Algorithm SHA256).Hash.ToLowerInvariant()

# 1. Verify cryptographic signature presence & integrity
if ($FileMode -eq 'Authenticode') {
    $sig = Get-AuthenticodeSignature -LiteralPath $TargetPath
    if ($sig.Status -eq 'NotSigned') {
        Show-TamperBlock "ОТСУТСТВУЕТ ЦИФРОВАЯ ПОДПИСЬ!" "Файл не подписан REANE Official Release Signer (Status: NotSigned)." $ActualSha
    }
    if ($sig.Status -eq 'HashMismatch') {
        Show-TamperBlock "ОБНАРУЖЕНА МОДИФИКАЦИЯ ФАЙЛА (HashMismatch)!" "Цифровая подпись Authenticode НАРУШЕНА — содержимое файла было изменено после подписания." $ActualSha
    }
    if ($null -eq $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint.ToUpperInvariant() -ne $SignerThumb) {
        $gotThumb = if ($null -ne $sig.SignerCertificate) { $sig.SignerCertificate.Thumbprint } else { 'NONE' }
        Show-TamperBlock "НЕДОВЕРЕННАЯ ЦИФРОВАЯ ПОДПИСЬ!" "Подпись принадлежит стороннему сертификату ($gotThumb), а не REANE Official Release Signer." $ActualSha
    }
    if (($sig.Status -ne 'Valid') -or (-not (Test-ReaneRootInstalled))) {
        Offer-InstallReaneRoot $ScriptDir
        $sig2 = Get-AuthenticodeSignature -LiteralPath $TargetPath
        if ($sig2.Status -eq 'HashMismatch') {
            Show-TamperBlock "ОБНАРУЖЕНА МОДИФИКАЦИЯ ФАЙЛА!" "После установки сертификата проверка Authenticode показала HashMismatch." $ActualSha
        }
    }
} else {
    # BatchCms verification (:: SIG # Begin signature block)
    $rawTxt = [System.IO.File]::ReadAllText($TargetPath, [System.Text.Encoding]::UTF8)
    $m = [regex]::Match($rawTxt, '(?ms)^:: SIG # Begin signature block\r?\n((?::: [^\r\n]*\r?\n)+):: SIG # End signature block\s*$')
    if (-not $m.Success) {
        Show-TamperBlock "ОТСУТСТВУЕТ ЦИФРОВАЯ ПОДПИСЬ PKCS#7!" "В файле .bat отсутствует блок цифровой подписи REANE Trust (:: SIG #)." $ActualSha
    }
    try {
        Add-Type -AssemblyName System.Security -ErrorAction Stop
        $cleanBody = [regex]::Replace($rawTxt, '(?ims)^:: SIG # Begin signature block[\s\S]*?^:: SIG # End signature block\r?\n?', '').TrimEnd("`r","`n") + "`r`n"
        $b64 = ($m.Groups[1].Value -split "`r?`n" | ForEach-Object { ($_ -replace '^::\s*','').Trim() }) -join ''
        $der = [Convert]::FromBase64String($b64)
        $contentInfo = New-Object System.Security.Cryptography.Pkcs.ContentInfo(,[System.Text.Encoding]::UTF8.GetBytes($cleanBody))
        $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms($contentInfo, $true)
        $cms.Decode($der)
        $cms.CheckSignature($true)
        $signerCert = $cms.SignerInfos[0].Certificate
        if ($null -eq $signerCert -or $signerCert.Thumbprint.ToUpperInvariant() -ne $SignerThumb) {
            Show-TamperBlock "НЕДОВЕРЕННАЯ ПОДПИСЬ PKCS#7!" "Сертификат подписанта не является REANE Official Release Signer." $ActualSha
        }
    } catch {
        Show-TamperBlock "ОБНАРУЖЕНА МОДИФИКАЦИЯ ФАЙЛА (.BAT)!" "Криптографическая проверка подписи PKCS#7 провалена — файл был изменён ($($_.Exception.Message))." $ActualSha
    }
    if (-not (Test-ReaneRootInstalled)) {
        Offer-InstallReaneRoot $ScriptDir
    }
}

# 2. Check exact pinned SHA-256 against official release
if ($ExpectedSha256 -and ($ActualSha -ne $ExpectedSha256.Trim().ToLowerInvariant())) {
    Show-TamperBlock "ФАЙЛ МОДИФИЦИРОВАН (НЕСОВПАДЕНИЕ SHA-256)!" "Контрольная сумма SHA-256 не совпадает с официальным релизом REANE Trust." $ActualSha
}

# 3. Live check against REANE Trust Registry (if online, 3s timeout)
if (-not $OfflineOnly) {
    try {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
        $uri = "https://trust.reane.com.ua/api/verification/ecosystem/software/verify?sha256=$ActualSha&artifact_id=$ArtifactId"
        $resp = Invoke-RestMethod -Uri $uri -Method Get -TimeoutSec 3 -ErrorAction Stop
        $hasStatus = $null -ne $resp.PSObject.Properties['status']
        $hasVer    = $null -ne $resp.PSObject.Properties['verified']
        if ($hasStatus -and ($resp.status -eq 'REVOKED')) {
            Show-TamperBlock "РЕЛИЗ ОТОЗВАН (REVOKED)!" "Этот релиз был отозван службой безопасности REANE Trust Network." $ActualSha
        }
        if ($hasVer -and (-not [bool]$resp.verified)) {
            Show-TamperBlock "ХЕШ НЕ СООТВЕТСТВУЕТ РЕЕСТРУ REANE TRUST!" "Сервер REANE Trust сообщил, что данный файл не соответствует официальному релизу ($($resp.status))." $ActualSha
        }
    } catch {
        # Offline fallback: cryptographic Authenticode + pinned SHA-256 already succeeded above
    }
}

Write-Host "  [OK] Подпись REANE Trust и хеш SHA-256 подтверждены ($ArtifactId)." -ForegroundColor Green
exit 0

# SIG # Begin signature block
# MIIZ1wYJKoZIhvcNAQcCoIIZyDCCGcQCAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCCRt9a/uK6f4Iiq
# /m8GLGFWhVYzUTvEdnCTaUjiiyyK8KCCClAwggSiMIICiqADAgECAhR0IShiXLNp
# 5sbLQLvKxXosNcAvfDANBgkqhkiG9w0BAQsFADBrMQswCQYDVQQGEwJVQTEWMBQG
# A1UECgwNUkVBTkUgTmV0d29yazEcMBoGA1UECwwTUkVBTkUgVHJ1c3QgTmV0d29y
# azEmMCQGA1UEAwwdUkVBTkUgRWNvc3lzdGVtIFRydXN0IFJvb3QgQ0EwHhcNMjYx
# MDI0MTE0OTE1WhcNMzExMDIzMTE1NDE1WjB0MQswCQYDVQQGEwJVQTEWMBQGA1UE
# CgwNUkVBTkUgTmV0d29yazElMCMGA1UECwwcUkVBTkUgQ29kZSBTaWduaW5nIEF1
# dGhvcml0eTEmMCQGA1UEAwwdUkVBTkUgT2ZmaWNpYWwgUmVsZWFzZSBTaWduZXIw
# ggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIBAQC8yenxQuDJaHepA/Vh2IQK
# 8c9H5/2xnevFMyWPZQUGvHzgs5tMSSXujgD/pLy5+8m2omTiRG9glcRZvrDJJ/28
# qr5TuBVwlagw4p6gdGaDM1GKR6c4nkn7FOLFbuHAc/2LTb7f0tDAH78hK6vBToRi
# FnnG6BiAp02MvhtfKw9fwlJOFyn9L62UcqeEhquHn0XPjx3HDgCJpifAAtfIZnZm
# 6bJTzof2/OzjDQ4Nbpfmdg6iCWkxvYB76zW3yVBbEBThH9KiS7xX1nlKLog+NnQH
# Mc1sf+4yKUAXE+TaceJqo872VtNv1yRR35Zi5S4FiI+BdQpKRVDcFlykMboJ/sAB
# AgMBAAGjNTAzMA4GA1UdDwEB/wQEAwIHgDATBgNVHSUEDDAKBggrBgEFBQcDAzAM
# BgNVHRMBAf8EAjAAMA0GCSqGSIb3DQEBCwUAA4ICAQDFh++dsEFHtQYCqf24gFOR
# lViP+uIsrGEbB/3Gi8lJI5qhH/dRJwfLbYiHkLeedaBXz7RvdLZCO2L6r5PY9lP4
# KNk8guEun7tNPvGTlWADQwyvkS4UxozQBixSVkFj6+tMpY3XH58nFJbqq0O/WvyQ
# DJfHuDqsdI0WlaH7hPX+iPn860DG55Gts9HmYS2XTcGXK/Q5OdqBKwrMG4bDcr+1
# xWz4/bU8AMPxo1E6WmxUBZ6/NQzBtbTaz0vy3INc5SQdzevL8MREHkqY1uBOb9i5
# r4iVRW9takJFUnxkw7GItKg4d2Zc5MFqXDsTXPH++/tPWcFvMhhNoscCiNxd05nx
# YbtfMK7OgG/DaBup3xqRBiHTKNS3gWRIsfo+8nELtXc7rLMynrNmATjVIRJPQOfn
# XsWK9EQKCl3pA9rx+m+V+PgcamgFD7my+cGGbH3zJpe60RNB2Y9wysVK+a5Ntybw
# oBwd8JBhRKO2Qg/dZYSnzY2wPpob8VH5wUX84AOv6DcqcEZyRloYb8ZK432oL+fh
# k7+0mzKEYMytl/Siji5CNNOdBNwUdtajUVd2khMAfTBeBfR5F0jqniMwk99N3eA1
# pPCJmz8sI7yPotEAPEAPt5Tw6yIQuoreZntG2Og8Sr9mNB39eZzqrncycIiPcQI1
# EXuv5xUpA6ceaapdn4FRwTCCBaYwggOOoAMCAQICFFRn8VLTHYxXFyCUXywW1a9H
# dEfEMA0GCSqGSIb3DQEBCwUAMGsxCzAJBgNVBAYTAlVBMRYwFAYDVQQKDA1SRUFO
# RSBOZXR3b3JrMRwwGgYDVQQLDBNSRUFORSBUcnVzdCBOZXR3b3JrMSYwJAYDVQQD
# DB1SRUFORSBFY29zeXN0ZW0gVHJ1c3QgUm9vdCBDQTAeFw0yNjEwMTcwODI5NTVa
# Fw0zNjEwMTQwODM0NTVaMGsxCzAJBgNVBAYTAlVBMRYwFAYDVQQKDA1SRUFORSBO
# ZXR3b3JrMRwwGgYDVQQLDBNSRUFORSBUcnVzdCBOZXR3b3JrMSYwJAYDVQQDDB1S
# RUFORSBFY29zeXN0ZW0gVHJ1c3QgUm9vdCBDQTCCAiIwDQYJKoZIhvcNAQEBBQAD
# ggIPADCCAgoCggIBAM/bhAzrB2wGPakPylox/ThfwQc0vY1Qg3QJxqe/yB2y7LLC
# VzXaEiMmrgtDyDqtS4qApMOW5GumNMDS/CvPQqGfKphN/jZX6XJuudkdacHOvXcd
# l95ie6gQCEH2UxYGlpANyc5AuLjb8FUHSewYMO4Nu28FENl8uh+l7838X1ZuIvyE
# y0Cyvi4NQ0FzYJq7dWO/1Txwiq2747cwLmikS+3iozU8xiSVd0Ob5KvWdbmd8vyL
# 1y3b/QhegpYYLl5V3XFIfJmoCiDO+oN2YgXH4vm0mSsVdHkm+r4Of+17aqBiznYn
# 0S7TujnI7n1zpkpJiw3C5teR9/qg/haiF7Vi+5Dl8Exp4TS+q7t1RKyOpF4ZF887
# uSkCJ3B7g6uey53sEiz8+VNznuF5PAe9+9jxdH9EPHuL1bFuaS8fxZqInod/mgdl
# UR6Iosb9QTKYgMpr8nYGCBSw4AMS86FXw05WIx4Vy6Av8Fwqj16QFvU0B1LHkLOX
# vAQU4vuYE0NaNKRTNbu5m0Fdbx5NQwmoo1eBy/c2ibPqDkc2pVWzw2hyeZQJtZ1K
# CZJAQy5K/l2n96kOK+mBpiPHDPvQLpyVwFS5Y9vIDDAQLFwGHckWiNzVC60EefFL
# QQ8hr97ufTrQZdDiwZ5qj9CSQuhINpMERiEwK/H2efcjw6jcstLcpFoSx6RvAgMB
# AAGjQjBAMA8GA1UdEwEB/wQFMAMBAf8wDgYDVR0PAQH/BAQDAgGGMB0GA1UdDgQW
# BBQSAB7DLfubarbnEKhVNpZ/hoV+gjANBgkqhkiG9w0BAQsFAAOCAgEAGHvjGuwo
# j82n5vNvTtor3ZkYp5KNBcqR5N0mjgSzOWuNOvSoVbovvIru1YE754lyPXIVySD6
# ByJqEFg4EpEa/SdY9y5zAw7Cj8xRJ31qh7YORXvksqRF9UKTo2+WpApb0Q6QSKew
# GHHc1Em0Fy6sl9dvVefAlPUpJdH+Q6fkiwuRiIzjdqArsm1Djjd0cRpz1gN52DlI
# ZEBqnSeM+KYfC8hc4SRc9GdwdRq1COUs0lFuOXgYhi887u9XtCNs7f4qD5cZL+Pi
# mjHzdrpTdxL+YS9PQJwtMsJgtUk3A27d6tGVIFcZZGMefRPBq61DvdMIg/sd17lX
# jpjVc/DbkDR02j5KNHLzuJSpU2iHR1oWkG3Z1LDg15u0yAYlQABi3Is4WWOPrd7A
# PO1U1vl35a+T6n5jvLVNkt8gDm8cghxsFpbyZRUNNwYUQHiBGbPuyexCUE3lB4HC
# QhEFU3V/368hQ1mIjDJHdMcG+yOdC9VWQMZZp+OlGo0xJX3DOE72RBCPaZq+yw9J
# Q8yNrmBx93Cy4x71t1L/l2+oXc11VZC/XkdcEVTNats2y+P0qJAkm0b/sOJYnZ3b
# fs3fnNLAUE90CV0k5VgDxZQ6die4ROpf8p2zN3lPXm36tSCiiz91LwF7Kaz59TyN
# LfumAMw9cQvP0Oe6KSXYODpAghExRbd3qS0xgg7dMIIO2QIBATCBgzBrMQswCQYD
# VQQGEwJVQTEWMBQGA1UECgwNUkVBTkUgTmV0d29yazEcMBoGA1UECwwTUkVBTkUg
# VHJ1c3QgTmV0d29yazEmMCQGA1UEAwwdUkVBTkUgRWNvc3lzdGVtIFRydXN0IFJv
# b3QgQ0ECFHQhKGJcs2nmxstAu8rFeiw1wC98MA0GCWCGSAFlAwQCAQUAoIIBATAZ
# BgkqhkiG9w0BCQMxDAYKKwYBBAGCNwIBBDAcBgorBgEEAYI3AgELMQ4wDAYKKwYB
# BAGCNwIBFTAvBgkqhkiG9w0BCQQxIgQgeOT9XcvACI+76GM9iO/kshyI9jgDYa+u
# uPLnc8CRRwMwgZQGCisGAQQBgjcCAQwxgYUwgYKgVIBSAFIARQBBAE4ARQAgAFQA
# cgB1AHMAdAAgAEkAbgB0AGUAZwByAGkAdAB5ACAAJgAgAEEAbgB0AGkALQBUAGEA
# bQBwAGUAcgAgAEcAdQBhAHIAZKEqgChodHRwczovL3RydXN0LnJlYW5lLmNvbS51
# YS9yZWxlYXNlcy5odG1sMA0GCSqGSIb3DQEBAQUABIIBAGf0vH0TJiLqSm5HWyLS
# 9yvfx2LOEIHYmb0afsDIDopWBCwf5HVCdZ/UlGdt6Gmf737WxXV7bVjllJW0DVPR
# +XtxBmUI8ACp52d6mP6A4vo3jnD2SdJxpQMa1ev1HFvSjToi/G8vfeAUYWbgP9e6
# BEIbWZD/Qlj2z2V3JbuUDbaChyLPO+v2TSCKGRJ1n6rGjtzSoYf2avVXdrQrjBwL
# Tm8l6gmglKk9LTN7PmE7gRGiaunOOm/8BTbe0z1VxF6Bvqj50HWX/3LgiI+BgQCF
# ePV6f7XyeiUPuf2D861UgHbP0vE+dlmv0Z0K4v8WyyKmlSW7ystrPFyT8+6ZhFqu
# x62hggwlMIIMIQYKKwYBBAGCNwMDATGCDBEwggwNBgkqhkiG9w0BBwKgggv+MIIL
# +gIBAzEPMA0GCWCGSAFlAwQCAQUAMHAGCyqGSIb3DQEJEAEEoGEEXzBdAgEBBgor
# BgEEAYPUXwEBMDEwDQYJYIZIAWUDBAIBBQAEIBAagNOLgAWDeZhRjDjANmkuMOg4
# pKRtmjG7t2sqNLuKAgggdakYtmweeRgPMjAyNjEyMzExMTI2NTZaoIIJ0jCCBCQw
# ggIMoAMCAQICFHrPrnNwjhVn24CmZhP8nlVaxvaQMA0GCSqGSIb3DQEBCwUAMGsx
# CzAJBgNVBAYTAlVBMRYwFAYDVQQKDA1SRUFORSBOZXR3b3JrMRwwGgYDVQQLDBNS
# RUFORSBUcnVzdCBOZXR3b3JrMSYwJAYDVQQDDB1SRUFORSBFY29zeXN0ZW0gVHJ1
# c3QgUm9vdCBDQTAeFw0yNjEyMDYxOTE0MThaFw0zMTEyMDUxOTE5MThaMH4xCzAJ
# BgNVBAYTAlVBMRwwGgYDVQQKDBNSRUFORSBUcnVzdCBOZXR3b3JrMSkwJwYDVQQL
# DCBSRkMgMzE2MSBUaW1lLVN0YW1waW5nIEF1dGhvcml0eTEmMCQGA1UEAwwdUkVB
# TkUgRWNvc3lzdGVtIFF1YWxpZmllZCBUU0EwWTATBgcqhkjOPQIBBggqhkjOPQMB
# BwNCAAQ2YNBm2CXIw6SOpT7bTeL1XNWRCqLQBsQ/xDz0UtMux5cA8ptubSWiGiqf
# e1vEM6viM81OQYsFPBmH528pOKV+o3gwdjAMBgNVHRMBAf8EAjAAMA4GA1UdDwEB
# /wQEAwIGwDAWBgNVHSUBAf8EDDAKBggrBgEFBQcDCDAdBgNVHQ4EFgQU/oKS+kIg
# trDXIASujmpBXdlplwMwHwYDVR0jBBgwFoAUEgAewy37m2q25xCoVTaWf4aFfoIw
# DQYJKoZIhvcNAQELBQADggIBAATA6xdold6bdjNOPtOHyUFpn0WmbB9yYCApHdiz
# 9sxf3Ef5A5X2ewwe0I3eokoKrD6ixvwJcZhYEZsgjU9BGbW0pRYr2nU9rel81F8d
# bAkd19JLvUHw4WBadbkKtWk0vVGfN9kZn1YfnqQtV7MtDeTiWZ1aTAs+LScznotY
# 8hjPr2b9++EcRp+mLfk+BqdIlo6UmYqCAF72pUiJhJEE9dSE19wPSoWvrmQDJ5jL
# MNVrzG7rR1k1r3yzauslnaaBzH/sNcLxHwk99nfxZvxqHWf9wMbbxN0R6hfw8gn9
# 6HSEUGfGN0yY4yuZCN4zu49vdo4i48r4mNX5jxnRtI7p5L/ogR0sBI6XmRaZJTHT
# 1KJVu8wHwNl+u72jAFGE565Exn4zmFKQn8MtJQDEH7vb0Hv+TDqGrwINk2PzaI2+
# akMDIsRGLWEygnhOHA0ZKJIXxvuHksGETEvhGZ1/eV6vsgo5Nskbvntem9AmMVdX
# jqMLcgyDLwKjxWmpkoviS+Xw5dnF7bCJF0jpvZB4xibhOu1P+RzIGj81g3TyKRGR
# MnGe7GyVCjpZh45Yv4ZrrxY7l5aWNCEnvdltl3eQ1ePWLP15ne9t9uQNaeh5wCgl
# ALZUuRTUQcwAluPx/LmlJpnD3NFhM8eIfJwyz3y7xchgheUNGQ+q/YFNedxoAEXe
# s4K5MIIFpjCCA46gAwIBAgIUVGfxUtMdjFcXIJRfLBbVr0d0R8QwDQYJKoZIhvcN
# AQELBQAwazELMAkGA1UEBhMCVUExFjAUBgNVBAoMDVJFQU5FIE5ldHdvcmsxHDAa
# BgNVBAsME1JFQU5FIFRydXN0IE5ldHdvcmsxJjAkBgNVBAMMHVJFQU5FIEVjb3N5
# c3RlbSBUcnVzdCBSb290IENBMB4XDTI2MTAxNzA4Mjk1NVoXDTM2MTAxNDA4MzQ1
# NVowazELMAkGA1UEBhMCVUExFjAUBgNVBAoMDVJFQU5FIE5ldHdvcmsxHDAaBgNV
# BAsME1JFQU5FIFRydXN0IE5ldHdvcmsxJjAkBgNVBAMMHVJFQU5FIEVjb3N5c3Rl
# bSBUcnVzdCBSb290IENBMIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEA
# z9uEDOsHbAY9qQ/KWjH9OF/BBzS9jVCDdAnGp7/IHbLsssJXNdoSIyauC0PIOq1L
# ioCkw5bka6Y0wNL8K89CoZ8qmE3+Nlfpcm652R1pwc69dx2X3mJ7qBAIQfZTFgaW
# kA3JzkC4uNvwVQdJ7Bgw7g27bwUQ2Xy6H6XvzfxfVm4i/ITLQLK+Lg1DQXNgmrt1
# Y7/VPHCKrbvjtzAuaKRL7eKjNTzGJJV3Q5vkq9Z1uZ3y/IvXLdv9CF6ClhguXlXd
# cUh8magKIM76g3ZiBcfi+bSZKxV0eSb6vg5/7XtqoGLOdifRLtO6OcjufXOmSkmL
# DcLm15H3+qD+FqIXtWL7kOXwTGnhNL6ru3VErI6kXhkXzzu5KQIncHuDq57LnewS
# LPz5U3Oe4Xk8B7372PF0f0Q8e4vVsW5pLx/Fmoieh3+aB2VRHoiixv1BMpiAymvy
# dgYIFLDgAxLzoVfDTlYjHhXLoC/wXCqPXpAW9TQHUseQs5e8BBTi+5gTQ1o0pFM1
# u7mbQV1vHk1DCaijV4HL9zaJs+oORzalVbPDaHJ5lAm1nUoJkkBDLkr+Xaf3qQ4r
# 6YGmI8cM+9AunJXAVLlj28gMMBAsXAYdyRaI3NULrQR58UtBDyGv3u59OtBl0OLB
# nmqP0JJC6Eg2kwRGITAr8fZ59yPDqNyy0tykWhLHpG8CAwEAAaNCMEAwDwYDVR0T
# AQH/BAUwAwEB/zAOBgNVHQ8BAf8EBAMCAYYwHQYDVR0OBBYEFBIAHsMt+5tqtucQ
# qFU2ln+GhX6CMA0GCSqGSIb3DQEBCwUAA4ICAQAYe+Ma7CiPzafm829O2ivdmRin
# ko0FypHk3SaOBLM5a4069KhVui+8iu7VgTvniXI9chXJIPoHImoQWDgSkRr9J1j3
# LnMDDsKPzFEnfWqHtg5Fe+SypEX1QpOjb5akClvRDpBIp7AYcdzUSbQXLqyX129V
# 58CU9Skl0f5Dp+SLC5GIjON2oCuybUOON3RxGnPWA3nYOUhkQGqdJ4z4ph8LyFzh
# JFz0Z3B1GrUI5SzSUW45eBiGLzzu71e0I2zt/ioPlxkv4+KaMfN2ulN3Ev5hL09A
# nC0ywmC1STcDbt3q0ZUgVxlkYx59E8GrrUO90wiD+x3XuVeOmNVz8NuQNHTaPko0
# cvO4lKlTaIdHWhaQbdnUsODXm7TIBiVAAGLcizhZY4+t3sA87VTW+Xflr5PqfmO8
# tU2S3yAObxyCHGwWlvJlFQ03BhRAeIEZs+7J7EJQTeUHgcJCEQVTdX/fryFDWYiM
# Mkd0xwb7I50L1VZAxlmn46UajTElfcM4TvZEEI9pmr7LD0lDzI2uYHH3cLLjHvW3
# Uv+Xb6hdzXVVkL9eR1wRVM1q2zbL4/SokCSbRv+w4lidndt+zd+c0sBQT3QJXSTl
# WAPFlDp2J7hE6l/ynbM3eU9ebfq1IKKLP3UvAXsprPn1PI0t+6YAzD1xC8/Q57op
# Jdg4OkCCETFFt3epLTGCAZowggGWAgEBMIGDMGsxCzAJBgNVBAYTAlVBMRYwFAYD
# VQQKDA1SRUFORSBOZXR3b3JrMRwwGgYDVQQLDBNSRUFORSBUcnVzdCBOZXR3b3Jr
# MSYwJAYDVQQDDB1SRUFORSBFY29zeXN0ZW0gVHJ1c3QgUm9vdCBDQQIUes+uc3CO
# FWfbgKZmE/yeVVrG9pAwDQYJYIZIAWUDBAIBBQCggaYwGgYJKoZIhvcNAQkDMQ0G
# CyqGSIb3DQEJEAEEMB4GCSqGSIb3DQEJBTERGA8yMDI2MTIzMTExMjY1NlowLwYJ
# KoZIhvcNAQkEMSIEIK8tHmrhpdt2RKApnHQv9kYuBzh7FJxKfafYoocBhNuRMDcG
# CyqGSIb3DQEJEAIvMSgwJjAkMCIEIJ6OrCPETrnqA5zoXqfn73x/6p01nIkIHQI2
# 9xem7O1nMAoGCCqGSM49BAMCBEcwRQIhANd1rhThV6bLn2eYajlr8IldkxEJqoQC
# dRB8Ai5H/t0cAiB6YypxIwzQDwmIfssGvDvUTJrC/7jdviDDUVwTC6ej3g==
# SIG # End signature block
