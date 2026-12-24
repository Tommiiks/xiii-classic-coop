@echo off
rem Rebuilds Coop.u after a change to the .uc files: isolated temporary folder, stubs in place of
rem the packages without sources, real package names put back at the end.
rem Writes only Coop.u in this folder: no game file is touched.
setlocal
for %%I in ("%~dp0..") do set G=%%~fI& if not exist "%%~fI\system\UCC.exe" set G=C:\Program Files (x86)\Steam\steamapps\common\XIII - Classic
set B=%TEMP%\coop_build
rmdir /s /q "%B%" 2>nul
mkdir "%B%\System" "%B%\Coop\Classes" "%B%\XIIJ\Classes" "%B%\XIDStub\Classes" "%B%\XIDCinJ\Classes" "%B%\IpDrv\Classes" "%B%\GUI\Classes" "%B%\XIDInterf\Classes"
copy /y "%G%\system\*.dll" "%B%\System\" >nul
for %%F in (UCC.exe core.u engine.u editor.u Default.ini DefUser.ini) do copy /y "%G%\system\%%F" "%B%\System\" >nul
copy /y "%~dp0Classes\*.uc" "%B%\Coop\Classes\" >nul
copy /y "%~dp0Stub\XIII\*.uc" "%B%\XIIJ\Classes\" >nul
copy /y "%~dp0Stub\XIDPawn\*.uc" "%B%\XIDStub\Classes\" >nul
copy /y "%~dp0Stub\XIDCine\*.uc" "%B%\XIDCinJ\Classes\" >nul
copy /y "%~dp0Stub\IpDrv\*.uc" "%B%\IpDrv\Classes\" >nul
copy /y "%~dp0Stub\GUI\*.uc" "%B%\GUI\Classes\" >nul
copy /y "%~dp0Stub\XIDInterf\*.uc" "%B%\XIDInterf\Classes\" >nul
copy /y "%~dp0Stub\build.ini" "%B%\System\" >nul
cd /d "%B%\System"
"%B%\System\UCC.exe" Editor.MakeCommandlet ini=build.ini
if not exist Coop.u (
    echo COMPILE ERROR: see %B%\System\UCC.log
    exit /b 1
)
powershell -NoProfile -Command "$e=[Text.Encoding]::GetEncoding(28591); [IO.File]::WriteAllBytes('%~dp0Coop.u', $e.GetBytes($e.GetString([IO.File]::ReadAllBytes('%B%\System\Coop.u')).Replace('XIIJ','XIII').Replace('XIDStub','XIDPawn').Replace('XIDCinJ','XIDCine')))"
echo OK: Coop.u updated.
