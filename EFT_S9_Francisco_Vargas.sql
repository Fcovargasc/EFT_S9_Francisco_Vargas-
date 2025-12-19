-- =====================================================
-- CASO 1: ESTRATEGIA DE SEGURIDAD Y ACCESO A DATOS
-- =====================================================
-- USER SYS: Configuración inicial para administración
ALTER SESSION SET "_Oracle_Script"=TRUE;  -- Permite DDL en SYS sin restricciones
SHOW USER;  -- Verifica conexión como SYS (administrador global)

-- LIMPIEZA INICIAL: Eliminar objetos previos para entorno limpio
-- DROP USER cascade elimina usuarios, tablas, vistas, etc. de sesiones anteriores
DROP USER PRY2205_EFT cascade;      -- Usuario propietario de objetos (DATA OWNER)
DROP USER PRY2205_EFT_DES cascade; -- Usuario DESARROLLADOR (solo lectura/escritura limitada)
DROP USER PRY2205_EFT_CON cascade; -- Usuario CONSULTOR (solo consultas)

-- =====================================================
-- CREACIÓN USUARIOS según estrategia de roles:
-- PRY2205_EFT: DATA OWNER (crea objetos, otorga permisos)
-- PRY2205_EFT_DES: DESARROLLADOR (rol_D: INSERT/SELECT en cartola)
-- PRY2205_EFT_CON: CONSULTOR (rol_C: solo SELECT)
-- =====================================================
CREATE USER PRY2205_EFT 
IDENTIFIED BY "PassworD1234"  -- Contraseña fuerte
DEFAULT TABLESPACE USERS     -- Tablespace principal para datos
TEMPORARY TABLESPACE TEMP    -- Tablespace temporal para ordenamientos
QUOTA 10M ON USERS;          -- Límite espacio: principio menor privilegio

CREATE USER PRY2205_EFT_DES 
IDENTIFIED BY "PassworD5678"
DEFAULT TABLESPACE USERS 
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_CON 
IDENTIFIED BY "PassworD9123"
DEFAULT TABLESPACE USERS 
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

-- LIMPIEZA SINÓNIMOS PÚBLICOS: Garantiza nombres únicos
DROP PUBLIC SYNONYM pub_profesional;
DROP PUBLIC SYNONYM pub_empresa;
DROP PUBLIC SYNONYM pub_asesoria;
DROP PUBLIC SYNONYM pub_profesion;
DROP PUBLIC SYNONYM pub_isapre;
DROP PUBLIC SYNONYM pub_rangos;
DROP PUBLIC SYNONYM pub_contrato;

-- LIMPIEZA ROLES: Eliminar roles previos
DROP ROLE PRY2205_ROL_D;  -- Rol DESARROLLADOR (D=Data manipulation)
DROP ROLE PRY2205_ROL_C;  -- Rol CONSULTOR (C=Consultas)

-- CREACIÓN ROLES según principio MENOR PRIVILEGIO
CREATE ROLE PRY2205_ROL_D;  -- Permite INSERT/SELECT en cartola
CREATE ROLE PRY2205_ROL_C;  -- Solo SELECT en tablas base y cartola

-- PRIVILEGIOS BÁSICOS: Conexión para todos los usuarios
GRANT CREATE SESSION TO PRY2205_EFT;
GRANT CREATE SESSION TO PRY2205_EFT_DES;
GRANT CREATE SESSION TO PRY2205_EFT_CON;

-- ASIGNACIÓN ROLES A USUARIOS (menor privilegio vía roles)
GRANT PRY2205_ROL_D TO PRY2205_EFT_DES;     -- DESarrollador recibe rol_D
GRANT PRY2205_ROL_C TO PRY2205_EFT_CON;     -- COnsultor recibe rol_C

-- PRIVILEGIOS INDIVIDUALES al DATA OWNER (solo él crea objetos)
GRANT CREATE TABLE TO PRY2205_EFT;      -- Crea tablas
GRANT CREATE VIEW TO PRY2205_EFT;       -- Crea vistas
GRANT CREATE SEQUENCE TO PRY2205_EFT;   -- Crea secuencias  
GRANT CREATE SYNONYM TO PRY2205_EFT;    -- Sinónimos privados
GRANT CREATE PUBLIC SYNONYM TO PRY2205_EFT;  -- Sinónimos públicos
GRANT CREATE VIEW TO PRY2205_EFT_DES;   -- DESarrollador crea vistas
COMMIT;

-- =====================================================
-- FIN CASO 1: USUARIOS+ROLES+SINÓNIMOS configurados
-- =====================================================

-- =====================================================
-- CASO 1 (continuación): PRIVILEGIOS SOBRE TABLAS
-- USER PRY2205_EFT (DATA OWNER)
-- =====================================================
SHOW USER;  -- Confirma: ejecutando como PRY2205_EFT

-- OTORGAR PERMISOS A ROLES (menor privilegio: roles heredan a usuarios)
-- ROLES acceden tablas base para poblar CARTOLA_PROFESIONALES
GRANT SELECT ON PROFESIONAL     TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON PROFESION       TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON ISAPRE          TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON RANGOS_SUELDOS  TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON TIPO_CONTRATO   TO PRY2205_ROL_D, PRY2205_ROL_C;

-- PERMISOS ESPECÍFICOS CARTOLA (nueva tabla):
GRANT SELECT ON CARTOLA_PROFESIONALES TO PRY2205_EFT_CON;        -- CONSULTOR lee
GRANT INSERT, SELECT ON CARTOLA_PROFESIONALES TO PRY2205_ROL_D;  -- DESarrollador INSERT/SELECT

-- ESTRATEGIA SINÓNIMOS PÚBLICOS: Nombres alternativos accesibles por todos
CREATE PUBLIC SYNONYM pub_profesional FOR PRY2205_EFT.PROFESIONAL;
CREATE PUBLIC SYNONYM pub_empresa FOR PRY2205_EFT.EMPRESA;
CREATE PUBLIC SYNONYM pub_asesoria FOR PRY2205_EFT.ASESORIA;
CREATE PUBLIC SYNONYM pub_profesion FOR PRY2205_EFT.PROFESION;
CREATE PUBLIC SYNONYM pub_isapre FOR PRY2205_EFT.ISAPRE;
CREATE PUBLIC SYNONYM pub_rangos FOR PRY2205_EFT.RANGOS_SUELDOS;
CREATE PUBLIC SYNONYM pub_contrato FOR PRY2205_EFT.TIPO_CONTRATO;
COMMIT;  -- Fin configuración Caso 1

-- =====================================================
-- CASO 2: POBLAMIENTO CARTOLA_PROFESIONALES
-- =====================================================
-- USER PRY2205_EFT_DES (DESARROLLADOR con rol_D)
SHOW USER;  -- Confirma: PRY2205_EFT_DES ejecuta INSERT

-- INSERT INTO CARTOLA_PROFESIONALES: Tabla destino para cálculos nómina
-- Usa SINÓNIMOS PÚBLICOS (demostración nombres alternativos)
INSERT INTO PRY2205_EFT.CARTOLA_PROFESIONALES (
    rut_profesional, nombre_profesional, profesion, isapre, sueldo_base,
    porc_comision_profesional, valor_total_comision, porcentate_honorario,
    bono_movilizacion, total_pagar
)
SELECT
    p.rutprof                                   AS rut_profesional,
    p.nompro || ' ' || p.apppro || ' ' || p.apmpro AS nombre_profesional,
    pr.nomprofesion                             AS profesion,
    i.nomisapre                                 AS isapre,
    p.sueldo                                    AS sueldo_base,
    NVL(p.comision, 0)                          AS porc_comision_profesional,
    ROUND(NVL(p.comision, 0) * p.sueldo)        AS valor_total_comision,
    rs.honor_pct                                AS porcentate_honorario,
    CASE tc.nomtcontrato
         WHEN 'Indefinido Jornada Completa' THEN 150000
         WHEN 'Indefinido Jornada Parcial'  THEN 120000
         WHEN 'Plazo fijo'                   THEN  60000
         WHEN 'Honorarios'                  THEN  50000
    END                                         AS bono_movilizacion,
    ROUND(
        p.sueldo + ROUND(NVL(p.comision, 0) * p.sueldo)
        + ROUND((rs.honor_pct/100) * p.sueldo)
        + CASE tc.nomtcontrato
            WHEN 'Indefinido Jornada Completa' THEN 150000
            WHEN 'Indefinido Jornada Parcial'  THEN 120000
            WHEN 'Plazo fijo'                   THEN  60000
            WHEN 'Honorarios'                  THEN  50000
          END
    )                                           AS total_pagar
FROM pub_profesional p      -- SINÓNIMO PÚBLICO: accede tabla sin schema
    JOIN pub_profesion pr ON pr.idprofesion = p.idprofesion
    JOIN pub_isapre i ON i.idisapre = p.idisapre
    JOIN pub_rangos rs ON p.sueldo BETWEEN rs.s_min AND rs.s_max
    JOIN pub_contrato tc ON tc.idtcontrato = p.idtcontrato
ORDER BY pr.nomprofesion, p.sueldo DESC, NVL(p.comision,0), p.rutprof;

COMMIT;  -- Confirma inserción exitosa

-- VERIFICACIÓN: Muestra datos insertados
SHOW USER;   
SELECT * FROM PRY2205_EFT.CARTOLA_PROFESIONALES;

-- =====================================================
-- CASO 2 (continuación): CONSULTAS USUARIO CONSULTOR
-- USER PRY2205_EFT_CON (rol_C: solo SELECT)
-- =====================================================
SHOW USER;  -- Confirma: PRY2205_EFT_CON ejecuta consultas

-- CONSULTAS DEMOSTRATIVAS CARTOLA_PROFESIONALES
SELECT COUNT(*) AS total_registros FROM PRY2205_EFT.CARTOLA_PROFESIONALES;
SELECT nombre_profesional, profesion, total_pagar
FROM PRY2205_EFT.CARTOLA_PROFESIONALES
ORDER BY total_pagar DESC;

-- =====================================================
-- CASO 3.1: CREACIÓN VISTA EMPRESAS_ASESORADAS
-- =====================================================
-- USER PRY2205_EFT (DATA OWNER crea vista)
SHOW USER;
CREATE OR REPLACE VIEW VW_EMPRESAS_ASESORADAS AS
SELECT
    e.rut_empresa || '-' || e.dv_empresa AS rut_empresa,
    e.nomempresa AS nombre_empresa,
    e.iva_declarado AS iva,
    TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecha_iniciacion_actividades)/12) AS anios_existencia,
    COUNT(*) AS total_asesorias_anuales,
    ROUND(COUNT(*) / 12, 2) AS asesorias_promedio,
    ROUND(e.iva_declarado * (ROUND(COUNT(*)/12,2) / 100)) AS devolucion_iva,
    CASE 
        WHEN ROUND(COUNT(*)/12,2) > 5 THEN 'CLIENTE PREMIUM'
        WHEN ROUND(COUNT(*)/12,2) BETWEEN 3 AND 5 THEN 'CLIENTE'
        ELSE 'CLIENTE POCO CONCURRIDO'
    END AS tipo_cliente,
    CASE 
        WHEN ROUND(COUNT(*)/12,2) > 5 THEN
            CASE WHEN COUNT(*) >= 7 THEN '1 ASESORIA GRATIS'
                 ELSE '1 ASESORIA 40% DE DESCUENTO'
            END
        WHEN ROUND(COUNT(*)/12,2) BETWEEN 3 AND 5 THEN
            CASE WHEN COUNT(*) = 5 THEN '1 ASESORIA 30% DE DESCUENTO'
                 ELSE '1 ASESORIA 20% DE DESCUENTO'
            END
        ELSE 'CAPTAR CLIENTE'
    END AS corresponde
FROM empresa e JOIN asesoria a ON a.idempresa = e.idempresa
WHERE EXTRACT(YEAR FROM a.fin) = EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY e.rut_empresa || '-' || e.dv_empresa, e.nomempresa, e.iva_declarado,
         TRUNC(MONTHS_BETWEEN(SYSDATE, e.fecha_iniciacion_actividades)/12)
ORDER BY e.nomempresa;

-- OTORGAR PERMISOS VISTA (menor privilegio)
GRANT SELECT ON vw_empresas_asesoradas TO PRY2205_EFT_CON;     -- CONSULTOR accede
GRANT SELECT ON VW_EMPRESAS_ASESORADAS TO PRY2205_EFT_DES;     -- DESarrollador accede
COMMIT;

-- =====================================================
-- CASO 3.1 (continuación): CONSULTAS VISTA
-- USER PRY2205_EFT_CON (permisos otorgados previamente)
-- =====================================================
SHOW USER;  -- Confirma usuario CONSULTOR

-- CONSULTAS VISTA (usa sinónimos implícitamente vía JOIN empresa/asesoria)
SELECT COUNT(*) AS total_empresas FROM PRY2205_EFT.VW_EMPRESAS_ASESORADAS;
SELECT COUNT(*) AS premium FROM PRY2205_EFT.VW_EMPRESAS_ASESORADAS 
WHERE tipo_cliente = 'CLIENTE PREMIUM';

-- =====================================================
-- CASO 3.2: OPTIMIZACIÓN PLAN EJECUCIÓN ÍNDICES
-- =====================================================
-- PLAN ANTES ÍNDICES (escaneo completo esperado)
EXPLAIN PLAN FOR SELECT * FROM vw_empresas_asesoradas;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- ELIMINAR ÍNDICES PREEXISTENTES (nombres específicos)
DROP INDEX idx_video_asesoria_idempresa;
DROP INDEX idx_video_asesoria_fin; 

-- CREAR ÍNDICES OPTIMIZADOS para JOIN (idempresa) y WHERE (fin)
CREATE INDEX idx_video_asesoria_idempresa ON asesoria(idempresa);  -- Acelera JOIN
CREATE INDEX idx_video_asesoria_fin ON asesoria(fin);              -- Acelera WHERE año

-- PLAN DESPUÉS ÍNDICES (INDEX RANGE SCAN esperado)
EXPLAIN PLAN FOR SELECT * FROM vw_empresas_asesoradas;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);


