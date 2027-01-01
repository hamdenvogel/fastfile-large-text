@echo off
rem Compila um teste e deixa o .exe em tests\i18ndump. Nao roda nada.
rem   tools\build_test.cmd DiffPanelTest
rem O fonte pode estar em tests\agent ou em tests\i18ndump.
setlocal
if "%~1"=="" (
  echo Uso: %~nx0 NomeDoTeste
  exit /b 2
)
set T=%~n1
cd /d "%~dp0..\tests\i18ndump"
set F=..\agent\%T%.dpr
if not exist "%F%" set F=%T%.dpr
if not exist "%F%" (
  echo %T%.dpr nao existe em tests\agent nem em tests\i18ndump.
  exit /b 2
)
call "%ProgramFiles(x86)%\Embarcadero\Studio\21.0\bin\rsvars.bat"
if errorlevel 1 exit /b 1
rem Uma pasta por teste: varios podem ser compilados ao mesmo tempo.
set O=%TEMP%\fastfile_tests\dcu\%T%
if not exist "%O%" mkdir "%O%"
set S=..\..\src;..\..\src\FastMM4-master;..\..\src\FastCode.Libraries-0.6.4;..\..\..\acnt_reg;..\..\..\Findfile
set NS=Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;System;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. "-NU%O%" "%F%" > "%O%\build.log" 2>&1
if errorlevel 1 (
  findstr /c:" Error:" /c:"Fatal:" "%O%\build.log"
  echo %T%: nao compilou. Registro: %O%\build.log
  exit /b 1
)
echo %T%: compilado.
