@echo off
title Tunel SSH - Proyecto Envoltura IBM i (Puerto 8090)
echo Conectando a PUB400 y abriendo tunel en puerto 8090...

:: Abre %~dp0visor_clientes.html en segundo plano tras 15 segundos (mientras pones tu clave)
start /b "" cmd /c "timeout /t 15 /nobreak >nul && start "" "%~dp0visor_clientes.html""

:: Mata solo procesos node previos y mantiene abierto el tunel SSH en puerto 8090
ssh -t -o ServerAliveInterval=30 -p 2222 -L 8090:localhost:8090 josegarci@pub400.com "bash -c 'ps -ef | grep \"node api_envoltura.js\" | grep -v grep | grep -v bash | awk \"{print \$2}\" | xargs kill -9 2>/dev/null || true; cd /home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.example/SRCOBJ/ENVOLTURA && node api_envoltura.js'"
pause
