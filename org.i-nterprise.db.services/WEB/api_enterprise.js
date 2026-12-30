const http = require('http');
const db = require('idb-connector');
const { Connection, ProgramCall, CommandCall, xmlToJson } = require('itoolkit');
const { generarToken, verificarToken, validarPerfilIBMi } = require('./auth');

const PORT = 8089;
const LIB = 'JOSEGARCI1';

// 1. Consulta SQL directa para lectura rápida (GET)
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

// 2. Helper para construir la estructura t_cliente exacta para XMLSERVICE
function construirStructCliente(d) {
  const hoy = new Date().toISOString().slice(0, 10);
  const fechaLimpia = String(d.STRDTE || '').trim();
  return {
    name: 'cli',
    type: 'ds',
    io: 'in',
    fields: [
      { name: 'custno', type: '10i0', value: parseInt(d.CUSTNO, 10) || 0 },
      { name: 'recsts', type: '2A',   value: String(d.RECSTS || 'AC').trim().toUpperCase().padEnd(2, ' ').slice(0, 2) },
      { name: 'cusnme', type: '30A',  value: String(d.CUSNME || '').trim().toUpperCase().padEnd(30, ' ').slice(0, 30) },
      { name: 'adrln1', type: '30A',  value: String(d.ADRLN1 || '').trim().toUpperCase().padEnd(30, ' ').slice(0, 30) },
      { name: 'adrln2', type: '30A',  value: String(d.ADRLN2 || '').trim().toUpperCase().padEnd(30, ' ').slice(0, 30) },
      { name: 'adrln3', type: '30A',  value: String(d.ADRLN3 || '').trim().toUpperCase().padEnd(30, ' ').slice(0, 30) },
      { name: 'pstcde', type: '5A',   value: String(d.PSTCDE || '').trim().padEnd(5, ' ').slice(0, 5) },
      { name: 'strdte', type: '10A',  value: (fechaLimpia || hoy).slice(0, 10) },
      { name: 'phonen', type: '15A',  value: String(d.PHONEN || '').trim().padEnd(15, ' ').slice(0, 15) },
      { name: 'repcde', type: '5i0',  value: parseInt(d.REPCDE, 10) || 0 },
      { name: 'userid', type: '10A',  value: String(d.USERID || 'JOSEGARCI').trim().toUpperCase().padEnd(10, ' ').slice(0, 10) }
    ]
  };
}

// 3. Llamada nativa al Programa de Servicio CUSSRV en IBM i (itoolkit v1+)
function llamarCussrv(procedimiento, parametros) {
  return new Promise((resolve, reject) => {
    const conn = new Connection({
      transport: 'idb',
      transportOptions: { database: '*LOCAL' }
    });

    const srvpgm = new ProgramCall('CUSSRV', {
      lib: LIB,
      func: procedimiento,
      return: [{ name: 'rc', type: '10i0', value: '0' }]
    });

    parametros.forEach(p => srvpgm.addParam(p));
    conn.add(new CommandCall({ type: 'cl', command: `ADDLIBLE LIB(${LIB}) POSITION(*FIRST)` }));
    conn.add(srvpgm);
    conn.run((err, xmlOut) => {
      if (err) return reject(err);
      try {
        const parsed = xmlToJson(xmlOut);
        if (!parsed[0] || !parsed[0].success) {
          return reject(new Error(parsed[0]?.error || 'Error ejecutando CUSSRV en IBM i'));
        }
        // Busca 'rc' en data o en return según la estructura de XMLSERVICE
        const lista = parsed[0].data || parsed[0].return || [];
        const nodoRc = Array.isArray(lista) ? lista.find(item => item.name === 'rc') : lista;
        const rc = parseInt(nodoRc?.value ?? '0', 10);
        resolve(rc);

      } catch (e) {
        reject(new Error('Error procesando respuesta XML de IBM i: ' + e.message));
      }
    });
  });
}

// 4. Traductor de códigos de retorno RPG (Cussrvh.rpgleinc) a respuestas HTTP
function interpretarCodigoRPG(rc, mensajeExito) {
  switch (rc) {
    case 0:  return { status: 200, body: { ok: true, rc, mensaje: mensajeExito } };
    case -1: return { status: 400, body: { error: 'CUS_ERR_DUPLICADO (-1): El cliente ya existe en CUSMSTF.' } };
    case -2: return { status: 400, body: { error: 'CUS_ERR_VENDEDOR (-2): El vendedor asignado no existe en REPMSTF.' } };
    case -3: return { status: 404, body: { error: 'CUS_ERR_NO_EXISTE (-3): El cliente no fue encontrado.' } };
    default: return { status: 500, body: { error: `CUS_ERR_SQL (${rc}): Error interno en Db2 / RPG.` } };
  }
}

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
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    return res.end();
  }

  const urlObj = new URL(req.url, `http://localhost:${PORT}`);
  const tabla = (urlObj.searchParams.get('tabla') || 'CUSMSTF').toUpperCase().replace(/[^A-Z0-9_]/g, '');

  // RUTA PÚBLICA: POST /api/login -> Autentica contra IBM i (QSYGETPH) y entrega JWT
  if (req.method === 'POST' && urlObj.pathname === '/api/login') {
    try {
      const { usuario, password } = await leerBody(req);
      const perfil = await validarPerfilIBMi(usuario, password);
      const token = generarToken(perfil.usuario);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ ok: true, usuario: perfil.usuario, token }));
    } catch (e) {
      res.writeHead(401, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // BARRERA DE SEGURIDAD (Middleware JWT) para todas las rutas /api/* restantes
  const sesion = verificarToken(req.headers['authorization']);
  if (!sesion) {
    res.writeHead(401, { 'Content-Type': 'application/json' });
    return res.end(JSON.stringify({ error: 'Sesión no autorizada o expirada. Inicie sesión nuevamente.' }));
  }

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
         WHERE TABLE_SCHEMA = '${LIB}'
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

  // GET /api/datos -> Registros de la tabla (normalizados a nombres cortos RPG)
  if (req.method === 'GET' && urlObj.pathname === '/api/datos') {
    try {
      const rows = await ejecutarSQL(`SELECT * FROM ${LIB}.${tabla} FETCH FIRST 100 ROWS ONLY`);

      const normalizados = (tabla === 'CUSMSTF')
        ? rows.map(r => {
            const vals = Object.values(r); // Mapeo seguro por posición exacta de columna (0 a 10)
            return {
              CUSTNO: r.CUSTNO ?? vals[0],
              RECSTS: r.RECSTS ?? vals[1],
              CUSNME: r.CUSNME ?? vals[2],
              ADRLN1: r.ADRLN1 ?? vals[3],
              ADRLN2: r.ADRLN2 ?? vals[4],
              ADRLN3: r.ADRLN3 ?? vals[5],
              PSTCDE: r.PSTCDE ?? vals[6],
              STRDTE: r.STRDTE ?? vals[7],
              PHONEN: r.PHONEN ?? vals[8],
              REPCDE: r.REPCDE ?? vals[9],
              USERID: r.USERID ?? vals[10]
            };
          })
        : rows;

      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(normalizados));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // GET /api/vendedores
  if (req.method === 'GET' && urlObj.pathname === '/api/vendedores') {
    try {
      const reps = await ejecutarSQL(`SELECT REPCDE, REPNME FROM ${LIB}.REPMSTF ORDER BY REPCDE`);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(reps));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // POST /api/clientes -> Llama a CUSSRV.cusAgregar(cli)
  if (req.method === 'POST' && urlObj.pathname === '/api/clientes') {
    try {
      const d = await leerBody(req);
      const rc = await llamarCussrv('CUSAGREGAR', [construirStructCliente(d)]);
      const resp = interpretarCodigoRPG(rc, 'Cliente agregado vía RPGLE (CUSSRV.cusAgregar).');
      res.writeHead(resp.status, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(resp.body));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // PUT /api/clientes -> Llama a CUSSRV.cusActualizar(cli)
  if (req.method === 'PUT' && urlObj.pathname === '/api/clientes') {
    try {
      const d = await leerBody(req);
      const rc = await llamarCussrv('CUSACTUALIZAR', [construirStructCliente(d)]);
      const resp = interpretarCodigoRPG(rc, 'Cliente actualizado vía RPGLE (CUSSRV.cusActualizar).');
      res.writeHead(resp.status, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(resp.body));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  // DELETE /api/clientes?custno=1001 -> Llama a CUSSRV.cusEliminar(pCustno)
  if (req.method === 'DELETE' && urlObj.pathname === '/api/clientes') {
    try {
      const custno = parseInt(urlObj.searchParams.get('custno'), 10) || 0;

      const rc = await llamarCussrv('CUSELIMINAR', [{ name: 'pCustno', type: '10i0', io: 'in', value: custno }]);

      const resp = interpretarCodigoRPG(rc, `Cliente ${custno} eliminado vía RPGLE (CUSSRV.cusEliminar).`);
      res.writeHead(resp.status, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(resp.body));
    } catch (e) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ error: e.message }));
    }
  }

  res.writeHead(404);
  res.end('Ruta no encontrada');
});

server.listen(PORT, () => console.log(`API intERPrise (Node.js + CUSSRV) activa en puerto ${PORT}`));
