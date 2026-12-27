@echo off
rem HardwareInfo - one-click build script (Delphi 7 / dcc32 15.0)
rem Produces a standalone HardwareInfo.exe (no runtime BPL dependencies).
cd /d "%~dp0"

set "DCC=D:\Program Files (x86)\Borland\Delphi7\Bin\dcc32.exe"
set "W11=D:\Program Files (x86)\Borland\Delphi7\Components\W11"
set "CNG=D:\APP\delphi\cnvcl\Source\Graphic"
set "CNC=D:\APP\delphi\cnvcl\Source\Common"
set "ST=D:\APP\delphi\SplitTimeEditPackages\Delphi7"

"%DCC%" -Q -B -O+ -U"%W11%" -U"%CNG%" -U"%CNC%" -I"%CNC%;%CNG%" -U"%ST%" HardwareInfo.dpr
if errorlevel 1 (
  echo Build FAILED.
  exit /b 1
)
echo Build OK: HardwareInfo.exe
