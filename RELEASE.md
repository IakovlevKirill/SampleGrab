# SampleGrab 1.5.2

| Система · System | Файл · Download |
| --- | --- |
| Windows 10/11 x64 · установка с загрузкой компонентов | [Setup EXE](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.2/SampleGrab-1.5.2-Windows-x64-Setup.exe) |
| Windows 10/11 x64 · без установки | [Portable ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.2/SampleGrab-1.5.2-Windows-x64.zip) |
| macOS 13+ · Apple Silicon (M1 и новее) | [Mac app ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.2/SampleGrab-1.5.2-macOS-arm64.zip) |

[SHA-256](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.2/SHA256SUMS.txt) · [Инструкция](https://github.com/IakovlevKirill/SampleGrab/blob/v1.5.2/README.ru.md) · [English guide](https://github.com/IakovlevKirill/SampleGrab/blob/v1.5.2/README.md)

## Изменения

- В «Настройках» появилась подсказка о системном HTTP-прокси для импорта и обновлений. Если используете только VPN, оставьте переключатель выключенным.
- Если HTTP-прокси не задан, SampleGrab подскажет, как подключиться напрямую. Программа не меняет системные настройки и не обходит включённый прокси.
- В версии 1.5.1 откройте «Настройки» → «Обновить». Если появляется сообщение «HTTP-прокси macOS недоступен» и вам подходит прямое соединение, выключите «Использовать HTTP-прокси macOS» в SampleGrab и повторите проверку.

## Проверки

- Проверены чтение параметров прокси, навигация, сохранение выделения, интерфейс на двух языках, экспорт WAV и MP3. Установщик Windows проверен на чистой системе. Сквозная установка обновления из приложения проверена на Mac при переходе с 1.5.0 на 1.5.1.
- Сборка Windows без цифровой подписи. На Mac используется локальная подпись без нотарификации Apple. macOS может заблокировать запуск. Воспроизведение и загрузка обновления на Windows, а также перенос в FL Studio не проверены.

## English

The proxy setting now explains when to enable it. SampleGrab warns when the system has no manual HTTP proxy. A VPN alone does not require this switch. To connect directly, turn off the proxy in SampleGrab Settings and try Update again.

Windows builds are unsigned. The Apple Silicon app is ad hoc signed without notarization and may be blocked by macOS.
