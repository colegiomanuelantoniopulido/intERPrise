#!/bin/bash
LIB="JOSEGARCI1"
EX="/home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.example"
DB="/home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.db.services"

setccsid 819 "$EX"/SRCSRV/*.RPGLEM "$DB"/SRCSRV/*.RPGLEM "$DB"/SRCSRV/*.BND "$EX"/SRCCPY/*.CPYBK "$DB"/SRCCPY/*.CPYBK 2>/dev/null || true

qsh -c "
liblist -a $LIB
for f in $EX/SRCCPY/*.CPYBK $DB/SRCCPY/*.CPYBK; do
  [ -f \"\$f\" ] || continue
  base=\$(basename \"\$f\" .CPYBK)
  system \"CPYFRMSTMF FROMSTMF('\$f') TOMBR('/QSYS.LIB/$LIB.LIB/SRCCPY.FILE/\${base}.MBR') MBROPT(*REPLACE)\" >/dev/null 2>&1
done

for m in 01 02 04; do
  system \"CRTRPGMOD MODULE($LIB/ERRSRV§\$m) SRCSTMF('$EX/SRCSRV/ERRSRV@\$m.RPGLEM') OPTION(*EVENTF) DBGVIEW(*SOURCE)\" | grep -E \"Module|CPF|severity\"
done

system 'CRTSRVPGM SRVPGM($LIB/ERRSRV§§) MODULE($LIB/ERRSRV§01 $LIB/ERRSRV§02 $LIB/ERRSRV§03 $LIB/ERRSRV§04 $LIB/ERRSRV§05) SRCSTMF(\"$DB/SRCSRV/ERRSRV$$.BND\")'
"
