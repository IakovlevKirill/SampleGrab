param([switch]$Test,[switch]$NoAudio,[switch]$Portable,[switch]$Fetch,[switch]$Proxy,[string]$Iscc)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
$fw="$env:windir\Microsoft.NET\Framework64\v4.0.30319"
$target=(New-Item -ItemType Directory -Force ..\build).FullName
$tools=(New-Item -ItemType Directory -Force ..\build\tools).FullName
Copy-Item 'Neon Loop.wav' $tools -Force
& "$fw\csc.exe" /target:exe /nologo /optimize+ /platform:x64 /codepage:65001 /r:System.IO.Compression.dll "/out:$target\Fetch.exe" ..\installer\Fetch.cs Language.cs Audio.cs Analysis.cs
if($LASTEXITCODE){throw 'Dependency helper build failed'}
if($Fetch -or $Portable){
    $mode=if($Proxy){'proxy'}else{'direct'}
    & "$target\Fetch.exe" $tools "$target\packages" $mode all
    if($LASTEXITCODE){throw "Dependency failure $LASTEXITCODE"}
}
$common=@('/nologo','/optimize+','/platform:x64','/codepage:65001',"/r:$fw\WPF\PresentationFramework.dll","/r:$fw\WPF\PresentationCore.dll","/r:$fw\WPF\WindowsBase.dll","/r:$fw\System.Xaml.dll",'/resource:Main.xaml,Main.xaml','/resource:Signal.png,Signal.png','/r:System.IO.Compression.dll','/r:System.IO.Compression.FileSystem.dll','Update.cs','/r:System.Web.Extensions.dll','History.cs','Opening.cs','Audio.cs','Analysis.cs','Language.cs','Wave.cs','Settings.cs','App.cs')
& "$fw\csc.exe" /target:winexe /win32icon:SampleGrab.ico "/out:$target\SampleGrab.exe" @common
if($LASTEXITCODE){throw 'Build failed'}
if($Test){
 & "$fw\csc.exe" /target:exe /nologo /optimize+ /platform:x64 /codepage:65001 "/out:$target\check.exe" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll Update.cs /r:System.Web.Extensions.dll History.cs Check.cs Language.cs Audio.cs Analysis.cs
 if($LASTEXITCODE){throw 'Unit test build failed'}
 & "$target\check.exe"
 if($LASTEXITCODE){throw 'Unit tests failed'}
 & "$fw\csc.exe" /target:exe /main:UiTest "/out:$target\ui-test.exe" @common UiTest.cs
 if($LASTEXITCODE){throw 'Test build failed'}
 Set-Location $target
 $audioArgs=@()
 if($NoAudio){$audioArgs+='--no-audio'}
 .\ui-test.exe en @audioArgs
 if($LASTEXITCODE){throw 'English UI test failed'}
 Copy-Item sample.png ..\docs\en.png -Force
 .\ui-test.exe ru @audioArgs
 if($LASTEXITCODE){throw 'Russian UI test failed'}
 Copy-Item sample.png ..\docs\ru.png -Force
 Set-Location $PSScriptRoot
}
if($Iscc){
 & $Iscc /Qp ..\installer\SampleGrab.iss
 if($LASTEXITCODE){throw 'Installer build failed'}
}
if($Portable){
 $stage=(New-Item -ItemType Directory -Force "$target\portable\SampleGrab").FullName
 $dest=(New-Item -ItemType Directory -Force "$stage\tools").FullName
 Copy-Item "$target\SampleGrab.exe","$PSScriptRoot\..\LICENSE","$PSScriptRoot\..\THIRD_PARTY.md" $stage -Force
 foreach($file in 'Neon Loop.wav','ffmpeg.exe','ffprobe.exe','yt-dlp.exe','deno.exe'){
  Copy-Item "$tools\$file" $dest -Force
 }
 $version=[Reflection.AssemblyName]::GetAssemblyName("$target\SampleGrab.exe").Version.ToString(3)
 Compress-Archive -Path $stage -DestinationPath "$target\SampleGrab-$version-Windows-x64.zip" -Force
}
} finally { Pop-Location }
