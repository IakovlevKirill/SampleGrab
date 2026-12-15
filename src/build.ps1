param([switch]$Test,[switch]$Fetch,[switch]$Proxy,[string]$Iscc)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
$fw="$env:windir\Microsoft.NET\Framework64\v4.0.30319"
$target=(New-Item -ItemType Directory -Force ..\build).FullName
$tools=(New-Item -ItemType Directory -Force ..\build\tools).FullName
Copy-Item 'Neon Loop.wav' $tools -Force
& "$fw\csc.exe" /target:exe /nologo /optimize+ /platform:x64 /codepage:65001 /r:System.IO.Compression.dll "/out:$target\Fetch.exe" ..\installer\Fetch.cs Language.cs Audio.cs
if($LASTEXITCODE){throw 'Dependency helper build failed'}
if($Fetch){
    $mode=if($Proxy){'proxy'}else{'direct'}
    & "$target\Fetch.exe" $tools "$target\packages" $mode all
    if($LASTEXITCODE){throw "Dependency failure $LASTEXITCODE"}
}
$common=@('/nologo','/optimize+','/platform:x64','/codepage:65001',"/r:$fw\WPF\PresentationFramework.dll","/r:$fw\WPF\PresentationCore.dll","/r:$fw\WPF\WindowsBase.dll","/r:$fw\System.Xaml.dll",'/resource:Main.xaml,Main.xaml','Audio.cs','Language.cs','Wave.cs','App.cs')
& "$fw\csc.exe" /target:winexe /win32icon:SampleGrab.ico "/out:$target\SampleGrab.exe" @common
if($LASTEXITCODE){throw 'Build failed'}
if($Iscc){
 & $Iscc /Qp ..\installer\SampleGrab.iss
 if($LASTEXITCODE){throw 'Installer build failed'}
}
if($Test){
 & "$fw\csc.exe" /target:exe /nologo /optimize+ /platform:x64 /codepage:65001 "/out:$target\check.exe" Check.cs Language.cs Audio.cs
 if($LASTEXITCODE){throw 'Unit test build failed'}
 & "$target\check.exe"
 if($LASTEXITCODE){throw 'Unit tests failed'}
 & "$fw\csc.exe" /target:exe /main:UiTest "/out:$target\ui-test.exe" @common UiTest.cs
 if($LASTEXITCODE){throw 'Test build failed'}
 Set-Location $target
 .\ui-test.exe en
 if($LASTEXITCODE){throw 'English UI test failed'}
 Copy-Item sample.png ..\docs\en.png -Force
 .\ui-test.exe ru
 if($LASTEXITCODE){throw 'Russian UI test failed'}
 Copy-Item sample.png ..\docs\ru.png -Force
}
} finally { Pop-Location }
