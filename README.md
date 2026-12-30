# Modernización IBM i (RPGLE Free-Format + Node.js API + Web UI)

Proyecto de integración empresarial que conecta lógica de negocio nativa en **IBM i (ILE RPGLE / SQLRPGLE y Db2 for i)** con una interfaz web moderna mediante una **API REST en Node.js** usando **`itoolkit` (XMLSERVICE)** e **`idb-connector`**, sin necesidad de pantallas verdes 5250.

## Arquitectura del Sistema

```text
[ Navegador Web (HTML5 / JS) ]
             │  (Peticiones HTTP / JSON)
             ▼
[ API REST Node.js (PASE / IBM i) ]
     ├── Lecturas rápidas (GET) ──────► [ idb-connector ] ──────► [ Db2 for i (CUSMSTF / REPMSTF) ]
     └── Escrituras CRUD (POST/PUT/DEL) ► [ itoolkit / XMLSERVICE ] ► [ *SRVPGM CUSSRV (RPGLE) ] ──► [ Db2 for i ]

Componentes Principales

1. Capa de Negocio y Datos en IBM i (RPGLE / SQLRPGLE):
	• Cussrvh.rpgleinc: Archivo /COPY con plantilla de estructura de datos calificada (t_cliente), prototipos y códigos de retorno estandarizados (CUS_OK, CUS_ERR_DUPLICADO, CUS_ERR_VENDEDOR, CUS_ERR_NO_EXISTE, CUS_ERR_SQL).
	• Cussrv.sqlrpgle / Cussrv.bnd: Programa de servicio (*SRVPGM) con procedimientos exportados (CUSAGREGAR, CUSACTUALIZAR, CUSELIMINAR, CUSOBTENER) y validación de integridad referencial.
2. Capa de Integración / Wrapping (Node.js en PASE):
	• api_enterprise.js: Servidor HTTP nativo que mapea estructuras JSON a estructuras de datos binarias RPG (10i0, 5i0, char, date(*iso)) mediante itoolkit y normaliza metadatos desde QSYS2.SYSCOLUMNS.
	• iniciar_api_enterprise.sh: Script Bash para gestión de procesos en PASE.
3. Capa de Presentación (Web):
	• visor_tablas.html: Interfaz web responsiva con formulario CRUD completo, selector dinámico de claves foráneas (REPMSTF) y visor del diccionario de datos Db2 en tiempo real.

Cómo ejecutar el entorno

1. Compilar el módulo y crear el programa de servicio CUSSRV en la biblioteca correspondiente.
2. Iniciar el servidor Node.js en PASE (./iniciar_api_enterprise.sh) y abrir el túnel SSH al puerto 8089.
3. Abrir visor_tablas.html en el navegador

"Basado en el esquema de datos open-source intERPrise"

# Modernización IBM i (RPGLE Free-Format + Node.js API + Seguridad QSYGETPH/JWT + Web UI)

Proyecto de arquitectura empresarial que conecta lógica de negocio nativa en **IBM i (ILE RPGLE / SQLRPGLE y Db2 for i)** con una interfaz web moderna mediante una **API REST en Node.js** usando **`itoolkit` (XMLSERVICE)** e **`idb-connector`**, protegida con **autenticación nativa del sistema operativo IBM i (`QSYGETPH`) y tokens JWT (`HS256`)**.

---

## Arquitectura del Sistema

```text
[ login.html ] ──(1. Perfil y Clave IBM i)──► [ api_enterprise.js ]
                                                     │
                                              (2. QSYGETPH / QSYRLSPH)
                                                     ▼
                                              [ Seguridad IBM i (QSYS) ]
                                                     │
[ visor_tablas.html ] ◄──(3. Token JWT)────── [ auth.js (HS256) ]
        │
        │ (4. Peticiones HTTP + Header: Authorization Bearer <JWT>)
        ▼
[ api_enterprise.js (Node.js en PASE) ]
   ├── Lecturas rápidas (GET) ──────► [ idb-connector ] ──────► [ Db2 for i (CUSMSTF / REPMSTF) ]
   └── Escrituras CRUD (POST/PUT/DEL) ► [ itoolkit / XMLSERVICE ] ► [ *SRVPGM CUSSRV (RPGLE) ] ──► [ Db2 for i ]


Estructura Modular del Proyecto

Cada archivo mantiene una única responsabilidad y lenguaje separado:
1. Capa de Negocio y Datos en IBM i (RPGLE / SQLRPGLE):
	• Cussrvh.rpgleinc: Archivo /COPY con plantilla de estructura de datos calificada (t_cliente), prototipos y códigos de retorno estandarizados (CUS_OK, CUS_ERR_DUPLICADO, CUS_ERR_VENDEDOR, CUS_ERR_NO_EXISTE, CUS_ERR_SQL).
	• Cussrv.sqlrpgle / Cussrv.bnd: Programa de servicio (*SRVPGM) con procedimientos exportados (CUSAGREGAR, CUSACTUALIZAR, CUSELIMINAR, CUSOBTENER) y validación de integridad referencial.
2. Capa de Seguridad y Autenticación (Node.js + APIs de Sistema QSYS):
	• auth.js: Módulo independiente que valida credenciales reales del perfil de usuario contra el sistema operativo IBM i mediante las APIs nativas QSYGETPH (Get Profile Handle) y QSYRLSPH (Release Profile Handle), emitiendo y verificando tokens JWT (HS256) con el módulo nativo crypto.
3. Capa de Integración / Wrapping (Node.js en PASE):
	• api_enterprise.js: Servidor HTTP nativo con middleware de autorización JWT que mapea estructuras JSON a estructuras de datos binarias RPG (10i0, 5i0, char, date(*iso)) mediante itoolkit y normaliza metadatos desde QSYS2.SYSCOLUMNS.
	• iniciar_api_enterprise.sh: Script Bash para gestión y reinicio de procesos en PASE.
4. Capa de Presentación (HTML5 / CSS3 / JS):
	• login.html: Interfaz de inicio de sesión contra el perfil de seguridad de IBM i.
	• visor_tablas.html: Panel CRUD con interceptor automático de tokens JWT, selector dinámico de claves foráneas (REPMSTF) y visor del diccionario de datos Db2 en tiempo real.

Cómo ejecutar el entorno

1. Compilar el módulo y crear el programa de servicio CUSSRV en la biblioteca correspondiente.
2. Iniciar el servidor Node.js en PASE (./iniciar_api_enterprise.sh) y abrir el túnel SSH al puerto 8089.
3. Abrir login.html en el navegador e iniciar sesión con un perfil válido de IBM i.
