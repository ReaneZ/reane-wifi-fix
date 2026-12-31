@echo off
chcp 65001 >nul
setlocal EnableExtensions
title REANE Ecosystem Trust Root CA Installer
set "SCRIPT_DIR=%~dp0"
set "THUMB=11E7E4087D771BE3FF4582C8E8045680A966ABDB"

echo ==============================================================
echo   REANE Ecosystem Trust Root CA — Проверка и установка доверия
echo ==============================================================
echo.

certutil.exe -verifystore root %THUMB% >nul 2>&1
if not errorlevel 1 goto :AlreadyOk
certutil.exe -user -verifystore root %THUMB% >nul 2>&1
if not errorlevel 1 goto :AlreadyOk

if exist "%SCRIPT_DIR%REANE-Root-CA.cer" (
    echo [+] Устанавливаем REANE Ecosystem Trust Root CA для текущего пользователя...
    echo     Подтвердите запрос Windows ^(кнопка «Да»^).
    certutil.exe -user -f -addstore Root "%SCRIPT_DIR%REANE-Root-CA.cer"
    if errorlevel 1 (
        echo [!] Установка отменена или не завершена.
        pause
        exit /b 1
    )
    echo.
    echo [OK] Корневой сертификат REANE Trust успешно установлен!
    echo      Теперь все подписанные скрипты и EXE REANE отображаются как доверенные.
    pause
    exit /b 0
) else (
    echo [!] Файл REANE-Root-CA.cer не найден рядом со скриптом.
    echo     Скачайте его с https://trust.reane.com.ua/install/
    pause
    exit /b 1
)

:AlreadyOk
echo [OK] REANE Ecosystem Trust Root CA уже установлен и активен на этом ПК!
pause
exit /b 0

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
:: KoZIhvcNAQcBMBwGCSqGSIb3DQEJBTEPFw0yNjEyMzExMDU5NDZaMC8GCSqGSIb3
:: DQEJBDEiBCA0lhnpDLOCuBrh+LhUZW4OiRbSD0GZ9nA9715pUH37LzA2BgkqhkiG
:: 9w0BCQ8xKTAnMAsGCWCGSAFlAwQBKjALBglghkgBZQMEARYwCwYJYIZIAWUDBAEC
:: MA0GCSqGSIb3DQEBAQUABIIBAG9IdKHTW8bzd5wBQiBQNSkp8EJr1VMi+SMXdXWR
:: eEzl3KuSdBysBswH+1bZ9BpqOJuQR6Lds8oA+x6wcYDDSEFukrZ1aeSKhS4p7d9v
:: CXHfxmbPa6WL7B8r5YuLSQatcBf62WNJovYTSvRbzdcRH5GflutEavBnAPJTV/gi
:: eB8rJ10twAyHZliZjo9SpVWFFgDURDOIWxDPatqB7Q0EuEZWeqlDN86/KotH5thc
:: uo9Vgktj/SH08TSHgxLzVvk43JYBcuw33mIAuovokKLGzqIVbFEepMunJjXpW/TC
:: fiu+8EttReujq1iVGpKQHUfAypyd3vwsrlq88Htdi6dDZfU=
:: SIG # End signature block
