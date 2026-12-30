     h main(CUSMSTDRV) Copyright('� TEMBO Technologies (Pty) Ltd.') // Procedimiento principal, punto de entrada
     h dftactgrp(*no) actgrp(*new) bnddir('EXPSRV') usrprf(*owner) // Configuración del grupo de actividades
     h aut(*use) extbinint(*yes) option(*nodebugio) debug // Opciones de compilación
      *===============================================================
     d CUSMSTDRV       pr                  extpgm('CUSMSTDRV') // Prototipo del procedimiento principal, punto de entrada
     d  InpPtr                         *   const // Puntero de entrada, apuntando a los datos de entrada
     d  OutPtr                         *   const // Puntero de salida, apuntando a los datos de salida
      *===============================================================
      /copy SRCCPY,ERR00                         Clear Current Message Queue // Clear *DIAG and *ESCAPE Messages
      /copy SRCCPY,ERR03                         Move *DIAG and Resend *ESCAPE Messages // Move *DIAG and Resend *ESCAPE Messages
      /copy SRCCPY,ERR11                         Send *ESCAPE Message // Send *ESCAPE Message
      /copy SRCCPY,CMD                           Execute Command - Processor // Execute Command - Processor
      *===============================================================
     d Initialize      pr // Inicializar el procedimiento
      *===============================================================
     d Identify        pr             3    extproc('DRVSRV@04A') // Identificar el procedimiento
     d ErrorResp       pr                  extproc('DRVSRV@04B') // Respuesta de error
      *===============================================================
     d Filter          pr                  extproc('CUSMST@01A') // Filtrar registros
     d AddCus          pr                  extproc('CUSMST@02A') // Agregar cliente
     d UpdCus          pr                  extproc('CUSMST@02B') // Actualizar cliente
     d DltCus          pr                  extproc('CUSMST@02C') // Eliminar cliente
     d DspCus          pr                  extproc('CUSMST@02D') // Mostrar cliente
      *===============================================================
      /copy SRCCPY,CUSMSTF@                      IOS [PLKR] import // Importar la estructura de datos CUSMSTF
      *===============================================================
     d IDP             s               *   import // Puntero a los datos de entrada
     d IDLen           s             10i 0 based(IDP) // Longitud de los datos de entrada
     d InpDataP        s               *   import // Puntero a los datos de entrada
     d InpData         s           4096    based(InpDataP) // Datos de entrada
      *===============================================================
     d ODP             s               *   import // Puntero a los datos de salida
     d ODLen           s             10i 0 based(ODP) // Longitud de los datos de salida
     d OutDataP        s               *   import // Puntero a los datos de salida
     d OutData         s           4096    based(OutDataP) // Datos de salida
      *===============================================================
      *& Mainline <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
      *===============================================================
     p CUSMSTDRV       b // Procedimiento principal, punto de entrada
      *====================================================
     d                 pi // Parámetros de entrada
     d  InpPtr                         *   const // Puntero a los datos de entrada
     d  OutPtr                         *   const // Puntero a los datos de salida
      *====================================================
      /free // Iniciar un bloque de código libre
       //==================================================
       Cmd('STRCMTCTL *CHG'); // Cambiar el control de mensajes para permitir la captura de mensajes de error
       Initialize(); // Inicializar el procedimiento
       //==================================================
       IDP = InpPtr; // Asignar el puntero de entrada a IDP
       InpDataP = IDP + 4; // Asignar el puntero a los datos de entrada a InpDataP
       ODP = OutPtr; // Asignar el puntero de salida a ODP
       OutDataP = ODP + 4; // Asignar el puntero a los datos de salida a OutDataP
       //==================================================
       monitor; // Iniciar un bloque de monitoreo para capturar errores
          //===============================================
          ERR00(); // Limpiar la cola de mensajes actual
          CUSMSTF@('FO'); // Inicializar la estructura de datos CUSMSTF
          //===============================================
          Process(); // Procesar la solicitud según la acción identificada
          //===============================================
       on-error;  // Capturar cualquier error que ocurra durante el procesamiento
          ErrorResp(); // Responder con un mensaje de error
       endmon; // Finalizar el bloque de monitoreo
       //?==================================================
      /end-free // Finalizar el bloque de código libre
     p                 e
      *===============================================================
      * Process Request <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<< 
      *===============================================================
     p Process         b // Procedimiento para procesar la solicitud según la acción identificada
      *====================================================
     d Action          s              3 // Variable para almacenar la acción identificada
      *====================================================
      /free // Iniciar un bloque de código libre
       //==================================================
       monitor; // Iniciar un bloque de monitoreo para capturar errores
          //===============================================
          Action = Identify(); // Identificar la acción a realizar (Filtrar, Agregar, Actualizar, Eliminar, Mostrar)
          //===============================================
          select; // Iniciar una estructura de selección para determinar la acción a realizar
              when Action = 'Flt'; // Filtrar registros
                   Filter(); // Llamar al procedimiento Filter para filtrar registros
              when Action = 'Add'; // Agregar cliente
                   AddCus(); // Llamar al procedimiento AddCus para agregar un cliente
              when Action = 'Upd'; // Actualizar cliente
                   UpdCus(); // Llamar al procedimiento UpdCus para actualizar un cliente
              when Action = 'Dlt'; // Eliminar cliente
                   DltCus(); // Llamar al procedimiento DltCus para eliminar un cliente
              when Action = 'Dsp'; // Mostrar cliente
                   DspCus(); // Llamar al procedimiento DspCus para mostrar un cliente
          endsl; // Finalizar la estructura de selección
          //===============================================
       on-error; // Capturar cualquier error que ocurra durante el procesamiento
          ERR03(); // Mover los mensajes de error a la cola de mensajes y reenviar cualquier mensaje de escape
       endmon; // Finalizar el bloque de monitoreo
       //==================================================
      /end-free // Finalizar el bloque de código libre
     p                 e // Finalizar el procedimiento Process
      *?==============================================================
