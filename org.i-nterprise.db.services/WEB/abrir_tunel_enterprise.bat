@echo off
title Tunel SSH PUB400 - intERPrise (Puerto 8089)
echo Conectando a PUB400 e iniciando API intERPrise en puerto 8089...
echo Ingresa tu contrasena de josegarci y deja esta ventana abierta.
echo.

start /b "" cmd /c "timeout /t 12 /nobreak >nul && start "" "%~dp0visor_tablas.html""

ssh -t -o ServerAliveInterval=30 -p 2222 -L 8089:localhost:8089 josegarci@pub400.com "bash /home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.db.services/WEB/iniciar_api_enterprise.sh && sleep 86400"

pause
