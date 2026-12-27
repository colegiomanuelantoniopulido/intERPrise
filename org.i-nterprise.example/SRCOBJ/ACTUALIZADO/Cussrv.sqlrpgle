**free
ctl-opt nomain
        copyright('JOSEGARCI Technologies')
        option(*srcstmt:*nodebugio)
        debug;

/copy /home/JOSEGARCI/rpgle_repo/intERPrise/org.i-nterprise.example/SRCOBJ/ACTUALIZADO/Cussrvh.rpgleinc

// =========================================================================
// 1. Agregar Cliente (Validando duplicados y existencia del vendedor)
// =========================================================================
dcl-proc cusAgregar export;
  dcl-pi *n int(10);
    cli likeds(t_cliente) const;
  end-pi;

  dcl-s existe int(10) inz(0);

  exec sql set option commit=*none, datfmt=*iso;

  // Verificar si el cliente ya existe
  exec sql
    select count(*) into :existe
      from JOSEGARCI1.CUSMSTF
     where CUSTNO = :cli.custno;

  if existe > 0;
    return CUS_ERR_DUPLICADO;
  endif;

  // Verificar que el código de vendedor exista en REPMSTF
  exec sql
    select count(*) into :existe
      from JOSEGARCI1.REPMSTF
     where REPCDE = :cli.repcde;

  if existe = 0;
    return CUS_ERR_VENDEDOR;
  endif;

  // Insertar el nuevo cliente
  exec sql
    insert into JOSEGARCI1.CUSMSTF (
      CUSTNO, RECSTS, CUSNME, ADRLN1, ADRLN2, ADRLN3,
      PSTCDE, STRDTE, PHONEN, REPCDE, USERID
    )
    values (
      :cli.custno, :cli.recsts, :cli.cusnme, :cli.adrln1, :cli.adrln2, :cli.adrln3,
      :cli.pstcde, :cli.strdte, :cli.phonen, :cli.repcde, :cli.userid
    );

  if sqlcode = 0;
    return CUS_OK;
  else;
    return CUS_ERR_SQL;
  endif;
end-proc;

// =========================================================================
// 2. Actualizar Cliente Existente
// =========================================================================
dcl-proc cusActualizar export;
  dcl-pi *n int(10);
    cli likeds(t_cliente) const;
  end-pi;

  dcl-s existe int(10) inz(0);

  // Verificar que el vendedor asignado sea válido
  exec sql
    select count(*) into :existe
      from JOSEGARCI1.REPMSTF
     where REPCDE = :cli.repcde;

  if existe = 0;
    return CUS_ERR_VENDEDOR;
  endif;

  exec sql
    update JOSEGARCI1.CUSMSTF
       set RECSTS = :cli.recsts,
           CUSNME = :cli.cusnme,
           ADRLN1 = :cli.adrln1,
           ADRLN2 = :cli.adrln2,
           ADRLN3 = :cli.adrln3,
           PSTCDE = :cli.pstcde,
           STRDTE = :cli.strdte,
           PHONEN = :cli.phonen,
           REPCDE = :cli.repcde,
           USERID = :cli.userid
     where CUSTNO = :cli.custno;

  if sqlcode = 0;
    return CUS_OK;
  elseif sqlcode = 100;
    return CUS_ERR_NO_EXISTE;
  else;
    return CUS_ERR_SQL;
  endif;
end-proc;

// =========================================================================
// 3. Eliminar Cliente por Código
// =========================================================================
dcl-proc cusEliminar export;
  dcl-pi *n int(10);
    pCustno int(10) const;
  end-pi;

  exec sql
    delete from JOSEGARCI1.CUSMSTF
     where CUSTNO = :pCustno;

  if sqlcode = 0;
    return CUS_OK;
  elseif sqlcode = 100;
    return CUS_ERR_NO_EXISTE;
  else;
    return CUS_ERR_SQL;
  endif;
end-proc;

// =========================================================================
// 4. Consultar un Cliente por Código (Devuelve los datos en la estructura)
// =========================================================================
dcl-proc cusObtener export;
  dcl-pi *n int(10);
    pCustno int(10) const;
    cli     likeds(t_cliente);
  end-pi;

  clear cli;

  exec sql
    select CUSTNO, RECSTS, CUSNME, ADRLN1, ADRLN2, ADRLN3,
           PSTCDE, STRDTE, PHONEN, REPCDE, USERID
      into :cli.custno, :cli.recsts, :cli.cusnme, :cli.adrln1, :cli.adrln2, :cli.adrln3,
           :cli.pstcde, :cli.strdte, :cli.phonen, :cli.repcde, :cli.userid
      from JOSEGARCI1.CUSMSTF
     where CUSTNO = :pCustno
     fetch first 1 row only;

  if sqlcode = 0;
    return CUS_OK;
  elseif sqlcode = 100;
    return CUS_ERR_NO_EXISTE;
  else;
    return CUS_ERR_SQL;
  endif;
end-proc;
