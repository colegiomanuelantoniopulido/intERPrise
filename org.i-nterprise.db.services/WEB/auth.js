const crypto = require('crypto');
const { Connection, ProgramCall, xmlToJson } = require('itoolkit');

// Clave secreta para firmar los tokens JWT (en producción se lee de variable de entorno)
const JWT_SECRET = process.env.JWT_SECRET || 'IBMI_ENTERPRISE_PORTFOLIO_2026_SECRET';
const TOKEN_TTL_SEGUNDOS = 7200; // Validez del token: 2 horas

function base64UrlEncode(str) {
  return Buffer.from(str)
    .toString('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

function base64UrlDecode(str) {
  str = str.replace(/-/g, '+').replace(/_/g, '/');
  while (str.length % 4) str += '=';
  return Buffer.from(str, 'base64').toString('utf8');
}

// 1. Generar un Token JWT firmado (HS256)
function generarToken(usuario) {
  const header = base64UrlEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const ahora = Math.floor(Date.now() / 1000);
  const payload = base64UrlEncode(JSON.stringify({
    sub: usuario.toUpperCase(),
    iat: ahora,
    exp: ahora + TOKEN_TTL_SEGUNDOS
  }));

  const firma = crypto
    .createHmac('sha256', JWT_SECRET)
    .update(`${header}.${payload}`)
    .digest('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');

  return `${header}.${payload}.${firma}`;
}

// 2. Verificar autenticidad y expiración del Token JWT
function verificarToken(authHeader) {
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice(7).trim();
  const partes = token.split('.');
  if (partes.length !== 3) return null;

  const [header, payload, firmaRecibida] = partes;
  const firmaEsperada = crypto
    .createHmac('sha256', JWT_SECRET)
    .update(`${header}.${payload}`)
    .digest('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');

  if (firmaRecibida !== firmaEsperada) return null;

  try {
    const datos = JSON.parse(base64UrlDecode(payload));
    const ahora = Math.floor(Date.now() / 1000);
    if (datos.exp && ahora > datos.exp) return null; // Token expirado
    return datos;
  } catch (e) {
    return null;
  }
}

// 3. Validación nativa contra perfil real de IBM i usando QSYGETPH + QSYRLSPH
function validarPerfilIBMi(usuario, password) {
  return new Promise((resolve, reject) => {
    const userUpper = String(usuario || '').trim().toUpperCase().padEnd(10, ' ').slice(0, 10);
    const passClean = String(password || '');

    if (!userUpper.trim() || !passClean) {
      return reject(new Error('Debe ingresar usuario y contraseña de IBM i.'));
    }

    const conn = new Connection({
      transport: 'idb',
      transportOptions: { database: '*LOCAL' }
    });

    // API QSYGETPH: Valida usuario y contraseña contra el sistema operativo IBM i
    const getPh = new ProgramCall('QSYGETPH', { lib: 'QSYS' });
    getPh.addParam({ name: 'user', type: '10A', io: 'in', value: userUpper });
    getPh.addParam({ name: 'pass', type: '50A', io: 'in', value: passClean.padEnd(50, ' ').slice(0, 50) });
    getPh.addParam({ name: 'handle', type: '12B', io: 'out', value: '000000000000000000000000' });
    getPh.addParam({
      name: 'errcode',
      type: 'ds',
      io: 'both',
      fields: [
        { name: 'bytesProv', type: '10i0', value: 64 },
        { name: 'bytesAvail', type: '10i0', value: 0 },
        { name: 'msgId', type: '7A', value: '       ' },
        { name: 'reserved', type: '1A', value: ' ' },
        { name: 'msgData', type: '48A', value: ''.padEnd(48, ' ') }
      ]
    });
    getPh.addParam({ name: 'passLen', type: '10i0', io: 'in', value: passClean.length });
    getPh.addParam({ name: 'ccsid', type: '10i0', io: 'in', value: 0 }); // 0 = CCSID actual del trabajo

    conn.add(getPh);

    conn.run((err, xmlOut) => {
      if (err) return reject(new Error('Error de comunicación con XMLSERVICE: ' + err.message));
      try {
        const parsed = xmlToJson(xmlOut);
        const resGetPh = parsed[0];
        if (!resGetPh || !resGetPh.success) {
          return reject(new Error('No se pudo invocar QSYGETPH en IBM i.'));
        }

        const errDs = resGetPh.data.find(d => d.name === 'errcode');
        const bytesAvail = parseInt(errDs?.fields?.find(f => f.name === 'bytesAvail')?.value ?? '0', 10);
        const msgId = (errDs?.fields?.find(f => f.name === 'msgId')?.value || '').trim();

        if (bytesAvail > 0 || msgId !== '') {
          // Mensajes típicos: CPF22E2 (Password incorrecta), CPF2204 (Usuario no encontrado), CPF22E3 (Perfil deshabilitado)
          return reject(new Error(`Acceso denegado por seguridad IBM i (${msgId || 'Credenciales inválidas'}).`));
        }

        // Liberar el Profile Handle generado (buena práctica obligatoria en IBM i)
        const handleHex = resGetPh.data.find(d => d.name === 'handle')?.value;
        if (handleHex) {
          const connRls = new Connection({ transport: 'idb', transportOptions: { database: '*LOCAL' } });
          const rlsPh = new ProgramCall('QSYRLSPH', { lib: 'QSYS' });
          rlsPh.addParam({ name: 'handle', type: '12B', io: 'in', value: handleHex });
          rlsPh.addParam({
            name: 'errcode',
            type: 'ds',
            io: 'both',
            fields: [
              { name: 'bytesProv', type: '10i0', value: 16 },
              { name: 'bytesAvail', type: '10i0', value: 0 },
              { name: 'msgId', type: '7A', value: '       ' },
              { name: 'reserved', type: '1A', value: ' ' }
            ]
          });
          connRls.add(rlsPh);
          connRls.run(() => {});
        }

        resolve({ usuario: userUpper.trim() });
      } catch (e) {
        reject(new Error('Error procesando respuesta de seguridad IBM i: ' + e.message));
      }
    });
  });
}

module.exports = { generarToken, verificarToken, validarPerfilIBMi };
