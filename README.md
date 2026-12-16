# SampleGrab

**[Releases](https://github.com/IakovlevKirill/SampleGrab/releases/latest) · [Инструкция на русском](README.ru.md)**

Cut a sample from a local recording, YouTube video or SoundCloud track. Loop it, adjust the cut, then drag the clip into the FL Studio Playlist or Sampler. SampleGrab runs in its own window on Windows 10/11 x64 and macOS 13 or later on Apple Silicon.

## Download 1.4.0

| System | File | How to run |
| --- | --- | --- |
| Windows 10/11 x64 | [Setup EXE](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SampleGrab-1.4.0-Windows-x64-Setup.exe) | Choose a language and optional proxy. Setup downloads the tools from GitHub |
| Windows 10/11 x64 | [Portable ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SampleGrab-1.4.0-Windows-x64.zip) | Extract the whole folder and run `SampleGrab.exe` alongside the `tools` folder |
| macOS 13+, Apple Silicon (M1 or newer) | [App ZIP](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SampleGrab-1.4.0-macOS-arm64.zip) | Unzip and move `SampleGrab.app` to Applications |

[SHA-256 checksums](https://github.com/IakovlevKirill/SampleGrab/releases/download/v1.4.0/SHA256SUMS.txt) · [Release notes](https://github.com/IakovlevKirill/SampleGrab/releases/tag/v1.4.0) · [Third-party tools](THIRD_PARTY.md)

Both ZIPs include the demo and tools for offline use. Windows requires .NET Framework 4.8. The Windows build is unsigned. The Mac app is ad hoc signed without Apple notarization. macOS may block a downloaded copy. Intel Macs are unsupported.

## Editor

| Windows | macOS |
| --- | --- |
| [![Windows waveform selection](docs/en.png)](docs/en.png) | [![macOS waveform selection](docs/macOS-en.png)](docs/macOS-en.png) |

<details>
<summary>Preview the startup animation</summary>

![Binary waveform and dotted equalizer](docs/startup.gif)

The intro lasts 1.5 seconds. Click or press a key to skip it. The app respects system settings for reduced motion.

</details>

On Mac, pinch to zoom and scroll horizontally to pan. **⌘O** opens a file and **⌘S** saves a selection.

## Make a four-second sample

1. Select **Try the demo**. For a YouTube or SoundCloud link, paste the URL and click **Find** or press **Enter**. For audio or video on your computer, click **Open file** or drop it on the window.
2. Drag across the waveform or set **Start** to `00:02.000` and **End** to `00:06.000`. Press **Space** to preview the loop.
3. Choose **WAV** for stereo 16-bit PCM at 44.1 kHz, or **MP3** for 320 kbps. Preview volume and mute leave the export unchanged.
4. Hold the **Drag into FL Studio** bar and drop it in the Playlist or Sampler. For long clips, wait for the export to finish before releasing the mouse. The pin keeps SampleGrab on top.
5. The clip stays in **Music → SampleGrab**. **Save** writes to the same folder. Click the folder icon to find it. Keep the file there while your project references it.

| Control | Action |
| --- | --- |
| Wheel over waveform / Shift + wheel | Zoom / scroll horizontally |
| Wheel over Start or End / Shift + wheel | Adjust by 10 ms / 1 ms |
| Speaker / wheel over slider | Mute or restore / adjust by 5% |
| Full track | Reset selection and zoom |
| Esc | Cancel the current operation |

## Network and troubleshooting

- The proxy option is off by default. Click the proxy label at the bottom right to change it. With permission, SampleGrab reads the manual system HTTP proxy on each import. Use an HTTP endpoint without credentials. PAC scripts are unsupported. An unavailable proxy stops the request. System settings remain unchanged.
- Online import contacts the source platform. No account login, browser cookies or analytics are required. Use only material you are allowed to download and reuse. Sites can restrict access or change their formats.
- Import downloads the track before trimming. Limits are two hours and 512 MB per download. Allow about 11 MB of temporary PCM storage per minute. For Windows error 10048, let the retries finish, then wait a minute if needed. Hover over the status for details.
- If dragging fails, run both programs without elevation or drag the saved WAV from Finder or Explorer. If playback is silent, check mute and the default audio device.
- Remove the extracted app or directory to uninstall. For the Windows installer, use **Installed apps**. Exported samples and the preview volume in `%LOCALAPPDATA%\SampleGrab` are retained.

## Build from source

### macOS

Use an Apple Silicon Mac with Xcode Command Line Tools and Swift 5.7 or later. From the repository root run

```bash
./macOS/build.sh --test
./macOS/build.sh
```

The first command tests both languages, muted playback and exports using the demo. It requires an audio output. The second creates `build/macOS-arm64/SampleGrab.app` and a ZIP under `build/`. The initial build downloads the tools, checks their SHA-256 digests and caches them under `build/packages/macOS/`.

### Windows

Use Windows x64, PowerShell and .NET Framework 4.8. The build uses the Windows C# compiler. From the repository root run

```powershell
.\src\build.ps1 -Fetch -Test -Portable
```

Add `-Proxy` to use the Windows proxy for dependency downloads. For offline builds place the three packages in `build\packages`. Use `-NoAudio` to skip playback checks on machines without audio hardware. The `-Portable` flag packages the app and tools into a ZIP. The app is written to `build\SampleGrab.exe`. The UI tests use a Windows audio device and briefly play the demo. Use the plain build command without switches to compile only.

Install Inno Setup 6.7.3 with Russian language support to build the installer.

```powershell
.\src\build.ps1 -Iscc 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
```

The [MIT license](LICENSE) covers SampleGrab and the original demo loop. See [third-party notices](THIRD_PARTY.md) for external tools.
