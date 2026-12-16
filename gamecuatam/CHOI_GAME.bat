@echo off
chcp 65001 >nul
title HUYỀN GIỚI – TU TIÊN KÝ (Godot Engine 4.4)
cd /d "%~dp0"
if exist "%~dp0engine\Godot_v4.4-stable_win64.exe" (
    start "" "%~dp0engine\Godot_v4.4-stable_win64.exe" --path "%~dp0."
) else (
    echo [!] Không tìm thấy engine\Godot_v4.4-stable_win64.exe. Hãy mở project.godot bằng Godot Engine 4.4!
    pause
)
