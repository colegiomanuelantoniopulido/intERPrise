**free
ctl-opt main(CUSMSTDRVM)
        copyright('JOSEGARCI Technologies')
        option(*srcstmt:*nodebugio)
        debug;

// 1. Primero cargamos el copybook para que exista t_cliente
/copy '/home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.example/SRCOBJ/ACTUALIZADO/Cussrvh.rpgleinc'

// 2. Ahora si declaramos el prototipo usando likeds(t_cliente)
dcl-pr CUSMSTDRVM extpgm('CUSMSTDRVM');
  pAccion    char(3)      const;
  pCliente   likeds(t_cliente);
  pCodigoRet int(10);
  pMensaje   varchar(100);
end-pr;

// =========================================================================
// Procedimiento Principal
// =========================================================================
dcl-proc CUSMSTDRVM;
  dcl-pi *n;
    pAccion    char(3)      const;
    pCliente   likeds(t_cliente);
    pCodigoRet int(10);
    pMensaje   varchar(100);
  end-pi;

  dcl-s accionUpper char(3);

  accionUpper = %upper(%trim(pAccion));
  pCodigoRet  = CUS_ERR_SQL;
  pMensaje    = 'Accion no reconocida (use ADD, UPD, DLT o DSP).';

  monitor;
    select;
      when accionUpper = 'ADD';
        pCodigoRet = cusAgregar(pCliente);
        pMensaje   = obtenerTextoEstado(pCodigoRet : 'Cliente agregado correctamente.');

      when accionUpper = 'UPD';
        pCodigoRet = cusActualizar(pCliente);
        pMensaje   = obtenerTextoEstado(pCodigoRet : 'Cliente actualizado correctamente.');

      when accionUpper = 'DLT';
        pCodigoRet = cusEliminar(pCliente.custno);
        pMensaje   = obtenerTextoEstado(pCodigoRet : 'Cliente eliminado correctamente.');

      when accionUpper = 'DSP';
        pCodigoRet = cusObtener(pCliente.custno : pCliente);
        pMensaje   = obtenerTextoEstado(pCodigoRet : 'Cliente encontrado.');
    endsl;
  on-error;
    pCodigoRet = CUS_ERR_SQL;
    pMensaje   = 'Error inesperado ejecutando CUSMSTDRVM.';
  endmon;

end-proc;

// =========================================================================
// Procedimiento Privado: Traduce códigos de retorno a mensajes legibles
// =========================================================================
dcl-proc obtenerTextoEstado;
  dcl-pi *n varchar(100);
    cod     int(10)      const;
    msgExito varchar(100) const;
  end-pi;

  select;
    when cod = CUS_OK;
      return msgExito;
    when cod = CUS_ERR_DUPLICADO;
      return 'Error: El codigo de cliente ya existe en CUSMSTF.';
    when cod = CUS_ERR_VENDEDOR;
      return 'Error: El codigo de vendedor no existe en REPMSTF.';
    when cod = CUS_ERR_NO_EXISTE;
      return 'Error: Cliente no encontrado en CUSMSTF.';
    other;
      return 'Error de base de datos SQL en CUSMSTF.';
  endsl;
end-proc;
