# REANE Wi-Fi Fix Utility `v1.0.0`

[![REANE Trust](https://img.shields.io/badge/REANE_Trust-Authenticode_Verified-10b981?style=for-the-badge)](https://trust.reane.com.ua/releases.html?app=wifi-fix)
[![ClamAV](https://img.shields.io/badge/ClamAV_Enterprise-CLEAN-34d399?style=for-the-badge)](https://trust.reane.com.ua/releases.html?app=wifi-fix)
[![VirusTotal](https://img.shields.io/badge/VirusTotal-0%2F62-brightgreen?style=for-the-badge)](https://www.virustotal.com/gui/file/0367173e7aee53befb060e84ef6c64d2e57884b61ed9390d6caf12c8150954a3)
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

- Встроенная проверка цифровой подписи, авто-предложение установки REANE Root CA и блокировка при модификации файла (SHA-256 Anti-Tamper)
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

## 🛡️ Безопасность, подпись и защита от модификации (Anti-Tamper)

- **Обязательная проверка при запуске (`REANE Trust Integrity Guard`):** перед запуском проверяется криптографическая подпись (`Authenticode` / `PKCS#7`), наличие корневого сертификата **REANE Ecosystem Trust Root CA** на ПК (если не установлен — лаунчер предлагает установить его в 1 клик) и точное совпадение `SHA-256` с официальным реестром REANE Trust.
- **Защита от модификации:** если исходный код был изменён пользователем (Open-Source MIT) или повреждён/подменён, хеш и подпись больше не совпадают — лаунчер **блокирует запуск (`Exit 99`)** с понятным предупреждением и ссылкой на официальный оригинал.
- **Цифровая подпись:** `Microsoft Windows Authenticode SIP V1 + RFC 3161 TSA (REANE Code Signing CA)`
- **Издатель:** `REANE Official Release Signer` (Root CA SHA-1: `11E7E4087D771BE3FF4582C8E8045680A966ABDB`)
- **ClamAV Enterprise Daemon (3.6M+ сигнатур):** `CLEAN` (основной файл и ZIP-архив)
- **VirusTotal v3:** [0/62 — открыть живой отчёт ↗](https://www.virustotal.com/gui/file/0367173e7aee53befb060e84ef6c64d2e57884b61ed9390d6caf12c8150954a3)
- **ZIP SHA-256:** `1518c0c68062a09f54bfe05514ee3d9f8b1d734f5cddb0204f9c22039de86233`

### Состав комплекта (`REANE-WiFi-Fix-v1.0.0-Windows.zip`)

| Файл | Назначение | Размер | Статус | SHA-256 (префикс) |
|---|---|---:|---|---|
| `Fix-Wifi.ps1` | Подписанный скрипт Wi-Fi Fix со встроенной самопроверкой подписи и анти-модификацией | `40443` B | `Signed` | `0367173e7aee53be…` |
| `Run-FixWifi.cmd` | Оптимизация Wi-Fi + обязательная проверка подписи и SHA-256 | `6838` B | `Signed` | `a63450c07a62e5fd…` |
| `Check-WifiOnly.cmd` | Только диагностика Wi-Fi (Read-Only) + проверка подписи и SHA-256 | `6854` B | `Signed` | `304b1a81c0cab2d3…` |
| `Rollback-Wifi.cmd` | Безопасный откат из JSON-бэкапа + проверка подписи и SHA-256 | `6855` B | `Signed` | `d8fb822b7e7089de…` |
| `REANE-Verify-Integrity.ps1` | Подписанный модуль криптографической проверки подписи, Root CA и защиты от модификации | `21211` B | `Signed` | `2b6c37c758da879b…` |
| `Install-REANE-RootCA.cmd` | Установка корневого сертификата REANE Root CA в 1 клик | `6478` B | `Signed` | `0ba383aade72028c…` |
| `REANE-Root-CA.cer` | Корневой сертификат REANE Ecosystem Trust Root CA | `2021` B | `Verified` | `75ec24fae324f957…` |
| `LICENSE` | Свободная открытая лицензия MIT | `1099` B | `Verified` | `e8ba080ac2d7da92…` |
| `README.md` | Краткая инструкция и описание защиты целостности | `1201` B | `Verified` | `da3639d0aa5ff74a…` |
| `SHA256SUMS.txt` | Контрольные суммы SHA-256 всех файлов комплекта | `748` B | `Verified` | `aed4c449c5995363…` |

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
