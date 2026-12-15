# External tools · Внешние компоненты

Setup downloads the following files from their publishers. Each file is verified against a SHA-256 digest in [Fetch.cs](installer/Fetch.cs) before use. The installer contains the SampleGrab application, the original demo loop and the fetch helper. External tools run as separate processes and retain their own licenses.

Установщик получает перечисленные файлы от их издателей и сверяет SHA-256 перед использованием. Для установки без сети скопируйте все три файла в папку `packages` рядом с установщиком. Имена файлов менять не нужно. Каждый компонент распространяется на условиях своей лицензии.

| Package / Файл | Project, source and license / Проект и лицензия |
| --- | --- |
| [yt-dlp.exe](https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp.exe) | [yt-dlp 2026.12.12](https://github.com/yt-dlp/yt-dlp/tree/2026.12.12) · [Bundled Windows executable licensing](https://github.com/yt-dlp/yt-dlp#licensing) |
| [deno-x86_64-pc-windows-msvc.zip](https://github.com/denoland/deno/releases/download/v2.9.9/deno-x86_64-pc-windows-msvc.zip) | [Deno 2.9.9](https://github.com/denoland/deno/tree/v2.9.9) · [MIT](https://github.com/denoland/deno/blob/v2.9.9/LICENSE.md) |
| [ffmpeg-9.1-essentials_build.zip](https://github.com/GyanD/codexffmpeg/releases/download/9.1/ffmpeg-9.1-essentials_build.zip) | [Gyan Windows builds](https://github.com/GyanD/codexffmpeg/releases/tag/9.1) · [FFmpeg source](https://github.com/FFmpeg/FFmpeg/tree/n9.1) · [License information](https://ffmpeg.org/legal.html) |

Setup is built with [Inno Setup](https://jrsoftware.org/isinfo.php). SampleGrab is an independent project. FL Studio, YouTube and SoundCloud are trademarks of their respective owners.
