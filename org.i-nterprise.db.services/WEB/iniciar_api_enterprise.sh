#!/QOpenSys/pkgs/bin/bash
cd /home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.db.services/WEB

kill $(ps -ef | grep '[a]pi_enterprise.js' | awk '{print $2}') 2>/dev/null || true
nohup node api_enterprise.js > api_enterprise.log 2>&1 &
echo "API intERPrise (Node.js + RPG) iniciada en puerto 8089."
