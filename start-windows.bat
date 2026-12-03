@echo off
setlocal
title Aurora Noel - Local Preview
cd /d "%~dp0"

where powershell >nul 2>nul
if errorlevel 1 (
  echo PowerShell not found. Please serve this folder with any static web server
  echo and open http://127.0.0.1:8083/ in your browser.
  pause
  exit /b 1
)

powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1"

if errorlevel 1 pause
