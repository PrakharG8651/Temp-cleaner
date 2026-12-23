@echo off
setlocal EnableExtensions DisableDelayedExpansion

:: Cross Platform Cleaner - Windows Temp Cleanup Script
:: Safely removes contents of %TEMP% and (when elevated) C:\Windows\Temp.
:: Does NOT delete the temp folders themselves or C:\Windows\Prefetch.

set "DRY_RUN=0"
set "AUTO_YES=0"
set "SHOW_HELP=0"
set "HAS_ARGS=0"
set "DELETED_FILES=0"
set "DELETED_DIRS=0"
set "SKIPPED_ITEMS=0"

:parse_args
if "%~1"=="" goto args_done
set "HAS_ARGS=1"
if /i "%~1"=="--dry-run" (set "DRY_RUN=1" & shift /1 & goto parse_args)
if /i "%~1"=="-n"        (set "DRY_RUN=1" & shift /1 & goto parse_args)
if /i "%~1"=="/dry-run"  (set "DRY_RUN=1" & shift /1 & goto parse_args)
if /i "%~1"=="--yes"     (set "AUTO_YES=1" & shift /1 & goto parse_args)
if /i "%~1"=="-y"        (set "AUTO_YES=1" & shift /1 & goto parse_args)
if /i "%~1"=="/y"        (set "AUTO_YES=1" & shift /1 & goto parse_args)
if /i "%~1"=="--help"    (set "SHOW_HELP=1" & shift /1 & goto parse_args)
if /i "%~1"=="-h"        (set "SHOW_HELP=1" & shift /1 & goto parse_args)
if /i "%~1"=="/?"        (set "SHOW_HELP=1" & shift /1 & goto parse_args)
echo Unknown option: %~1
echo Run "%~nx0 --help" for usage information.
exit /b 1

:args_done
if not "%SHOW_HELP%"=="1" goto start_cleanup
echo Usage: %~nx0 [options]
echo.
echo Removes temporary files inside:
echo   - %%TEMP%% (current user temp folder)
echo   - C:\Windows\Temp (when running as Administrator)
echo.
echo Options:
echo   --dry-run, -n   Show what would be removed without deleting anything
echo   --yes, -y       Skip confirmation prompt
echo   --help, -h      Show this help message
exit /b 0

:start_cleanup

echo ========================================
echo   Cross Platform Cleaner (Windows)
echo ========================================
if "%DRY_RUN%"=="1" echo [DRY RUN] No files or folders will be deleted.
echo.

:: Check Administrator privileges
set "IS_ADMIN=0"
net session >nul 2>&1
if not errorlevel 1 set "IS_ADMIN=1"

echo Targets:
if defined TEMP (
    echo   - %TEMP%
) else (
    echo   - %%TEMP%% ^(not set, will be skipped^)
)
if "%IS_ADMIN%"=="1" (
    echo   - %SystemRoot%\Temp
) else (
    echo   - %SystemRoot%\Temp ^(skipped - run as Administrator to clean^)
)
echo.

if "%AUTO_YES%"=="0" if "%DRY_RUN%"=="0" (
    choice /c YN /m "Proceed with cleanup"
    if errorlevel 2 (
        echo Cleanup cancelled.
        goto finish
    )
    echo.
)

if defined TEMP (
    call :clean_dir "%TEMP%"
)

if "%IS_ADMIN%"=="1" (
    if defined SystemRoot (
        call :clean_dir "%SystemRoot%\Temp"
    )
)

echo.
if "%DRY_RUN%"=="1" goto dry_run_summary
echo Cleanup complete!
echo Removed: %DELETED_FILES% file(s), %DELETED_DIRS% folder(s)
if %SKIPPED_ITEMS% gtr 0 echo Skipped: %SKIPPED_ITEMS% item(s) (in use or protected)
goto finish

:dry_run_summary
echo Dry run complete. No files were deleted.
echo Found: %DELETED_FILES% file(s), %DELETED_DIRS% folder(s) eligible for removal.

:finish
echo.
if "%AUTO_YES%"=="0" if "%HAS_ARGS%"=="0" pause
exit /b 0

:: ----------------------------------------------------------------------------
:: :clean_dir "path"
:: Deletes contents of the given directory without removing the directory
:: itself and without following top-level symlinks or junctions.
:: ----------------------------------------------------------------------------
:clean_dir
set "TARGET=%~f1"

:: Safety guards against empty, drive-root, or critical system paths
if not defined TARGET exit /b 0
if "%TARGET:~-1%"=="\" set "TARGET=%TARGET:~0,-1%"
if "%TARGET%"=="" exit /b 0
if "%TARGET:~1%"==":" (
    echo [SKIP] Refusing to clean drive root: %TARGET%
    exit /b 0
)
if /i "%TARGET%"=="%SystemRoot%" (
    echo [SKIP] Refusing to clean Windows directory: %TARGET%
    exit /b 0
)
if /i "%TARGET%"=="%USERPROFILE%" (
    echo [SKIP] Refusing to clean user profile directory: %TARGET%
    exit /b 0
)
if not exist "%TARGET%\" (
    echo [SKIP] Folder not found: %TARGET%
    exit /b 0
)

echo Cleaning: %TARGET%

:: Remove top-level regular files (skips reparse points/symlinks)
for /f "delims=" %%F in ('dir /b /a:-d-l "%TARGET%" 2^>nul') do (
    if "%DRY_RUN%"=="1" (
        echo   [would delete file] %TARGET%\%%F
        set /a DELETED_FILES+=1 >nul
    ) else (
        del /f /q /a:-s "%TARGET%\%%F" >nul 2>&1
        if exist "%TARGET%\%%F" (
            set /a SKIPPED_ITEMS+=1 >nul
        ) else (
            set /a DELETED_FILES+=1 >nul
        )
    )
)

:: Remove top-level regular subdirectories (skips junctions/symlinks)
for /f "delims=" %%D in ('dir /b /a:d-l "%TARGET%" 2^>nul') do (
    if "%DRY_RUN%"=="1" (
        echo   [would delete dir]  %TARGET%\%%D
        set /a DELETED_DIRS+=1 >nul
    ) else (
        rd /s /q "%TARGET%\%%D" >nul 2>&1
        if exist "%TARGET%\%%D\" (
            set /a SKIPPED_ITEMS+=1 >nul
        ) else (
            set /a DELETED_DIRS+=1 >nul
        )
    )
)

exit /b 0
