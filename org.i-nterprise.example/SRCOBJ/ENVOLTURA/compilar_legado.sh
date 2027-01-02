#!/QOpenSys/pkgs/bin/bash

REPO="/home/JOSEGARCI/rpgle_repo/intERPrise"
BASE="$REPO/org.i-nterprise.example"
LIB="JOSEGARCI1"

# Añadir JOSEGARCI1 a la lista de bibliotecas de la sesión PASE
liblist -a "$LIB" 2>/dev/null || true

# 1. Crear archivo fuente tradicional SRCCPY (priorizando $BASE/SRCCPY al final)
system "DLTF FILE($LIB/SRCCPY)" 2>/dev/null || true
system "CRTSRCPF FILE($LIB/SRCCPY) RCDLEN(132)"

for dir in "$REPO/org.i-nterprise.ui.services" "$REPO/org.i-nterprise.db.services" "$REPO/org.i-nterprise.transport.services" "$BASE/SRCCPY"; do
  find "$dir" -type f -name "*.CPYBK" | while read -r f; do
    tr -d '\r' < "$f" | fold -w 100 > /tmp/cpy_tmp.txt
    nombre=$(basename "$f" .CPYBK | sed 's/#$//' | tr '@' '§')
    system "CPYFRMSTMF FROMSTMF('/tmp/cpy_tmp.txt') TOMBR('/QSYS.LIB/${LIB}.LIB/SRCCPY.FILE/${nombre}.MBR') MBROPT(*REPLACE) CVTDTA(*AUTO) ENDLINFMT(*ALL)" >/dev/null 2>&1
  done
done

# 2. Limpiar CRLF (\r) y normalizar CCSID 819 en los fuentes RPG y BND
find "$BASE" -type f \( -name "*.RPG*" -o -name "*.BND" \) | while read -r f; do
  tr -d '\r' < "$f" > "${f}.tmp" && mv -f "${f}.tmp" "$f"
  setccsid 819 "$f"
done

# 3. Compilar los 5 módulos de ERRSRV y enlazar ERRSRV§§
for i in 01 02 03 04 05; do
  system "CRTRPGMOD MODULE($LIB/ERRSRV§${i}) SRCSTMF('$BASE/SRCSRV/ERRSRV@${i}.RPGLEM')"
done

system "CRTSRVPGM SRVPGM($LIB/ERRSRV§§) MODULE($LIB/ERRSRV§01 $LIB/ERRSRV§02 $LIB/ERRSRV§03 $LIB/ERRSRV§04 $LIB/ERRSRV§05) EXPORT(*SRCFILE) SRCSTMF('$BASE/SRCSRV/ERRSRV\$\$.BND')"
system "ADDBNDDIRE BNDDIR($LIB/EXPSRV) OBJ(($LIB/ERRSRV§§ *SRVPGM))"
