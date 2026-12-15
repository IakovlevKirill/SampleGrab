# SampleGrab

**[Download the Windows installer](https://github.com/IakovlevKirill/SampleGrab/releases/latest) · [Инструкция на русском](README.ru.md)**

Cut a sample from a local recording, YouTube video or SoundCloud track. Loop it, adjust the cut, then drag the clip into the FL Studio Playlist or Sampler. SampleGrab runs in its own window on Windows 10 and 11 x64.

![SampleGrab with a four-second selection in the included demo](docs/en.png)

## Install

1. Download `SampleGrab-Setup-1.3.1-x64.exe` from **Releases**. The build is unsigned. Compare its SHA-256 with the checksum in the release before opening it.
2. Choose **English** or **Русский**. This sets the language of both Setup and SampleGrab. Run Setup again to switch languages.
3. If you use a Windows HTTP proxy, check **Allow Setup and SampleGrab to use the Windows HTTP proxy**. Otherwise Setup connects directly. Choose whether to create a desktop shortcut.
4. Setup installs for the current user without admin rights. It downloads about 180 MB of [verified dependencies](THIRD_PARTY.md) from GitHub. For offline installation, put the three original files listed there in a `packages` folder next to the installer.

## Make a four-second sample

1. Select **Try the demo**. For a YouTube or SoundCloud link, paste the URL and click **Find** or press **Enter**. For audio or video on your computer, click **Open file** or drop it on the window.
2. Drag across the waveform or set **Start** to `00:02.000` and **End** to `00:06.000`. Press **Space** to preview the loop.
3. Choose **WAV** for stereo 16-bit PCM at 44.1 kHz, or **MP3** for 320 kbps. Preview volume and mute leave the export unchanged.
4. Hold the orange **Drag into FL Studio** bar and drop it in the Playlist or Sampler. For long clips, wait for the export to finish before releasing the mouse. The pin keeps SampleGrab on top.
5. The clip stays in **Music → SampleGrab**. **Save** writes to the same folder. Click the folder icon to find it. Keep the file there while your project references it.

| Control | Action |
| --- | --- |
| Wheel over waveform / Shift + wheel | Zoom / scroll horizontally |
| Wheel over Start or End / Shift + wheel | Adjust by 10 ms / 1 ms |
| Speaker / wheel over slider | Mute or restore / adjust by 5% |
| Full track | Reset selection and zoom |
| Esc | Cancel the current operation |

## Network and troubleshooting

- The proxy option is off by default. Click the proxy label at the bottom right to change it. With permission, SampleGrab reads the manual Windows proxy on each import. Use an HTTP endpoint without credentials. PAC scripts are unsupported. An unavailable proxy stops the request. Windows settings remain unchanged.
- Online import contacts the source platform. No account login, browser cookies or analytics are required. Use only material you are allowed to download and reuse. Sites can restrict access or change their formats.
- Import downloads the track before trimming. Limits are two hours and 512 MB per download. Allow about 11 MB of temporary PCM storage per minute. For Windows error 10048, let the retries finish, then wait a minute if needed. Hover over the status for details.
- If dragging fails, run both programs without elevation or drag the saved WAV from Explorer. If playback is silent, check mute and the default Windows audio device.
- Uninstall from Windows **Installed apps**. Exported samples and the preview volume in `%LOCALAPPDATA%\SampleGrab` are retained.

## Build from source

Use Windows x64, PowerShell and .NET Framework 4.8. The build uses the Windows C# compiler. From the repository root run

```powershell
.\src\build.ps1 -Fetch -Test
```

Add `-Proxy` to use the Windows proxy for dependency downloads. For offline builds place the three packages in `build\packages`. The app is written to `build\SampleGrab.exe`. The UI tests use a Windows audio device and briefly play the demo. Use the plain build command without switches to compile only.

Install Inno Setup 6.7.3 with Russian language support to build the installer.

```powershell
.\src\build.ps1 -Iscc 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
```

The [MIT license](LICENSE) covers SampleGrab and the original demo loop. See [third-party notices](THIRD_PARTY.md) for external tools.
