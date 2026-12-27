#!/QOpenSys/pkgs/bin/bash
cd /home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.db.services/WEB

cat << 'EOF' > api_enterprise.js
const http = require('http');
const db = require('idb-connector');

const PORT = 8089;

function ejecutarSQL(sql) {
  return new Promise((resolve, reject) => {
    const conn = new db.dbconn();
    conn.conn('*LOCAL');
    const stmt = new db.dbstmt(conn);
    stmt.exec(sql, (res, err) => {
      stmt.close();
      conn.disconn();
      conn.close();
      if (err) reject(err);
      else resolve(res || []);
    });
  });
}

const esc = val => String(val || '').trim().replace(/'/g, "''");

function leerBody(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', chunk => body += chunk);
    req.on('end', () => {
      try {
        resolve(body ? JSON.parse(body) : {});
      } catch (e) {
        reject(new Error('JSON invalido en la peticion'));
      }
    });
  });
}

const server = http.createServer(async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    return res.end();
  }

  const urlObj = new URL(req.url, `http://localhost:${PORT}`);
  const tabla = (urlObj.searchParams.get('tabla') || 'CUSMSTF').toUpperCase().replace(/[^A-Z0-9_]/g, '');

  // GET /api/estructura -> Diccionario de datos Db2
  if (req.method === 'GET' && urlObj.pathname === '/api/estructura') {
    try {
      const cols = await ejecutarSQL(`
        SELECT ORDINAL_POSITION AS POS,
               SYSTEM_COLUMN_NAME AS CAMPO_RPG,
               COLUMN_NAME AS NOMBRE_SQL,
               DATA_TYPE AS TIPO,
               LENGTH AS LONGITUD,
               COALESCE(NUMERIC_SCALE, 0) AS DECIMALES,
               COALESCE(COLUMN_TEXT, '') AS DESCRIPCION
          FROM QSYS2.SYSCOLUMNS
         WHERE TABLE_SCHEMA = 'JOSEGARCI1'
           AND TABLE_NAME = '${tabla}'
         ORDER BY ORDINAL_POSITION
      `);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(cols));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // GET /api/datos -> Registros de la tabla seleccionada
  if (req.method === 'GET' && urlObj.pathname === '/api/datos') {
    try {
      const rows = await ejecutarSQL(`SELECT * FROM JOSEGARCI1.${tabla} FETCH FIRST 100 ROWS ONLY`);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(rows));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // GET /api/vendedores -> Lista de vendedores activos en REPMSTF para el selector
  if (req.method === 'GET' && urlObj.pathname === '/api/vendedores') {
    try {
      const reps = await ejecutarSQL(`SELECT REPCDE, REPNME FROM JOSEGARCI1.REPMSTF ORDER BY REPCDE`);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(reps));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // POST /api/clientes -> Agregar nuevo cliente (Misma logica que cusAgregar en CUSSRV)
  if (req.method === 'POST' && urlObj.pathname === '/api/clientes') {
    try {
      const d = await leerBody(req);
      const custno = parseInt(d.CUSTNO, 10);
      const repcde = parseInt(d.REPCDE, 10);

      if (!custno || custno <= 0) {
        res.writeHead(400, { 'Content-Type': 'application/json' });
        return res.end(JSON.stringify({ error: 'El codigo de cliente (CUSTNO) debe ser mayor a 0.' }));
      }

      const dup = await ejecutarSQL(`SELECT COUNT(*) AS TOTAL FROM JOSEGARCI1.CUSMSTF WHERE CUSTNO = ${custno}`);
      if (Number(dup[0].TOTAL) > 0) {
        res.writeHead(400, { 'Content-Type': 'application/json' });
        return res.end(JSON.stringify({ error: `El cliente ${custno} ya existe en CUSMSTF.` }));
      }

      const rep = await ejecutarSQL(`SELECT COUNT(*) AS TOTAL FROM JOSEGARCI1.REPMSTF WHERE REPCDE = ${repcde}`);
      if (Number(rep[0].TOTAL) === 0) {
        res.writeHead(400, { 'Content-Type': 'application/json' });
        return res.end(JSON.stringify({ error: `El vendedor ${repcde} no existe en REPMSTF.` }));
      }

      const strdte = esc(d.STRDTE) || new Date().toISOString().slice(0, 10);

      await ejecutarSQL(`
        INSERT INTO JOSEGARCI1.CUSMSTF (
          CUSTNO, RECSTS, CUSNME, ADRLN1, ADRLN2, ADRLN3,
          PSTCDE, STRDTE, PHONEN, REPCDE, USERID
        ) VALUES (
          ${custno}, '${esc(d.RECSTS || 'AC').toUpperCase()}', '${esc(d.CUSNME).toUpperCase()}',
          '${esc(d.ADRLN1).toUpperCase()}', '${esc(d.ADRLN2).toUpperCase()}', '${esc(d.ADRLN3).toUpperCase()}',
          '${esc(d.PSTCDE)}', '${strdte}', '${esc(d.PHONEN)}', ${repcde}, '${esc(d.USERID || 'JOSEGARCI').toUpperCase()}'
        ) WITH NONE
      `);

      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ ok: true, mensaje: 'Cliente agregado correctamente.' }));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // PUT /api/clientes -> Actualizar cliente existente (Misma logica que cusActualizar en CUSSRV)
  if (req.method === 'PUT' && urlObj.pathname === '/api/clientes') {
    try {
      const d = await leerBody(req);
      const custno = parseInt(d.CUSTNO, 10);
      const repcde = parseInt(d.REPCDE, 10);

      const rep = await ejecutarSQL(`SELECT COUNT(*) AS TOTAL FROM JOSEGARCI1.REPMSTF WHERE REPCDE = ${repcde}`);
      if (Number(rep[0].TOTAL) === 0) {
        res.writeHead(400, { 'Content-Type': 'application/json' });
        return res.end(JSON.stringify({ error: `El vendedor ${repcde} no existe en REPMSTF.` }));
      }

      await ejecutarSQL(`
        UPDATE JOSEGARCI1.CUSMSTF
           SET RECSTS = '${esc(d.RECSTS || 'AC').toUpperCase()}',
               CUSNME = '${esc(d.CUSNME).toUpperCase()}',
               ADRLN1 = '${esc(d.ADRLN1).toUpperCase()}',
               ADRLN2 = '${esc(d.ADRLN2).toUpperCase()}',
               ADRLN3 = '${esc(d.ADRLN3).toUpperCase()}',
               PSTCDE = '${esc(d.PSTCDE)}',
               STRDTE = '${esc(d.STRDTE)}',
               PHONEN = '${esc(d.PHONEN)}',
               REPCDE = ${repcde},
               USERID = '${esc(d.USERID || 'JOSEGARCI').toUpperCase()}'
         WHERE CUSTNO = ${custno}
         WITH NONE
      `);

      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ ok: true, mensaje: 'Cliente actualizado correctamente.' }));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // DELETE /api/clientes?custno=1001 -> Eliminar cliente (Misma logica que cusEliminar en CUSSRV)
  if (req.method === 'DELETE' && urlObj.pathname === '/api/clientes') {
    try {
      const custno = parseInt(urlObj.searchParams.get('custno'), 10);
      await ejecutarSQL(`DELETE FROM JOSEGARCI1.CUSMSTF WHERE CUSTNO = ${custno} WITH NONE`);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ ok: true, mensaje: `Cliente ${custno} eliminado.` }));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // POST /api/seed -> Datos de ejemplo
  if (req.method === 'POST' && urlObj.pathname === '/api/seed') {
    try {
      await ejecutarSQL(`
        INSERT INTO JOSEGARCI1.REPMSTF (REPCDE, RECSTS, REPNME, CELLNO, COMMPC)
        VALUES (1, 'AC', 'CARLOS MENDOZA', '0414-5551234', 5.50) WITH NONE
      `).catch(() => {});

      await ejecutarSQL(`
        INSERT INTO JOSEGARCI1.CUSMSTF (CUSTNO, RECSTS, CUSNME, ADRLN1, ADRLN2, ADRLN3, PSTCDE, PHONEN, REPCDE, USERID)
        VALUES (1001, 'AC', 'INVERSIONES ARAGUA C.A.', 'AV. BOLIVAR NORTE', 'EDIF. CENTRO', 'MARACAY', '2101', '0243-2321122', 1, 'JOSEGARCI') WITH NONE
      `).catch(() => {});

      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ ok: true }));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  res.writeHead(404);
  res.end('Ruta no encontrada');
});

server.listen(PORT, () => console.log(`API intERPrise CRUD activa en puerto ${PORT}`));
EOF

kill $(ps -ef | grep '[a]pi_enterprise.js' | awk '{print $2}') 2>/dev/null || true
nohup node api_enterprise.js > api_enterprise.log 2>&1 &
echo "API intERPrise CRUD iniciada en puerto 8089."
