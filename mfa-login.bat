@echo off
REM
REM MFA Authentication Login Script for Windows
REM Usage: call scripts_mfa-login.bat
REM

setlocal enabledelayedexpansion

if "%AWS_PROFILE%"=="" (
    set "AWS_PROFILE=default"
) else (
    set "AWS_PROFILE=%AWS_PROFILE%"
)

if "%AWS_SESSION_DURATION%"=="" (
    set "AWS_SESSION_DURATION=3600"
) else (
    set "AWS_SESSION_DURATION=%AWS_SESSION_DURATION%"
)

echo === AWS MFA Authentication ===
echo.
echo =============================================================
echo  IMPORTANT: Run this script with:
echo.
echo     call scripts_mfa-login.bat
echo =============================================================
echo.

REM Prompt for MFA device ARN
set /p "MFA_ARN=Enter your MFA device ARN: "

if "%MFA_ARN%"=="" (
    echo Error: MFA device ARN is required.
    echo Example: arn:aws:iam::123456789012:mfa/your-username
    endlocal
    exit /b 1
)

REM Get MFA code
set /p "MFA_CODE=Enter MFA code: "

if "%MFA_CODE%"=="" (
    echo Error: MFA code is required.
    endlocal
    exit /b 1
)

echo Retrieving credentials...

REM Get region from profile
for /f "tokens=*" %%a in ('aws configure get region --profile %AWS_PROFILE%') do set "REGION=%%a"
if "%REGION%"=="" set "REGION=ap-northeast-1"

REM Create temp file for credentials
set "TEMP_FILE=%TEMP%_aws_creds_%RANDOM%.json"

REM Get session token
aws sts get-session-token --profile %AWS_PROFILE% --duration-seconds %AWS_SESSION_DURATION% --serial-number %MFA_ARN% --token-code %MFA_CODE% --region %REGION% > "%TEMP_FILE%" 2>&1

if %ERRORLEVEL% neq 0 (
    echo Error: Authentication failed.
    type "%TEMP_FILE%"
    del "%TEMP_FILE%" 2>nul
    endlocal
    exit /b 1
)

REM Parse credentials using PowerShell
for /f "tokens=*" %%a in ('powershell -NoProfile -Command "(Get-Content '%TEMP_FILE%' | ConvertFrom-Json).Credentials.AccessKeyId"') do set "ACCESS_KEY=%%a"
for /f "tokens=*" %%a in ('powershell -NoProfile -Command "(Get-Content '%TEMP_FILE%' | ConvertFrom-Json).Credentials.SecretAccessKey"') do set "SECRET_KEY=%%a"
for /f "tokens=*" %%a in ('powershell -NoProfile -Command "(Get-Content '%TEMP_FILE%' | ConvertFrom-Json).Credentials.SessionToken"') do set "SESSION_TOKEN=%%a"
for /f "tokens=*" %%a in ('powershell -NoProfile -Command "(Get-Content '%TEMP_FILE%' | ConvertFrom-Json).Credentials.Expiration"') do set "EXPIRATION=%%a"

REM Clean up temp file
del "%TEMP_FILE%" 2>nul

REM End local scope and set environment variables globally
endlocal & (
  set "AWS_ACCESS_KEY_ID=%ACCESS_KEY%"
  set "AWS_SECRET_ACCESS_KEY=%SECRET_KEY%"
  set "AWS_SESSION_TOKEN=%SESSION_TOKEN%"
  set "AWS_DEFAULT_REGION=%REGION%"
  set "AWS_PROFILE="
)

echo.
echo Authentication successful!
echo Region: %AWS_DEFAULT_REGION%
echo Expiration: %EXPIRATION%
echo.
echo Available commands:
echo   aws s3 ls
echo   aws ec2 describe-instances
echo   aws sts get-caller-identity
echo.
