# REANE Wi-Fi Fix Utility `v1.0.0`

[![REANE Trust](https://img.shields.io/badge/REANE_Trust-Authenticode_Verified-10b981?style=for-the-badge)](https://trust.reane.com.ua/releases.html?app=wifi-fix)
[![ClamAV](https://img.shields.io/badge/ClamAV_Enterprise-CLEAN-34d399?style=for-the-badge)](https://trust.reane.com.ua/releases.html?app=wifi-fix)
[![VirusTotal](https://img.shields.io/badge/VirusTotal-0%2F62-brightgreen?style=for-the-badge)](https://www.virustotal.com/gui/file/9e55d57965c0bc260bb1b5c45ebdcf835ec097706c61825a0126a9b52c4a7eb8)
[![License: MIT](https://img.shields.io/badge/License-MIT-38bdf8?style=for-the-badge)](./LICENSE)

REANE Wi-Fi Fix Utility v1.0.0 — открытая сетевая утилита для Windows 10/11. Диагностирует качество Wi-Fi сигнала, DNS, потери пакетов, энергосбережение адаптера и параметры TCP/IP, сохраняет резервную копию всех настроек в JSON и применяет безопасную оптимизацию без вмешательства в VPN-туннели (NetBird / WireGuard). Поддерживает 1-клик откат.

---

## ⬇️ Скачать готовый комплект (Работает на любом ПК)

| Канал загрузки | Ссылка | Назначение |
|---|---|---|
| **REANE Trust CDN (Основной)** | [⬇️ REANE-WiFi-Fix-v1.0.0-Windows.zip](https://trust.reane.com.ua/api/verification/ecosystem/software/download/VRF-SW-WF2026?format=zip) | Официальный портал с живым отчётом подписи и AV |
| **GitHub Releases (Резервное зеркало)** | [🐙 Releases v1.0.0](https://github.com/ReaneZ/reane-wifi-fix/releases/tag/v1.0.0) | Резервный канал загрузки подписанного ZIP и `SHA256SUMS.txt` |
| **Страница релиза и аудита** | [🛡️ trust.reane.com.ua/releases.html?app=wifi-fix](https://trust.reane.com.ua/releases.html?app=wifi-fix) | Полный паспорт, сертификат Authenticode, ClamAV & VirusTotal |

> **Почему комплект `.ZIP` запускается на любом Windows 10/11 без ошибок?**
> Внутри архива лежат подписанные файлы и умный `.cmd`-лаунчер, который автоматически снимает метку интернета Windows (`Unblock-File`) и запускает PowerShell с `-ExecutionPolicy Bypass` — без ручных настроек системы.

---

## ✨ Возможности

- Режим чистой диагностики (Check-WifiOnly.cmd) с подробным логом до внесения изменений
- Автоматический JSON-бэкап параметров Wi-Fi и сетевого стека перед оптимизацией
- Не трогает корпоративные VPN и MeshNet интерфейсы (NetBird wt0 / WireGuard)
- Полный откат параметров одной командой (Rollback-Wifi.cmd)
- Умные .cmd-лаунчеры снимают блокировку Windows и автоматически запрашивают UAC при необходимости

## 🚀 Быстрый запуск

**Системные требования:** Windows 10 / 11 с Wi-Fi адаптером. Для применения исправлений требуются права администратора (запрашиваются автоматически).

1. Скачайте REANE-WiFi-Fix-v1.0.0-Windows.zip и распакуйте архив в любую папку.
2. Запустите Check-WifiOnly.cmd, чтобы провести диагностику без изменений.
3. Для устранения проблем и оптимизации запустите Run-FixWifi.cmd и подтвердите запрос UAC.
4. Чтобы вернуть исходные настройки сети, запустите Rollback-Wifi.cmd.

### Запуск одной командой
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://trust.reane.com.ua/api/verification/ecosystem/software/download/VRF-SW-WF2026?format=zip -OutFile WiFi-Fix.zip; Expand-Archive WiFi-Fix.zip -DestinationPath .\REANE-WiFi-Fix -Force; Start-Process .\REANE-WiFi-Fix\Check-WifiOnly.cmd"
```

---

## 🛡️ Безопасность, подпись и аудит

- **Цифровая подпись:** `Microsoft Windows Authenticode SIP V1 + RFC 3161 TSA (REANE Code Signing CA)`
- **Издатель:** `REANE Official Release Signer` (Root CA SHA-1: `11E7E4087D771BE3FF4582C8E8045680A966ABDB`)
- **ClamAV Enterprise Daemon (3.6M+ сигнатур):** `CLEAN` (основной файл и ZIP-архив)
- **VirusTotal v3:** [0/62 — открыть живой отчёт ↗](https://www.virustotal.com/gui/file/9e55d57965c0bc260bb1b5c45ebdcf835ec097706c61825a0126a9b52c4a7eb8)
- **ZIP SHA-256:** `31f753c75e3a6ba83d8f6800a7f2b251ca59a5eb7c89d1d68dcacdbae13e7a50`

### Состав комплекта (`REANE-WiFi-Fix-v1.0.0-Windows.zip`)

| Файл | Назначение | Размер | Статус | SHA-256 (префикс) |
|---|---|---:|---|---|
| `Fix-Wifi.ps1` | Подписанный скрипт диагностики и оптимизации Wi-Fi Windows (Authenticode SIP + TSA) | `34782` B | `Signed` | `9e55d57965c0bc26…` |
| `Run-FixWifi.cmd` | Основной запуск: бэкап + оптимизация Wi-Fi и сетевого стека | `6374` B | `Signed` | `b2d8342c212435d1…` |
| `Check-WifiOnly.cmd` | Только диагностика Wi-Fi и DNS (Read-Only, без изменений) | `6390` B | `Signed` | `2ab8a98b2da51f49…` |
| `Rollback-Wifi.cmd` | Безопасный откат сетевых настроек из JSON-бэкапа | `6391` B | `Signed` | `284befc48a5ef9f9…` |
| `Install-REANE-RootCA.cmd` | Опциональная установка корневого сертификата REANE Root CA | `6478` B | `Signed` | `0ba383aade72028c…` |
| `REANE-Root-CA.cer` | Корневой сертификат REANE Ecosystem Trust Root CA | `2021` B | `Verified` | `75ec24fae324f957…` |
| `LICENSE` | Свободная открытая лицензия MIT | `1099` B | `Verified` | `e8ba080ac2d7da92…` |
| `README.md` | Краткая инструкция и информация о безопасности | `1501` B | `Verified` | `db82685bcd8cb41d…` |
| `SHA256SUMS.txt` | Контрольные суммы SHA-256 всех файлов комплекта | `655` B | `Verified` | `f5be83b6236a3546…` |

---

## 🔒 Приватность и прозрачная телеметрия (Zero-PII)

- Исходный код полностью открыт под лицензией **MIT**.
- Умный лаунчер выполняет один неблокирующий анонимный запрос счётчика запусков (`artifact_id`, `version`, `platform`) на `trust.reane.com.ua` (таймаут 2 сек) для статистики и проверки обновлений — **без имён ПК, логинов, файлов и сырых IP**.
- Чтобы полностью отключить учёт запусков, задайте переменную окружения:
  ```cmd
  set REANE_NO_TELEMETRY=1
  ```

## 📄 Лицензия

Распространяется свободно по лицензии [MIT License](./LICENSE) © 2026 REANE Network.
