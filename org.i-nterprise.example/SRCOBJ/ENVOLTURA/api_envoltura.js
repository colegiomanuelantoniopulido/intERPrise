const http = require('http');
const { Connection, ProgramCall, CommandCall, xmlToJson } = require('itoolkit');

const PORT = 8090;
const LIB = 'JOSEGARCI1';

// Convierte llaves/corchetes UTF-8 hacia el equivalente CCSID 273 (PUB400) para que RPG los lea como EBCDIC 37
function codificarParaIbmi(texto) {
  return texto
    .replace(/\{/g, '\u00e4')
    .replace(/\}/g, '\u00fc')
    .replace(/\[/g, '\u00c4')
    .replace(/\]/g, '\u00dc');
}

// Convierte la respuesta de XMLSERVICE (CCSID 273) de vuelta a llaves/corchetes JSON estándar
function decodificarDesdeIbmi(texto) {
  return texto
    .replace(/\u00e4/g, '{')
    .replace(/\u00fc/g, '}')
    .replace(/\u00c4/g, '[')
    .replace(/\u00dc/g, ']');
}

// Envuelve la llamada binaria por punteros hacia el programa legado CUSMSTDRV (*PGM)
function invocarCusmstdrv(payloadObj) {
  return new Promise((resolve, reject) => {
    const jsonEntrada = JSON.stringify(payloadObj);
    const lenEntrada = Buffer.byteLength(jsonEntrada, 'utf8');
    const jsonParaIbmi = codificarParaIbmi(jsonEntrada);

    const conn = new Connection({
      transport: 'idb',
      transportOptions: { database: '*LOCAL' }
    });

    // Asegura la biblioteca en *LIBL
    conn.add(new CommandCall({ type: 'cl', command: `ADDLIBLE LIB(${LIB}) POSITION(*FIRST)` }));

    const pgm = new ProgramCall('CUSMSTAPI', { lib: LIB });

    // Parámetro 1: InpPtr -> Puntero a [IDLen (10i0) + InpData (4096A)]
    pgm.addParam({
      name: 'InpPtr',
      type: 'ds',
      io: 'in',
      fields: [
        { name: 'IDLen', type: '10i0', value: lenEntrada },
        { name: 'InpData', type: '4096A', value: jsonParaIbmi.padEnd(4096, ' ') }
      ]
    });

    // Parámetro 2: OutPtr -> Puntero a [ODLen (10i0) + OutData (4096A)]
    pgm.addParam({
      name: 'OutPtr',
      type: 'ds',
      io: 'both',
      fields: [
        { name: 'ODLen', type: '10i0', value: 0 },
        { name: 'OutData', type: '4096A', value: ''.padEnd(4096, ' ') }
      ]
    });
    conn.add(pgm);

    conn.run((err, xmlOut) => {
      if (err) return reject(err);
      let jsonSalidaStr = '';
      try {
        const parsed = xmlToJson(xmlOut);
        const resPgm = parsed[1];
        if (!resPgm || !resPgm.success) {
          console.error('=== XML CRUDO FALLIDO ===\n', xmlOut);
          return reject(new Error(`Fallo CUSMSTDRV. Revisa consola o XML: ${xmlOut}`));
        }
        const outDs = resPgm.data.find(d => d.name === 'OutPtr');
        const subCampos = outDs?.data || outDs?.fields || resPgm.data || [];
        const odLen = parseInt(subCampos.find(f => f.name === 'ODLen')?.value || '0', 10);
        const rawOut = subCampos.find(f => f.name === 'OutData')?.value || '';

        jsonSalidaStr = odLen > 0
          ? Buffer.from(rawOut, 'utf8').subarray(0, odLen).toString('utf8').trim()
          : rawOut.trim();

        jsonSalidaStr = decodificarDesdeIbmi(jsonSalidaStr);

        const respuestaRPG = JSON.parse(jsonSalidaStr);
        if (respuestaRPG.Error === 'Y') {
          return reject(new Error(`RPG Error: ${JSON.stringify(respuestaRPG.MsgDta)}`));
        }
        resolve(respuestaRPG);
      } catch (e) {
        reject(new Error('Error decodificando OutPtr: ' + e.message + ' | RAW: ' + jsonSalidaStr));
      }
    });
  });
}

function leerBody(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', c => body += c);
    req.on('end', () => resolve(body ? JSON.parse(body) : {}));
    req.on('error', reject);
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

  try {
    // GET /api/envoltura/clientes -> Action: "Filter" (Listar todos)
    if (req.method === 'GET' && urlObj.pathname === '/api/envoltura/clientes') {
      const r = await invocarCusmstdrv({ Handle: '******', Action: 'Filter' });
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(r));
    }

    // GET /api/envoltura/cliente?custno=1001 -> Action: "Dsp"
    if (req.method === 'GET' && urlObj.pathname === '/api/envoltura/cliente') {
      const custno = String(urlObj.searchParams.get('custno') || '0');
      const r = await invocarCusmstdrv({ Handle: '******', Action: 'Dsp', Keys: [custno] });
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(r));
    }

    // POST /api/envoltura/cliente -> Action: "Add"
    if (req.method === 'POST' && urlObj.pathname === '/api/envoltura/cliente') {
      const d = await leerBody(req);
      const cols = [
        String(d.CUSTNO), String(d.RECSTS || 'AC'), String(d.CUSNME || ''),
        String(d.ADRLN1 || ''), String(d.ADRLN2 || ''), String(d.ADRLN3 || ''),
        String(d.PSTCDE || ''), String(d.STRDTE || new Date().toISOString().slice(0, 10)),
        String(d.PHONEN || ''), String(d.REPCDE || 1), String(d.USERID || 'JOSEGARCI')
      ];
      const r = await invocarCusmstdrv({ Handle: '******', Action: 'Add', Columns: cols });
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(r));
    }

    // PUT /api/envoltura/cliente -> Action: "Upd"
    if (req.method === 'PUT' && urlObj.pathname === '/api/envoltura/cliente') {
      const d = await leerBody(req);
      const cols = [
        String(d.CUSTNO), String(d.RECSTS || 'AC'), String(d.CUSNME || ''),
        String(d.ADRLN1 || ''), String(d.ADRLN2 || ''), String(d.ADRLN3 || ''),
        String(d.PSTCDE || ''), String(d.STRDTE || new Date().toISOString().slice(0, 10)),
        String(d.PHONEN || ''), String(d.REPCDE || 1), String(d.USERID || 'JOSEGARCI')
      ];
      const r = await invocarCusmstdrv({ Handle: '******', Action: 'Upd', Columns: cols });
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(r));
    }

    // DELETE /api/envoltura/cliente?custno=1001 -> Action: "Dlt"
    if (req.method === 'DELETE' && urlObj.pathname === '/api/envoltura/cliente') {
      const custno = String(urlObj.searchParams.get('custno') || '0');
      const r = await invocarCusmstdrv({ Handle: '******', Action: 'Dlt', Keys: [custno] });
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(r));
    }

    res.writeHead(404);
    res.end('Ruta no encontrada en API Envoltura');
  } catch (e) {
    res.writeHead(500, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: e.message }));
  }
});

server.listen(PORT, () => console.log(`API Envoltura (Wrapping CUSMSTDRV) activa en puerto ${PORT}`));
