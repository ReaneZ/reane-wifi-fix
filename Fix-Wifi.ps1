<#
.SYNOPSIS
    Диагностика, оптимизация и проверка Wi-Fi / сети Windows без изменения NetBird (wt0 / 100.76.255.254).
.DESCRIPTION
    Режимы работы:
      .\Fix-Wifi.ps1            - полная диагностика "ДО", применение исправлений (с UAC), проверка "ПОСЛЕ"
      .\Fix-Wifi.ps1 -CheckOnly - только диагностика и проверка (ничего не меняет, права админа не требуются)
      .\Fix-Wifi.ps1 -Rollback  - откат настроек Wi-Fi адаптера и питания к значениям по умолчанию
#>
[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [switch]$Rollback,
    [switch]$NoPause,
    [string]$TargetUserSid
)

#region REANE Trust Self-Verification & Anti-Tamper Guard
function Invoke-ReaneTrustSelfCheck {
    param([string]$ScriptFile)
    if ([string]::IsNullOrWhiteSpace($ScriptFile) -or (-not (Test-Path -LiteralPath $ScriptFile))) { return }
    $signerThumb = '42AE337126B66622E972AB9C1821848B9A90219A'
    $rootThumb   = '11E7E4087D771BE3FF4582C8E8045680A966ABDB'
    $aid         = 'VRF-SW-WF2026'
    $relUrl      = 'https://trust.reane.com.ua/releases.html?app=wifi-fix'
    $offlineOnly = $false
    $actualSha   = (Get-FileHash -LiteralPath $ScriptFile -Algorithm SHA256).Hash.ToLowerInvariant()

    function Fail-ReaneSelf([string]$hdr, [string]$why) {
        Write-Host ""
        Write-Host "======================================================================" -ForegroundColor Red
        Write-Host "  [!] $hdr" -ForegroundColor Red
        Write-Host "======================================================================" -ForegroundColor Red
        Write-Host "  Файл:        $(Split-Path -Leaf $ScriptFile) ($aid)" -ForegroundColor Yellow
        Write-Host "  Причина:     $why" -ForegroundColor White
        Write-Host "  SHA-256:     $actualSha" -ForegroundColor Magenta
        Write-Host "  Если вы изменили открытый исходный код (MIT), хеш и подпись сняты." -ForegroundColor Gray
        Write-Host "  Официальный подписанный оригинал: $relUrl" -ForegroundColor Cyan
        Write-Host "======================================================================" -ForegroundColor Red
        try { Read-Host "Нажмите Enter для выхода" } catch {}
        exit 99
    }

    $sig = Get-AuthenticodeSignature -LiteralPath $ScriptFile
    if ($sig.Status -eq 'NotSigned') {
        Fail-ReaneSelf 'ОТСУТСТВУЕТ ЦИФРОВАЯ ПОДПИСЬ REANE TRUST!' 'Скрипт не подписан (Status: NotSigned). Возможно, файл был изменён или сохранён без блока подписи.'
    }
    if ($sig.Status -eq 'HashMismatch') {
        Fail-ReaneSelf 'ОБНАРУЖЕНА МОДИФИКАЦИЯ СКРИПТА (HashMismatch)!' 'Цифровая подпись Authenticode НАРУШЕНА — содержимое файла изменено и не соответствует официальному релизу REANE Trust.'
    }
    if ($null -eq $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint.ToUpperInvariant() -ne $signerThumb) {
        Fail-ReaneSelf 'НЕДОВЕРЕННАЯ ПОДПИСЬ!' 'Цифровая подпись не принадлежит REANE Official Release Signer.'
    }

    $hasRoot = $false
    foreach ($sp in @('Cert:\LocalMachine\Root', 'Cert:\CurrentUser\Root')) {
        try {
            if (Get-ChildItem -Path $sp -ErrorAction SilentlyContinue | Where-Object { $_.Thumbprint -eq $rootThumb }) { $hasRoot = $true; break }
        } catch {}
    }
    if ((-not $hasRoot) -or ($sig.Status -ne 'Valid')) {
        Write-Host ""
        Write-Host "[!] Подпись REANE Official Release Signer подтверждена, но на ПК не установлен REANE Ecosystem Trust Root CA." -ForegroundColor Yellow
        $ans = ''
        try { $ans = Read-Host "Установить корневой сертификат REANE Root CA сейчас? [Y/n] (Enter = Да)" } catch {}
        if ([string]::IsNullOrWhiteSpace($ans) -or $ans.Trim() -match '^(y|yes|д|да|т|так)$') {
            $cer = Join-Path (Split-Path -Parent $ScriptFile) 'REANE-Root-CA.cer'
            if ((-not (Test-Path -LiteralPath $cer)) -and (-not $offlineOnly)) {
                try {
                    $cer = Join-Path $env:TEMP 'REANE-Root-CA.cer'
                    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
                    Invoke-WebRequest -Uri 'https://trust.reane.com.ua/install/reane-root-ca.der' -OutFile $cer -UseBasicParsing -TimeoutSec 5
                } catch {}
            }
            if (Test-Path -LiteralPath $cer) {
                try {
                    $co = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($cer)
                    if ($co.Thumbprint.ToUpperInvariant() -eq $rootThumb) {
                        & certutil.exe -user -f -addstore Root $cer | Out-Null
                    }
                } catch {}
            }
        }
    }

    if (-not $offlineOnly) {
        try {
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
            $res = Invoke-RestMethod -Uri ("https://trust.reane.com.ua/api/verification/ecosystem/software/verify?sha256=$actualSha&artifact_id=$aid") -Method Get -TimeoutSec 3 -ErrorAction Stop
            if (($null -ne $res.PSObject.Properties['status']) -and ($res.status -eq 'REVOKED')) {
                Fail-ReaneSelf 'РЕЛИЗ ОТОЗВАН (REVOKED)!' 'Данная версия отозвана службой безопасности REANE Trust.'
            }
            if (($null -ne $res.PSObject.Properties['verified']) -and (-not [bool]$res.verified)) {
                Fail-ReaneSelf 'ХЕШ НЕ СООТВЕТСТВУЕТ РЕЕСТРУ REANE TRUST!' 'Контрольная сумма файла не найдена среди официальных релизов (файл модифицирован).'
            }
        } catch {}
    }
}
Invoke-ReaneTrustSelfCheck -ScriptFile $PSCommandPath
#endregion


$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
chcp 65001 | Out-Null

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$CurrentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
if (-not $TargetUserSid) { $TargetUserSid = $CurrentSid }

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Section([string]$Title) {
    Write-Host ""
    Write-Host ("=" * 70) -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ("=" * 70) -ForegroundColor DarkCyan
}

function Write-Check([string]$Status, [string]$Label, [string]$Detail) {
    $color = switch ($Status) {
        'OK'   { 'Green' }
        'PASS' { 'Green' }
        'WARN' { 'Yellow' }
        'FIX'  { 'Yellow' }
        'FAIL' { 'Red' }
        default { 'White' }
    }
    Write-Host ("[{0,-4}] " -f $Status) -ForegroundColor $color -NoNewline
    Write-Host ("{0,-36} : " -f $Label) -NoNewline
    Write-Host $Detail -ForegroundColor Gray
}

function Get-InternetSettingsBasePath {
    if ($TargetUserSid -and $TargetUserSid -ne $CurrentSid) {
        $sidPath = "Registry::HKEY_USERS\$TargetUserSid\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
        if (Test-Path $sidPath) { return $sidPath }
    }
    return 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
}

function Refresh-WinInet {
    try {
        if (-not ('WinInetNative' -as [type])) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinInetNative {
    [DllImport("wininet.dll", SetLastError = true)]
    public static extern bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);
}
"@ -ErrorAction Stop
        }
        [void][WinInetNative]::InternetSetOption([IntPtr]::Zero, 39, [IntPtr]::Zero, 0)
        [void][WinInetNative]::InternetSetOption([IntPtr]::Zero, 37, [IntPtr]::Zero, 0)
    } catch {}
}

function Get-PrimaryWifiAdapter {
    $adapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
        ($_.InterfaceDescription -match 'Wireless|Wi-Fi|WLAN|802\.11|Centrino|Intel\(R\) Wi-Fi|AX2|AC 9' -or $_.Name -match 'Wi-Fi|WLAN|Беспровод') -and
        $_.InterfaceDescription -notmatch 'Virtual|Direct|Bluetooth'
    }
    $up = $adapters | Where-Object { $_.Status -eq 'Up' } | Select-Object -First 1
    if ($up) { return $up }
    return ($adapters | Select-Object -First 1)
}

function Measure-HttpMs([bool]$UseDefaultProxy) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $req = [System.Net.HttpWebRequest]::Create('https://1.1.1.1/cdn-cgi/trace')
        $req.Timeout = 8000
        $req.ReadWriteTimeout = 8000
        if ($UseDefaultProxy) {
            $req.Proxy = [System.Net.WebRequest]::GetSystemWebProxy()
        } else {
            $req.Proxy = $null
        }
        $resp = $req.GetResponse()
        $resp.Close()
        $sw.Stop()
        return [int]$sw.ElapsedMilliseconds
    } catch {
        $sw.Stop()
        return -1
    }
}

function Measure-PingStats([string]$Target, [int]$Count = 4) {
    $raw = ping -n $Count -w 1500 $Target 2>&1 | Out-String
    $loss = 'N/A'
    $avg = 'N/A'
    if ($raw -match '\((\d+)%') { $loss = "$($Matches[1])%" }
    if ($raw -match '(?:Average|Среднее)\s*=\s*(\d+)') { $avg = "$($Matches[1]) мс" }
    return [PSCustomObject]@{ Target = $Target; Loss = $loss; Avg = $avg }
}

function Measure-DownloadMbps([int]$Seconds = 5) {
    try {
        $out = curl.exe -s -o NUL -w "%{speed_download}" --max-time $Seconds "https://speed.cloudflare.com/__down?bytes=30000000" 2>$null
        $bps = [double]($out -replace '[^\d\.]', '')
        if ($bps -gt 0) { return [math]::Round($bps * 8 / 1000000, 2) }
    } catch {}
    return 0
}

function Get-WifiLinkInfo {
    $txt = netsh wlan show interfaces 2>&1 | Out-String
    $info = [ordered]@{
        SSID = ''; Band = ''; Channel = ''; Signal = ''; RxMbps = ''; TxMbps = ''
    }
    if ($txt -match '(?m)^\s*SSID\s*:\s*(.+)$') { $info.SSID = $Matches[1].Trim() }
    if ($txt -match '(?m)^\s*Band\s*:\s*(.+)$') { $info.Band = $Matches[1].Trim() }
    if ($txt -match '(?m)^\s*Channel\s*:\s*(.+)$') { $info.Channel = $Matches[1].Trim() }
    if ($txt -match '(?m)^\s*Signal\s*:\s*(.+)$') { $info.Signal = $Matches[1].Trim() }
    if ($txt -match '(?m)^\s*Receive rate \(Mbps\)\s*:\s*(.+)$') { $info.RxMbps = $Matches[1].Trim() }
    if ($txt -match '(?m)^\s*Transmit rate \(Mbps\)\s*:\s*(.+)$') { $info.TxMbps = $Matches[1].Trim() }
    return [PSCustomObject]$info
}

function Get-BatteryWifiPowerIndex {
    $q = powercfg /query SCHEME_CURRENT 19cbb8fa-5279-450e-9fac-8a3d5fedd0c1 12bbebe6-58d6-4636-95bb-3217ef867c1a 2>&1 | Out-String
    $matchesAll = [regex]::Matches($q, '0x([0-9a-fA-F]{8})')
    if ($matchesAll.Count -ge 2) {
        return [Convert]::ToInt32($matchesAll[1].Groups[1].Value, 16)
    }
    return -1
}

function Get-SystemSnapshot([object]$WifiAdapter) {
    $iePath = Get-InternetSettingsBasePath
    $ie = Get-ItemProperty -Path $iePath -ErrorAction SilentlyContinue
    $connBytes = (Get-ItemProperty -Path "$iePath\Connections" -Name DefaultConnectionSettings -ErrorAction SilentlyContinue).DefaultConnectionSettings
    $proxyFlags = if ($connBytes -and $connBytes.Length -gt 8) { [int]$connBytes[8] } else { -1 }

    $wifiName = if ($WifiAdapter) { $WifiAdapter.Name } else { '' }
    $dnsWifi = @()
    if ($wifiName) {
        $dnsWifi = (Get-DnsClientServerAddress -InterfaceAlias $wifiName -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
    }
    $dnsWt0 = (Get-DnsClientServerAddress -InterfaceAlias 'wt0' -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
    $nrptRules = @(Get-DnsClientNrptRule -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name):$($_.NameServers -join ',')" })

    $staleRoutes = @(Get-NetRoute -PolicyStore PersistentStore -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Where-Object { $_.NextHop -eq '192.168.137.1' })

    $rsc = if ($wifiName) { Get-NetAdapterRsc -Name $wifiName -ErrorAction SilentlyContinue } else { $null }
    $adv = @{}
    if ($wifiName) {
        foreach ($kw in @('RoamingPreferredBandType','MIMOPowerSaveMode','CtsToItself','ThroughputBoosterEnabled')) {
            $p = Get-NetAdapterAdvancedProperty -Name $wifiName -RegistryKeyword $kw -ErrorAction SilentlyContinue
            if ($p) {
                $adv[$kw] = [PSCustomObject]@{ Value = ($p.RegistryValue -join ','); Display = $p.DisplayValue }
            }
        }
    }

    $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -PolicyStore ActiveStore -ErrorAction SilentlyContinue |
        Where-Object { $_.InterfaceAlias -eq $wifiName } | Select-Object -First 1).NextHop

    return [PSCustomObject]@{
        Timestamp       = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        WifiName        = $wifiName
        WifiDesc        = if ($WifiAdapter) { $WifiAdapter.InterfaceDescription } else { '' }
        WifiLink        = Get-WifiLinkInfo
        Gateway         = $gw
        AutoConfigURL   = if ($ie.AutoConfigURL) { [string]$ie.AutoConfigURL } else { '' }
        ProxyFlags      = $proxyFlags
        PacEnabled      = ($proxyFlags -ge 0) -and (($proxyFlags -band 4) -ne 0)
        WpadEnabled     = ($proxyFlags -ge 0) -and (($proxyFlags -band 8) -ne 0)
        WifiDns         = $dnsWifi
        Wt0Dns          = $dnsWt0
        NrptCount       = $nrptRules.Count
        StaleRouteCount = $staleRoutes.Count
        RscIPv4         = if ($rsc) { [bool]$rsc.IPv4Enabled } else { $null }
        RscIPv6         = if ($rsc) { [bool]$rsc.IPv6Enabled } else { $null }
        AdvProps        = $adv
        BatteryWifiPwr  = Get-BatteryWifiPowerIndex
        HttpProxyMs     = Measure-HttpMs -UseDefaultProxy $true
        HttpDirectMs    = Measure-HttpMs -UseDefaultProxy $false
        PingGw          = if ($gw) { Measure-PingStats -Target $gw -Count 4 } else { $null }
        PingCf          = Measure-PingStats -Target '1.1.1.1' -Count 4
        DownloadMbps    = Measure-DownloadMbps -Seconds 5
    }
}

function Show-Audit([object]$Snap, [string]$Header) {
    Write-Section $Header

    $link = $Snap.WifiLink
    Write-Check 'INFO' 'Wi-Fi адаптер' "$($Snap.WifiName) ($($Snap.WifiDesc))"
    Write-Check 'INFO' 'Подключение Wi-Fi' "SSID=$($link.SSID) | $($link.Band) кан.$($link.Channel) | Сигнал $($link.Signal) | RX=$($link.RxMbps) / TX=$($link.TxMbps) Мбит/с"

    # 1. Proxy / PAC / WPAD
    if ([string]::IsNullOrWhiteSpace($Snap.AutoConfigURL) -and -not $Snap.PacEnabled -and -not $Snap.WpadEnabled) {
        Write-Check 'OK' 'Прокси / PAC / WPAD' ("Выключены (флаг 0x{0:X2}), AutoConfigURL пуст" -f $Snap.ProxyFlags)
    } else {
        Write-Check 'FIX' 'Прокси / PAC / WPAD' ("AutoConfigURL='$($Snap.AutoConfigURL)', PAC=$($Snap.PacEnabled), WPAD=$($Snap.WpadEnabled), флаг=0x{0:X2}" -f $Snap.ProxyFlags)
    }

    # 2. Wi-Fi DNS
    $firstDns = if ($Snap.WifiDns.Count -gt 0) { $Snap.WifiDns[0] } else { '' }
    if ($firstDns -eq '1.1.1.1') {
        Write-Check 'OK' 'DNS на Wi-Fi' ($Snap.WifiDns -join ', ')
    } else {
        Write-Check 'FIX' 'DNS на Wi-Fi' ("Сейчас: $($Snap.WifiDns -join ', ') (нужно 1.1.1.1 первым)")
    }

    # 3. NetBird / wt0 integrity
    if ($Snap.Wt0Dns -contains '100.76.255.254') {
        Write-Check 'OK' 'MeshNet / NetBird (wt0)' "Не тронут: DNS=$($Snap.Wt0Dns -join ', '), NRPT правил=$($Snap.NrptCount)"
    } else {
        Write-Check 'WARN' 'MeshNet / NetBird (wt0)' "DNS wt0: $($Snap.Wt0Dns -join ', ') (проверьте службу NetBird)"
    }

    # 4. Stale ICS route
    if ($Snap.StaleRouteCount -eq 0) {
        Write-Check 'OK' 'Постоянный маршрут 192.168.137.1' 'Отсутствует (чисто)'
    } else {
        Write-Check 'FIX' 'Постоянный маршрут 192.168.137.1' "Найден зависший маршрут ICS ($($Snap.StaleRouteCount) шт.)"
    }

    # 5. RSC
    if ($Snap.RscIPv4 -eq $false -and $Snap.RscIPv6 -eq $false) {
        Write-Check 'OK' 'Wi-Fi RSC (Intel 9560)' 'Отключён (IPv4=False, IPv6=False)'
    } else {
        Write-Check 'FIX' 'Wi-Fi RSC (Intel 9560)' "Включён (IPv4=$($Snap.RscIPv4), IPv6=$($Snap.RscIPv6))"
    }

    # 6. Advanced Wi-Fi properties
    $expected = [ordered]@{
        RoamingPreferredBandType = @{ Want = '2'; Label = 'Приоритет диапазона' }
        MIMOPowerSaveMode        = @{ Want = '3'; Label = 'Энергосбережение MIMO' }
        CtsToItself              = @{ Want = '1'; Label = 'Защита смешанного режима' }
        ThroughputBoosterEnabled = @{ Want = '1'; Label = 'Throughput Booster' }
    }
    foreach ($k in $expected.Keys) {
        if ($Snap.AdvProps.ContainsKey($k)) {
            $cur = $Snap.AdvProps[$k]
            $st = if ($cur.Value -eq $expected[$k].Want) { 'OK' } else { 'FIX' }
            Write-Check $st $expected[$k].Label "$($cur.Display) (код=$($cur.Value))"
        }
    }

    # 7. Battery Wi-Fi power
    if ($Snap.BatteryWifiPwr -eq 0) {
        Write-Check 'OK' 'Питание Wi-Fi от батареи' 'Макс. производительность (0)'
    } else {
        Write-Check 'FIX' 'Питание Wi-Fi от батареи' "Индекс=$($Snap.BatteryWifiPwr) (0 = макс. производительность)"
    }

    # 8. Live measurements
    $proxySt = if ($Snap.HttpProxyMs -gt 0 -and $Snap.HttpDirectMs -gt 0 -and ($Snap.HttpProxyMs - $Snap.HttpDirectMs) -lt 30) { 'OK' } else { 'WARN' }
    Write-Check $proxySt 'HTTPS отклик (WinINET vs Direct)' "Системный стек: $($Snap.HttpProxyMs) мс | Напрямую: $($Snap.HttpDirectMs) мс"
    if ($Snap.PingGw) {
        Write-Check 'INFO' "Пинг шлюза ($($Snap.Gateway))" "Средн. $($Snap.PingGw.Avg), потери $($Snap.PingGw.Loss)"
    }
    Write-Check 'INFO' 'Пинг 1.1.1.1' "Средн. $($Snap.PingCf.Avg), потери $($Snap.PingCf.Loss)"
    Write-Check 'INFO' 'Скачивание (1 поток Cloudflare, 5с)' "$($Snap.DownloadMbps) Мбит/с"
}

function Wait-WifiReconnect([string]$WifiName, [string]$Gateway, [int]$TimeoutSec = 25) {
    Write-Host "Ожидание переподключения Wi-Fi '$WifiName'..." -ForegroundColor Yellow
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    Start-Sleep -Seconds 2
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        $a = Get-NetAdapter -Name $WifiName -ErrorAction SilentlyContinue
        if ($a -and $a.Status -eq 'Up') {
            $ip = Get-NetIPAddress -InterfaceAlias $WifiName -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254.*' }
            if ($ip) {
                $target = if ($Gateway) { $Gateway } else { '1.1.1.1' }
                $ok = Test-Connection -ComputerName $target -Count 1 -Quiet -ErrorAction SilentlyContinue
                if ($ok) {
                    Write-Host ("Wi-Fi восстановлен за {0:F1} сек." -f $sw.Elapsed.TotalSeconds) -ForegroundColor Green
                    return $true
                }
            }
        }
        Start-Sleep -Seconds 1
    }
    Write-Host "Внимание: Wi-Fi не успел ответить за $TimeoutSec сек (продолжаем проверку)." -ForegroundColor Yellow
    return $false
}

# ==================== SELF-ELEVATION (UAC) ====================
if (-not $CheckOnly -and -not (Test-IsAdmin)) {
    Write-Host "Для изменения сетевых настроек требуются права администратора. Запрашиваю UAC..." -ForegroundColor Yellow
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-TargetUserSid', $CurrentSid)
    if ($Rollback) { $argList += '-Rollback' }
    if ($NoPause)  { $argList += '-NoPause' }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList
    } catch {
        Write-Host "Запуск от имени администратора отменён пользователем. Ничего не изменено." -ForegroundColor Red
    }
    exit 0
}

# ==================== START LOGGING ====================
$LogFile = Join-Path $ScriptDir "wifi-fix-report-$Timestamp.log"
Start-Transcript -Path $LogFile -Force | Out-Null

try {
    $wifi = Get-PrimaryWifiAdapter
    if (-not $wifi) {
        Write-Host "ОШИБКА: Wi-Fi адаптер не найден!" -ForegroundColor Red
        exit 1
    }
    $wifiName = $wifi.Name

    # ==================== CHECK-ONLY MODE ====================
    if ($CheckOnly) {
        Write-Host "Режим: ТОЛЬКО ПРОВЕРКА (изменения не вносятся)" -ForegroundColor Cyan
        $snap = Get-SystemSnapshot -WifiAdapter $wifi
        Show-Audit -Snap $snap -Header "ДИАГНОСТИКА WI-FI И СЕТИ"
        Write-Host "`nЛог сохранён: $LogFile" -ForegroundColor DarkGray
        return
    }

    # ==================== ROLLBACK MODE ====================
    if ($Rollback) {
        Write-Section "ОТКАТ НАСТРОЕК WI-FI К СТАНДАРТНЫМ"
        Enable-NetAdapterRsc -Name $wifiName -ErrorAction SilentlyContinue
        Set-NetAdapterAdvancedProperty -Name $wifiName -RegistryKeyword 'RoamingPreferredBandType' -RegistryValue 0 -ErrorAction SilentlyContinue
        Set-NetAdapterAdvancedProperty -Name $wifiName -RegistryKeyword 'MIMOPowerSaveMode' -RegistryValue 0 -ErrorAction SilentlyContinue
        Set-NetAdapterAdvancedProperty -Name $wifiName -RegistryKeyword 'CtsToItself' -RegistryValue 0 -ErrorAction SilentlyContinue
        Set-NetAdapterAdvancedProperty -Name $wifiName -RegistryKeyword 'ThroughputBoosterEnabled' -RegistryValue 0 -ErrorAction SilentlyContinue
        powercfg /setdcvalueindex SCHEME_CURRENT 19cbb8fa-5279-450e-9fac-8a3d5fedd0c1 12bbebe6-58d6-4636-95bb-3217ef867c1a 2 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        Wait-WifiReconnect -WifiName $wifiName -Gateway '' -TimeoutSec 25 | Out-Null
        $afterRb = Get-SystemSnapshot -WifiAdapter (Get-PrimaryWifiAdapter)
        Show-Audit -Snap $afterRb -Header "СОСТОЯНИЕ ПОСЛЕ ОТКАТА"
        Write-Host "`nЛог сохранён: $LogFile" -ForegroundColor DarkGray
        return
    }

    # ==================== STEP 0: BEFORE BASELINE + BACKUP ====================
    Write-Host "Режим: АВТОМАТИЧЕСКОЕ ИСПРАВЛЕНИЕ + ПРОВЕРКА (NetBird/wt0 не затрагивается)" -ForegroundColor Cyan
    $before = Get-SystemSnapshot -WifiAdapter $wifi
    Show-Audit -Snap $before -Header "1. СОСТОЯНИЕ ДО ИСПРАВЛЕНИЯ"

    $BackupFile = Join-Path $ScriptDir "wifi-backup-$Timestamp.json"
    $before | ConvertTo-Json -Depth 5 | Out-File -FilePath $BackupFile -Encoding UTF8
    Write-Host "`nРезервная копия параметров сохранена: $BackupFile" -ForegroundColor DarkGray

    # ==================== STEP 1..4: APPLY FIXES ====================
    Write-Section "2. ПРИМЕНЕНИЕ ИСПРАВЛЕНИЙ"

    # 1) Proxy / PAC / WPAD
    Write-Host "-> [1/4] Очистка битого AutoConfigURL и отключение PAC/WPAD..." -ForegroundColor White
    $iePath = Get-InternetSettingsBasePath
    Remove-ItemProperty -Path $iePath -Name 'AutoConfigURL' -ErrorAction SilentlyContinue
    $connPath = "$iePath\Connections"
    $connObj = Get-ItemProperty -Path $connPath -Name 'DefaultConnectionSettings' -ErrorAction SilentlyContinue
    if ($connObj -and $connObj.DefaultConnectionSettings.Length -gt 8) {
        [byte[]]$b = $connObj.DefaultConnectionSettings
        $b[4] = [byte](($b[4] + 1) -band 0xFF)
        $b[8] = 0x01
        Set-ItemProperty -Path $connPath -Name 'DefaultConnectionSettings' -Value $b
    }
    Refresh-WinInet
    Write-Check 'PASS' 'Прокси / PAC / WPAD' 'AutoConfigURL удалён, флаг выставлен в 0x01 (Direct)'

    # 2) Wi-Fi DNS (wt0 НЕ трогаем!)
    Write-Host "-> [2/4] Установка быстрого DNS 1.1.1.1 первым на '$wifiName' (wt0 не трогаем)..." -ForegroundColor White
    Set-DnsClientServerAddress -InterfaceAlias $wifiName -ServerAddresses ('1.1.1.1', '1.0.0.1', '8.8.8.8')
    ipconfig /flushdns | Out-Null
    Write-Check 'PASS' 'DNS на Wi-Fi' '1.1.1.1, 1.0.0.1, 8.8.8.8 (кэш DNS сброшен)'

    # 3) Stale persistent route 192.168.137.1
    Write-Host "-> [3/4] Проверка и удаление зависшего маршрута ICS (192.168.137.1)..." -ForegroundColor White
    $stale = @(Get-NetRoute -PolicyStore PersistentStore -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Where-Object { $_.NextHop -eq '192.168.137.1' })
    if ($stale.Count -gt 0) {
        foreach ($r in $stale) {
            Remove-NetRoute -InterfaceAlias $r.InterfaceAlias -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.137.1' -PolicyStore PersistentStore -Confirm:$false -ErrorAction SilentlyContinue
        }
        Write-Check 'PASS' 'Маршрут 192.168.137.1' "Удалён ($($stale.Count) шт.)"
    } else {
        Write-Check 'OK' 'Маршрут 192.168.137.1' 'Уже отсутствует'
    }

    # 4) Intel Wi-Fi tuning + battery power
    Write-Host "-> [4/4] Оптимизация адаптера '$wifiName' (RSC, 5 ГГц, MIMO, CTS-to-self, питание)..." -ForegroundColor White
    $adapterTouched = $false
    if ($before.RscIPv4 -or $before.RscIPv6) {
        Disable-NetAdapterRsc -Name $wifiName -ErrorAction SilentlyContinue
        $adapterTouched = $true
    }
    $propsToSet = [ordered]@{
        RoamingPreferredBandType = 2
        MIMOPowerSaveMode        = 3
        CtsToItself              = 1
        ThroughputBoosterEnabled = 1
    }
    foreach ($kw in $propsToSet.Keys) {
        $wantVal = [string]$propsToSet[$kw]
        if ($before.AdvProps.ContainsKey($kw) -and $before.AdvProps[$kw].Value -ne $wantVal) {
            Set-NetAdapterAdvancedProperty -Name $wifiName -RegistryKeyword $kw -RegistryValue $propsToSet[$kw] -ErrorAction SilentlyContinue
            $adapterTouched = $true
        }
    }
    powercfg /setdcvalueindex SCHEME_CURRENT 19cbb8fa-5279-450e-9fac-8a3d5fedd0c1 12bbebe6-58d6-4636-95bb-3217ef867c1a 0 | Out-Null
    powercfg /setactive SCHEME_CURRENT | Out-Null

    if ($adapterTouched) {
        Wait-WifiReconnect -WifiName $wifiName -Gateway $before.Gateway -TimeoutSec 25 | Out-Null
    } else {
        Write-Check 'OK' 'Настройки адаптера Wi-Fi' 'Уже были оптимальны'
    }

    # ==================== STEP 5: AFTER VERIFICATION ====================
    $after = Get-SystemSnapshot -WifiAdapter (Get-PrimaryWifiAdapter)
    Show-Audit -Snap $after -Header "3. ПРОВЕРКА ПОСЛЕ ИСПРАВЛЕНИЯ"

    Write-Section "4. ИТОГОВОЕ СРАВНЕНИЕ (ДО -> ПОСЛЕ)"
    $allOk = $true

    $checks = @(
        @{ Name = 'Прокси / PAC / WPAD'; Ok = ([string]::IsNullOrWhiteSpace($after.AutoConfigURL) -and -not $after.PacEnabled -and -not $after.WpadEnabled); Diff = "0x$($before.ProxyFlags.ToString('X2')) ('$($before.AutoConfigURL)') -> 0x$($after.ProxyFlags.ToString('X2')) (Direct)" }
        @{ Name = 'HTTPS через стек Windows'; Ok = ($after.HttpProxyMs -gt 0); Diff = "$($before.HttpProxyMs) мс -> $($after.HttpProxyMs) мс (прямой: $($after.HttpDirectMs) мс)" }
        @{ Name = 'DNS на Wi-Fi'; Ok = ($after.WifiDns.Count -gt 0 -and $after.WifiDns[0] -eq '1.1.1.1'); Diff = "$($before.WifiDns -join ',') -> $($after.WifiDns -join ',')" }
        @{ Name = 'NetBird / Mesh (wt0)'; Ok = ($after.Wt0Dns -contains '100.76.255.254' -and $after.NrptCount -eq $before.NrptCount); Diff = "Сохранено: DNS=$($after.Wt0Dns -join ','), NRPT=$($after.NrptCount)" }
        @{ Name = 'Маршрут 192.168.137.1'; Ok = ($after.StaleRouteCount -eq 0); Diff = "$($before.StaleRouteCount) -> $($after.StaleRouteCount)" }
        @{ Name = 'Wi-Fi RSC'; Ok = ($after.RscIPv4 -eq $false -and $after.RscIPv6 -eq $false); Diff = "IPv4=$($before.RscIPv4) -> IPv4=$($after.RscIPv4)" }
        @{ Name = 'Питание Wi-Fi от батареи'; Ok = ($after.BatteryWifiPwr -eq 0); Diff = "$($before.BatteryWifiPwr) -> $($after.BatteryWifiPwr) (0=Макс)" }
        @{ Name = 'Скорость скачивания (1 поток)'; Ok = ($after.DownloadMbps -gt 0); Diff = "$($before.DownloadMbps) Мбит/с -> $($after.DownloadMbps) Мбит/с (потолок сети STAFFHOUSE ~8-19 Мбит/с)" }
    )

    foreach ($c in $checks) {
        $st = if ($c.Ok) { 'PASS' } else { $allOk = $false; 'FAIL' }
        Write-Check $st $c.Name $c.Diff
    }

    Write-Host ""
    if ($allOk) {
        Write-Host "ГОТОВО: Все исправления успешно применены и проверены! Перезапустите браузер (Edge/Chrome)." -ForegroundColor Green
    } else {
        Write-Host "ЗАВЕРШЕНО С ЗАМЕЧАНИЯМИ: проверьте пункты со статусом [FAIL] выше." -ForegroundColor Yellow
    }
    Write-Host "Отчёт сохранён: $LogFile" -ForegroundColor DarkGray
}
finally {
    Stop-Transcript | Out-Null
    if (-not $NoPause) {
        Write-Host ""
        Read-Host "Нажмите Enter для закрытия окна"
    }
}

# SIG # Begin signature block
# MIIZugYJKoZIhvcNAQcCoIIZqzCCGacCAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCA6bercZA6QRYg7
# vL8M9Og5K+rFq8A/2pw5xGNJyDJbYqCCClAwggSiMIICiqADAgECAhR0IShiXLNp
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
# LfumAMw9cQvP0Oe6KSXYODpAghExRbd3qS0xgg7AMIIOvAIBATCBgzBrMQswCQYD
# VQQGEwJVQTEWMBQGA1UECgwNUkVBTkUgTmV0d29yazEcMBoGA1UECwwTUkVBTkUg
# VHJ1c3QgTmV0d29yazEmMCQGA1UEAwwdUkVBTkUgRWNvc3lzdGVtIFRydXN0IFJv
# b3QgQ0ECFHQhKGJcs2nmxstAu8rFeiw1wC98MA0GCWCGSAFlAwQCAQUAoIHlMBkG
# CSqGSIb3DQEJAzEMBgorBgEEAYI3AgEEMBwGCisGAQQBgjcCAQsxDjAMBgorBgEE
# AYI3AgEVMC8GCSqGSIb3DQEJBDEiBCDk2SYUcpguE6AvQyp8/7kCpJPLzUBXsgsd
# ApMdIXfe5zB5BgorBgEEAYI3AgEMMWswaaAugCwAUgBFAEEATgBFACAAVwBpAC0A
# RgBpACAARgBpAHgAIAB2ADEALgAwAC4AMKE3gDVodHRwczovL3RydXN0LnJlYW5l
# LmNvbS51YS9yZWxlYXNlcy5odG1sP2FwcD13aWZpLWZpeDANBgkqhkiG9w0BAQEF
# AASCAQA10sCohfNSHkpwmlRMNI8w6Yr5+Cxim+oto4o2G0bt3PhbON34U9/KAW+t
# yCUk43HywYJVxstTJMm3BPM0+KR0ANz7lebJNzUktR7VkEjI1DUG0Oy5KOoYmSjV
# lIEOFNto3M4DtLoMMVtdPbaOn3sBmDCd7zMh/58+bgd93hitfXFQeyGyf4CsDkz5
# GSQh5exOba1jvBKvCgpAby1ouB3cVtDRvhGChCCJJjJP94iVDfVKEZQNOrCNFrcX
# rK0ISbr9z0Lj85kND0PaAnSJBfihcXGV4EGQ6iraRQGWxt2Hx+JbhvUor/fM4aJv
# y0mMbgxGZYoEmWAhPA9WgiJYdU2loYIMJTCCDCEGCisGAQQBgjcDAwExggwRMIIM
# DQYJKoZIhvcNAQcCoIIL/jCCC/oCAQMxDzANBglghkgBZQMEAgEFADBwBgsqhkiG
# 9w0BCRABBKBhBF8wXQIBAQYKKwYBBAGD1F8BATAxMA0GCWCGSAFlAwQCAQUABCCG
# XP0xB6cWzDgR4V8ysCm0BHXXUrmmoPCBuNBy8QNptAIIJZGfncJa+EcYDzIwMjYx
# MjMxMTEyNjU2WqCCCdIwggQkMIICDKADAgECAhR6z65zcI4VZ9uApmYT/J5VWsb2
# kDANBgkqhkiG9w0BAQsFADBrMQswCQYDVQQGEwJVQTEWMBQGA1UECgwNUkVBTkUg
# TmV0d29yazEcMBoGA1UECwwTUkVBTkUgVHJ1c3QgTmV0d29yazEmMCQGA1UEAwwd
# UkVBTkUgRWNvc3lzdGVtIFRydXN0IFJvb3QgQ0EwHhcNMjYxMjA2MTkxNDE4WhcN
# MzExMjA1MTkxOTE4WjB+MQswCQYDVQQGEwJVQTEcMBoGA1UECgwTUkVBTkUgVHJ1
# c3QgTmV0d29yazEpMCcGA1UECwwgUkZDIDMxNjEgVGltZS1TdGFtcGluZyBBdXRo
# b3JpdHkxJjAkBgNVBAMMHVJFQU5FIEVjb3N5c3RlbSBRdWFsaWZpZWQgVFNBMFkw
# EwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAENmDQZtglyMOkjqU+203i9VzVkQqi0AbE
# P8Q89FLTLseXAPKbbm0lohoqn3tbxDOr4jPNTkGLBTwZh+dvKTilfqN4MHYwDAYD
# VR0TAQH/BAIwADAOBgNVHQ8BAf8EBAMCBsAwFgYDVR0lAQH/BAwwCgYIKwYBBQUH
# AwgwHQYDVR0OBBYEFP6CkvpCILaw1yAEro5qQV3ZaZcDMB8GA1UdIwQYMBaAFBIA
# HsMt+5tqtucQqFU2ln+GhX6CMA0GCSqGSIb3DQEBCwUAA4ICAQAEwOsXaJXem3Yz
# Tj7Th8lBaZ9FpmwfcmAgKR3Ys/bMX9xH+QOV9nsMHtCN3qJKCqw+osb8CXGYWBGb
# II1PQRm1tKUWK9p1Pa3pfNRfHWwJHdfSS71B8OFgWnW5CrVpNL1RnzfZGZ9WH56k
# LVezLQ3k4lmdWkwLPi0nM56LWPIYz69m/fvhHEafpi35PganSJaOlJmKggBe9qVI
# iYSRBPXUhNfcD0qFr65kAyeYyzDVa8xu60dZNa98s2rrJZ2mgcx/7DXC8R8JPfZ3
# 8Wb8ah1n/cDG28TdEeoX8PIJ/eh0hFBnxjdMmOMrmQjeM7uPb3aOIuPK+JjV+Y8Z
# 0bSO6eS/6IEdLASOl5kWmSUx09SiVbvMB8DZfru9owBRhOeuRMZ+M5hSkJ/DLSUA
# xB+729B7/kw6hq8CDZNj82iNvmpDAyLERi1hMoJ4ThwNGSiSF8b7h5LBhExL4Rmd
# f3ler7IKOTbJG757XpvQJjFXV46jC3IMgy8Co8VpqZKL4kvl8OXZxe2wiRdI6b2Q
# eMYm4TrtT/kcyBo/NYN08ikRkTJxnuxslQo6WYeOWL+Ga68WO5eWljQhJ73ZbZd3
# kNXj1iz9eZ3vbfbkDWnoecAoJQC2VLkU1EHMAJbj8fy5pSaZw9zRYTPHiHycMs98
# u8XIYIXlDRkPqv2BTXncaABF3rOCuTCCBaYwggOOoAMCAQICFFRn8VLTHYxXFyCU
# XywW1a9HdEfEMA0GCSqGSIb3DQEBCwUAMGsxCzAJBgNVBAYTAlVBMRYwFAYDVQQK
# DA1SRUFORSBOZXR3b3JrMRwwGgYDVQQLDBNSRUFORSBUcnVzdCBOZXR3b3JrMSYw
# JAYDVQQDDB1SRUFORSBFY29zeXN0ZW0gVHJ1c3QgUm9vdCBDQTAeFw0yNjEwMTcw
# ODI5NTVaFw0zNjEwMTQwODM0NTVaMGsxCzAJBgNVBAYTAlVBMRYwFAYDVQQKDA1S
# RUFORSBOZXR3b3JrMRwwGgYDVQQLDBNSRUFORSBUcnVzdCBOZXR3b3JrMSYwJAYD
# VQQDDB1SRUFORSBFY29zeXN0ZW0gVHJ1c3QgUm9vdCBDQTCCAiIwDQYJKoZIhvcN
# AQEBBQADggIPADCCAgoCggIBAM/bhAzrB2wGPakPylox/ThfwQc0vY1Qg3QJxqe/
# yB2y7LLCVzXaEiMmrgtDyDqtS4qApMOW5GumNMDS/CvPQqGfKphN/jZX6XJuudkd
# acHOvXcdl95ie6gQCEH2UxYGlpANyc5AuLjb8FUHSewYMO4Nu28FENl8uh+l7838
# X1ZuIvyEy0Cyvi4NQ0FzYJq7dWO/1Txwiq2747cwLmikS+3iozU8xiSVd0Ob5KvW
# dbmd8vyL1y3b/QhegpYYLl5V3XFIfJmoCiDO+oN2YgXH4vm0mSsVdHkm+r4Of+17
# aqBiznYn0S7TujnI7n1zpkpJiw3C5teR9/qg/haiF7Vi+5Dl8Exp4TS+q7t1RKyO
# pF4ZF887uSkCJ3B7g6uey53sEiz8+VNznuF5PAe9+9jxdH9EPHuL1bFuaS8fxZqI
# nod/mgdlUR6Iosb9QTKYgMpr8nYGCBSw4AMS86FXw05WIx4Vy6Av8Fwqj16QFvU0
# B1LHkLOXvAQU4vuYE0NaNKRTNbu5m0Fdbx5NQwmoo1eBy/c2ibPqDkc2pVWzw2hy
# eZQJtZ1KCZJAQy5K/l2n96kOK+mBpiPHDPvQLpyVwFS5Y9vIDDAQLFwGHckWiNzV
# C60EefFLQQ8hr97ufTrQZdDiwZ5qj9CSQuhINpMERiEwK/H2efcjw6jcstLcpFoS
# x6RvAgMBAAGjQjBAMA8GA1UdEwEB/wQFMAMBAf8wDgYDVR0PAQH/BAQDAgGGMB0G
# A1UdDgQWBBQSAB7DLfubarbnEKhVNpZ/hoV+gjANBgkqhkiG9w0BAQsFAAOCAgEA
# GHvjGuwoj82n5vNvTtor3ZkYp5KNBcqR5N0mjgSzOWuNOvSoVbovvIru1YE754ly
# PXIVySD6ByJqEFg4EpEa/SdY9y5zAw7Cj8xRJ31qh7YORXvksqRF9UKTo2+WpApb
# 0Q6QSKewGHHc1Em0Fy6sl9dvVefAlPUpJdH+Q6fkiwuRiIzjdqArsm1Djjd0cRpz
# 1gN52DlIZEBqnSeM+KYfC8hc4SRc9GdwdRq1COUs0lFuOXgYhi887u9XtCNs7f4q
# D5cZL+PimjHzdrpTdxL+YS9PQJwtMsJgtUk3A27d6tGVIFcZZGMefRPBq61DvdMI
# g/sd17lXjpjVc/DbkDR02j5KNHLzuJSpU2iHR1oWkG3Z1LDg15u0yAYlQABi3Is4
# WWOPrd7APO1U1vl35a+T6n5jvLVNkt8gDm8cghxsFpbyZRUNNwYUQHiBGbPuyexC
# UE3lB4HCQhEFU3V/368hQ1mIjDJHdMcG+yOdC9VWQMZZp+OlGo0xJX3DOE72RBCP
# aZq+yw9JQ8yNrmBx93Cy4x71t1L/l2+oXc11VZC/XkdcEVTNats2y+P0qJAkm0b/
# sOJYnZ3bfs3fnNLAUE90CV0k5VgDxZQ6die4ROpf8p2zN3lPXm36tSCiiz91LwF7
# Kaz59TyNLfumAMw9cQvP0Oe6KSXYODpAghExRbd3qS0xggGaMIIBlgIBATCBgzBr
# MQswCQYDVQQGEwJVQTEWMBQGA1UECgwNUkVBTkUgTmV0d29yazEcMBoGA1UECwwT
# UkVBTkUgVHJ1c3QgTmV0d29yazEmMCQGA1UEAwwdUkVBTkUgRWNvc3lzdGVtIFRy
# dXN0IFJvb3QgQ0ECFHrPrnNwjhVn24CmZhP8nlVaxvaQMA0GCWCGSAFlAwQCAQUA
# oIGmMBoGCSqGSIb3DQEJAzENBgsqhkiG9w0BCRABBDAeBgkqhkiG9w0BCQUxERgP
# MjAyNjEyMzExMTI2NTZaMC8GCSqGSIb3DQEJBDEiBCC0JBK6mMbhUK/k7cpHdW50
# oYTKVPIHL0c7Q3iMbbhxTjA3BgsqhkiG9w0BCRACLzEoMCYwJDAiBCCejqwjxE65
# 6gOc6F6n5+98f+qdNZyJCB0CNvcXpuztZzAKBggqhkjOPQQDAgRHMEUCIBK29tXZ
# RZDv2jhqIlOyy0p14BdZiUYPuWhng7vWAkaiAiEAthBgJWDvV0mbv6y4GSEUD/Vk
# lWVi11s4OW7EasM6xcs=
# SIG # End signature block
