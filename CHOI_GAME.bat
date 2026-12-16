@echo off
chcp 65001 >nul
title Huyen Thoai San Quai - Local Server
echo Dang khoi dong Huyen Thoai San Quai tai http://localhost:8765 ...
start "" "http://localhost:8765"
python -m http.server 8765 --directory "%~dp0"
