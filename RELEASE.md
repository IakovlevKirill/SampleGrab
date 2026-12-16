# SampleGrab 1.4.0

| Система · System | Файл · Download |
| --- | --- |
| Windows 10/11 x64 · установка с загрузкой компонентов | [Setup EXE](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SampleGrab-1.4.0-Windows-x64-Setup.exe) |
| Windows 10/11 x64 · без установки | [Portable ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SampleGrab-1.4.0-Windows-x64.zip) |
| macOS 13+ · Apple Silicon (M1 и новее) | [Mac app ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SampleGrab-1.4.0-macOS-arm64.zip) |

[SHA-256](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SHA256SUMS.txt) · [Инструкция](https://github.com/IakovlevKirill/SampleGrab/blob/v1.4.0/README.ru.md) · [English guide](https://github.com/IakovlevKirill/SampleGrab/blob/v1.4.0/README.md)

## Изменения

- В чёрно-белом редакторе выделение видно по белым пикам на графитовой подложке. Тонкая сетка помогает выставить границы. У громкости и загрузки появились сегментные шкалы.
- При запуске вокруг логотипа собирается кольцо из точек на фоне двоичной волны. Заставка длится 1,5 секунды. Её можно пропустить щелчком или клавишей.
- Нативное приложение для Mac поддерживает русский и английский языки, масштабирование щипком, воспроизведение по кругу, экспорт WAV и MP3. Распакуйте ZIP и перенесите приложение в «Программы».
- Для Windows доступны двуязычный установщик и автономная версия. Распакуйте весь ZIP и откройте `SampleGrab.exe`. Для обеих версий нужен .NET Framework 4.8.

## Проверки

- На Mac проверены оба языка, обычное и минимальное окно, демотрек, правка границ, масштаб, воспроизведение без звука, короткий цикл, экспорт WAV, повторное открытие MP3 и отмена задания. Четыре секунды PCM в WAV совпали с оригиналом побайтно.
- На Windows в GitHub Actions прошли сборка, модульные тесты, проверка заставки и интерфейса на двух языках, экспорт WAV и MP3 и проверка данных для перетаскивания. Установка проверяется на чистой виртуальной машине.
- Воспроизведение на Windows, импорт с внешних сайтов и перенос в FL Studio не проверены. Windows-сборка не подписана. Приложение для Mac имеет локальную подпись без нотарификации Apple. macOS может заблокировать скачанное приложение. Версии для Intel Mac нет.

## English

SampleGrab now runs natively on Apple Silicon. Both platforms share a monochrome waveform editor, segmented meters and a 1.5-second binary intro. Click or press a key to skip it. On Windows, use Setup for a guided install or extract the entire portable ZIP. On Mac, unzip and move the app to Applications. Both archives include the tools and demo loop.

Windows builds are unsigned. The Mac app is ad hoc signed without Apple notarization and may be blocked by macOS. Intel Macs are unsupported. Windows playback, online imports and FL Studio drop handling were not tested.
