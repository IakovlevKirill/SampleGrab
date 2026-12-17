# External tools · Внешние компоненты

Setup downloads the following files from their publishers. Each file is verified against a SHA-256 digest in [Fetch.cs](installer/Fetch.cs) before use. The installer contains the SampleGrab application, the original demo loop and the fetch helper. External tools run as separate processes and retain their own licenses.

Установщик получает перечисленные файлы от их издателей и сверяет SHA-256 перед использованием. Для установки без сети скопируйте все три файла в папку `packages` рядом с установщиком. Имена файлов менять не нужно. Каждый компонент распространяется на условиях своей лицензии.

| Package / Файл | Project, source and license / Проект и лицензия |
| --- | --- |
| [yt-dlp.exe](https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp.exe) | [yt-dlp 2026.12.12](https://github.com/yt-dlp/yt-dlp/tree/2026.12.12) · [Bundled Windows executable licensing](https://github.com/yt-dlp/yt-dlp#licensing) |
| [deno-x86_64-pc-windows-msvc.zip](https://github.com/denoland/deno/releases/download/v2.9.9/deno-x86_64-pc-windows-msvc.zip) | [Deno 2.9.9](https://github.com/denoland/deno/tree/v2.9.9) · [MIT](https://github.com/denoland/deno/blob/v2.9.9/LICENSE.md) |
| [ffmpeg-9.1-essentials_build.zip](https://github.com/GyanD/codexffmpeg/releases/download/9.1/ffmpeg-9.1-essentials_build.zip) | [Gyan Windows builds](https://github.com/GyanD/codexffmpeg/releases/tag/9.1) · [FFmpeg source](https://github.com/FFmpeg/FFmpeg/tree/n9.1) · [License information](https://ffmpeg.org/legal.html) |

Setup is built with [Inno Setup](https://jrsoftware.org/isinfo.php). SampleGrab is an independent project. FL Studio, YouTube, TikTok and SoundCloud are trademarks of their respective owners.

## Portable archives / Автономные архивы

The Windows portable archive includes the same verified executables as Setup. The macOS build downloads the following files, verifies their SHA-256 digests in `macOS/build.sh`, and includes the executables in `SampleGrab.app/Contents/Helpers`. They run as separate processes.

В ZIP для Windows входят те же проверенные программы, что и в установщик. Скрипт `macOS/build.sh` проверяет SHA-256 следующих файлов и помещает исполняемые программы в `SampleGrab.app/Contents/Helpers`. Они работают в отдельных процессах.

- [yt-dlp_macos](https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp_macos) · [source and bundled licenses](https://github.com/yt-dlp/yt-dlp/tree/2026.12.12#licensing)
- [Deno 2.9.9 arm64](https://github.com/denoland/deno/releases/download/v2.9.9/deno-aarch64-apple-darwin.zip) · [source and MIT license](https://github.com/denoland/deno/tree/v2.9.9)
- [imageio-ffmpeg 0.8.2](https://pypi.org/project/imageio-ffmpeg/0.8.2/) · [FFmpeg 9.0 source](https://github.com/FFmpeg/FFmpeg/tree/n9.0) · [GPL](https://www.gnu.org/licenses/gpl-3.0.html)
