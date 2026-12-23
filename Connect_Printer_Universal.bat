@echo off
title VOLKGAARD TECH - Universal Printer Connector (All Models)
color 0B

cls
echo ==========================================================================
echo    VOLKGAARD TECH : CONNECT ANY SHARED PRINTER (ALL MODELS / WINDOWS)
echo ==========================================================================
echo.
set /p SERVER_NAME=1. Server Name (PC name sharing the printer) : 
set /p SHARE_NAME=2. Printer Share Name : 
set /p PRINT_USER=3. Username (Leave blank for printshare) : 
if "%PRINT_USER%"=="" set PRINT_USER=%SERVER_NAME%\printshare
set /p PRINT_PASS=4. Password (Leave blank for 123456) : 
if "%PRINT_PASS%"=="" set PRINT_PASS=123456

echo.
echo --------------------------------------------------------------------------
echo   [1] Connect Standard Printer (Word / Excel / PDF / All Brands)
echo   [2] Connect via LPT2 Port (Dot Matrix / Accounting Programs)
echo   [X] Cancel / Exit
echo --------------------------------------------------------------------------
set /p MODE=Select mode [1], [2], or [X]: 

if /i "%MODE%"=="X" (
    color 0C
    echo.
    echo [CANCEL] Operation cancelled.
    timeout /t 2 >nul
    exit /b
)

if "%MODE%"=="1" (
    echo.
    echo Connecting to \\%SERVER_NAME%\%SHARE_NAME% ...
    net use \\%SERVER_NAME%\%SHARE_NAME% /user:%PRINT_USER% %PRINT_PASS% /persistent:yes
    start \\%SERVER_NAME%\%SHARE_NAME%
    color 0A
    echo [OK] Standard printer connected successfully!
) else if "%MODE%"=="2" (
    echo.
    echo Removing old LPT2 mapping...
    net use LPT2 /delete /y >nul 2>&1
    echo Mapping LPT2 to \\%SERVER_NAME%\%SHARE_NAME% ...
    net use LPT2: \\%SERVER_NAME%\%SHARE_NAME% /user:%PRINT_USER% %PRINT_PASS% /persistent:yes
    echo TEST > LPT2
    color 0A
    echo [OK] Connected and sent TEST print to LPT2!
) else (
    color 0C
    echo [ERROR] Invalid selection.
)

echo.
pause