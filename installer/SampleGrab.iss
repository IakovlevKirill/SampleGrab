[Setup]
#ifdef TestInstall
AppId={{9790858D-2AE8-471D-9F27-831FAD90071F}
CreateUninstallRegKey=no
#else
AppId={{BB6B3E29-9237-4720-96DD-55DAF48D8B54}
#endif
AppName=SampleGrab
AppVersion=1.5.1
AppPublisher=SampleGrab contributors
AppPublisherURL=https://github.com/IakovlevKirill/SampleGrab
AppSupportURL=https://github.com/IakovlevKirill/SampleGrab/issues
DefaultDirName={localappdata}\Programs\SampleGrab
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
DisableProgramGroupPage=yes
DisableDirPage=yes
ShowLanguageDialog=yes
UsePreviousLanguage=no
UsePreviousTasks=no
SetupIconFile=..\src\SampleGrab.ico
UninstallDisplayIcon={app}\SampleGrab.exe
OutputBaseFilename=SampleGrab-1.5.1-Windows-x64-Setup
OutputDir=..\build
Compression=lzma2
SolidCompression=yes
VersionInfoVersion=1.5.1.0
MinVersion=10.0

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[CustomMessages]
en.Network=Downloads from GitHub (about 180 MB) and media imports
ru.Network=Загрузка с GitHub (около 180 МБ) и импорт аудио
en.Proxy=Allow Setup and SampleGrab to use the Windows HTTP proxy
ru.Proxy=Разрешить установщику и SampleGrab использовать HTTP-прокси Windows
en.Direct=Leave unchecked for a direct connection. Windows settings stay unchanged.
ru.Direct=Без галочки подключение прямое. Настройки Windows не меняются.
en.Get=Preparing SampleGrab
ru.Get=Подготовка SampleGrab
en.Verify=Downloading and checking SHA-256
ru.Verify=Загрузка и проверка SHA-256
en.Error=Could not fetch or unpack this component. Check GitHub access and disk space, then retry.
ru.Error=Не удалось получить или распаковать компонент. Проверьте доступ к GitHub и место на диске, затем повторите.
en.Missing=Enable a manual HTTP proxy in Windows, or go back and select a direct connection.
ru.Missing=Включите HTTP-прокси в настройках Windows или вернитесь назад и выберите прямое соединение.
en.Hash=File verification failed. Check the packages folder or retry with a fresh download.
ru.Hash=Контрольная сумма не совпала. Проверьте папку packages или повторите загрузку.
en.Link=Create a desktop shortcut
ru.Link=Создать ярлык на рабочем столе
en.Start=Run SampleGrab
ru.Start=Запустить SampleGrab

[Tasks]
Name: "proxy"; Description: "{cm:Proxy}"; GroupDescription: "{cm:Network}"; Flags: unchecked
Name: "desktop"; Description: "{cm:Link}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\Fetch.exe"; Flags: dontcopy
Source: "..\build\SampleGrab.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\src\Neon Loop.wav"; DestDir: "{app}\tools"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\THIRD_PARTY.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README*.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\RELEASE.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\docs\*.png"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\docs\startup.gif"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "{tmp}\payload\yt-dlp.exe"; DestDir: "{app}\tools"; Flags: external ignoreversion; ExternalSize: 24000000
Source: "{tmp}\payload\deno.exe"; DestDir: "{app}\tools"; Flags: external ignoreversion; ExternalSize: 105000000
Source: "{tmp}\payload\ffmpeg.exe"; DestDir: "{app}\tools"; Flags: external ignoreversion; ExternalSize: 120000000
Source: "{tmp}\payload\ffprobe.exe"; DestDir: "{app}\tools"; Flags: external ignoreversion; ExternalSize: 120000000

[INI]
Filename: "{app}\preferences.ini"; Section: "SampleGrab"; Key: "Language"; String: "{language}"; Flags: uninsdeleteentry
Filename: "{app}\preferences.ini"; Section: "SampleGrab"; Key: "Proxy"; String: "{code:ProxyFlag}"; Flags: uninsdeleteentry

[UninstallDelete]
Type: files; Name: "{app}\preferences.ini"

#ifndef TestInstall
[Icons]
Name: "{userprograms}\SampleGrab"; Filename: "{app}\SampleGrab.exe"
Name: "{userdesktop}\SampleGrab"; Filename: "{app}\SampleGrab.exe"; Tasks: desktop

#endif
[Run]
Filename: "{app}\SampleGrab.exe"; Description: "{cm:Start}"; Flags: nowait postinstall skipifsilent

[Code]
var
  Stage: TOutputProgressWizardPage;
function ProxyFlag(Param: String): String;
begin
  if WizardIsTaskSelected('proxy') then Result := '1' else Result := '0';
end;

procedure InitializeWizard;
begin
  WizardForm.TasksList.Height := WizardForm.TasksList.Height - ScaleY(48);
  with TNewStaticText.Create(WizardForm) do begin
    Parent := WizardForm.SelectTasksPage;
    AutoSize := False;
    Left := WizardForm.TasksList.Left;
    Top := WizardForm.TasksList.Top + WizardForm.TasksList.Height + ScaleY(6);
    Width := WizardForm.TasksList.Width;
    Height := ScaleY(42);
    WordWrap := True;
    Caption := CustomMessage('Direct');
  end;
  Stage := CreateOutputProgressPage(CustomMessage('Get'), CustomMessage('Verify'));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Mode, Params, Tool: String;
  I, Code: Integer;
begin
  Result := '';
  ExtractTemporaryFile('Fetch.exe');
  if WizardIsTaskSelected('proxy') then Mode := 'proxy' else Mode := 'direct';
  Params := ExpandConstant('"{tmp}\payload" "{src}\packages" ') + Mode + ' ';
  Stage.Show;
  try
    for I := 0 to 2 do begin
      case I of
        0: Tool := 'yt-dlp';
        1: Tool := 'Deno';
        2: Tool := 'FFmpeg';
      end;
      Stage.SetText(Tool + '   (' + IntToStr(I+1) + '/3)',CustomMessage('Verify'));
      Stage.SetProgress(I,3);
      if not Exec(ExpandConstant('{tmp}\Fetch.exe'), Params + IntToStr(I), ExpandConstant('{tmp}'), SW_HIDE, ewWaitUntilTerminated, Code) then Code := 1;
      if Code <> 0 then begin
        case Code of
          2: Result := CustomMessage('Missing');
          3: Result := CustomMessage('Hash');
          else Result := CustomMessage('Error');
        end;
        Result := Tool + ' — ' + Result;
        Exit;
      end;
    end;
    Stage.SetProgress(3,3);
  finally
    Stage.Hide;
  end;
end;
