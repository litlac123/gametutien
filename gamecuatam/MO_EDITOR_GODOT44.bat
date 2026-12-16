@echo off
chcp 65001 >nul
title GODOT 4.4 EDITOR — HUYỀN GIỚI – TU TIÊN KÝ
cd /d "%~dp0"
if exist "%~dp0engine\Godot_v4.4-stable_win64.exe" (
    start "" "%~dp0engine\Godot_v4.4-stable_win64.exe" --editor --path "%~dp0."
) else (
    echo [!] Không tìm thấy engine\Godot_v4.4-stable_win64.exe. Hãy mở project.godot bằng Godot Engine 4.4!
    pause
)
