@echo off
title XIII co-op - bridge running
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Windows\Bridge.ps1" -StartServer
pause
