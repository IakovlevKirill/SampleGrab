# SampleGrab 1.5.0

| Система · System | Файл · Download |
| --- | --- |
| Windows 10/11 x64 · установка с загрузкой компонентов | [Setup EXE](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.0/SampleGrab-1.5.0-Windows-x64-Setup.exe) |
| Windows 10/11 x64 · без установки | [Portable ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.0/SampleGrab-1.5.0-Windows-x64.zip) |
| macOS 13+ · Apple Silicon (M1 и новее) | [Mac app ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.0/SampleGrab-1.5.0-macOS-arm64.zip) |

[SHA-256](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.5.0/SHA256SUMS.txt) · [Инструкция](https://github.com/IakovlevKirill/SampleGrab/blob/v1.5.0/README.ru.md) · [English guide](https://github.com/IakovlevKirill/SampleGrab/blob/v1.5.0/README.md)

## Изменения

- Вставьте полную или короткую ссылку на публичное видео TikTok. Редактор извлечёт звук ролика вместе с голосом и эффектами.
- «История» хранит на устройстве до 20 недавних ссылок и файлов. Выберите трек, чтобы открыть его снова, или очистите список.
- Под названием появились оценка темпа в BPM, исходная частота дискретизации и число каналов. Если ритм определить не удалось, вместо темпа виден прочерк.
- В «Настройках» можно посмотреть версию, выбрать язык, отключить заставку, изменить параметры прокси и включить проверку обновлений. Новый язык применяется после перезапуска.
- При каждом запуске программа предлагает доступное обновление. Галочка «Больше не показывать» отключает автоматическую проверку. Для ручной проверки откройте «Настройки» → «Обновить». После подтверждения программа скачает подходящую сборку и сверит SHA-256. До версии 1.5.0 нужно обновиться вручную. Перед обновлением сохраните выделение.

## Проверки

- На Mac проверены импорт публичного ролика TikTok, история, темп демотрека 120 BPM, моно 48 кГц, стерео 44,1 кГц, оба языка, воспроизведение без звука, экспорт WAV и MP3. Загрузка обновления проверена с архивом 1.4.0 и временными копиями.
- В GitHub Actions для Windows прошли сборка, модульные тесты, проверка интерфейса на двух языках, экспорт WAV и MP3 и установка на чистой системе. Воспроизведение и загрузка обновления на Windows, а также перенос в FL Studio не проверены.
- Сборка Windows без цифровой подписи. На Mac используется локальная подпись без нотарификации Apple. macOS может заблокировать запуск. Доступность роликов зависит от TikTok.

## English

Paste a public TikTok video link to extract the mix. Reopen up to 20 recent files and links from History. The editor shows estimated BPM, source sample rate and channels. SampleGrab offers available updates at each launch. Choose Don’t show again to disable startup checks. Open Settings → Update to check again. Settings also includes version, language, proxy and startup animation controls. The download is verified before installation. Download 1.5.0 manually once to get this button. Save your selection before updating.

Windows builds are unsigned. The Apple Silicon app is ad hoc signed without notarization and may be blocked by macOS.
