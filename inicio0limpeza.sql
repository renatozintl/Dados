CONNECT usuario/senha@HOST:1521/SERVICE_NAME

-- Garante saída na tela e no arquivo de spool
SET TERMOUT ON
SET ECHO OFF
SET FEEDBACK OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

SPOOL C:\Senior\tsi\Usiminas-Conex-18_67\Scripts\log_limpeza.txt

PROMPT ==========================================
PROMPT [1/5] Conectado. Iniciando limpeza do schema CP_TELEMAT...
PROMPT ==========================================

DECLARE
    v_owner VARCHAR2(30) := 'CP_TELEMAT';
    v_sql   VARCHAR2(1000);
    v_qtd   NUMBER := 0;
BEGIN
    DBMS_APPLICATION_INFO.SET_MODULE('LIMPEZA_CP_TELEMAT', '1. Jobs');
    FOR r IN (SELECT JOB_NAME FROM DBA_SCHEDULER_JOBS WHERE OWNER = v_owner) LOOP
        BEGIN
            DBMS_APPLICATION_INFO.SET_CLIENT_INFO('Job: ' || r.JOB_NAME);
            DBMS_SCHEDULER.DROP_JOB(job_name => '"' || v_owner || '"."' || r.JOB_NAME || '"', force => TRUE);
            DBMS_OUTPUT.PUT_LINE('Scheduler Job removido: ' || r.JOB_NAME);
            v_qtd := v_qtd + 1;
        EXCEPTION WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Erro job ' || r.JOB_NAME || ': ' || SQLERRM);
        END;
    END LOOP;

    DBMS_APPLICATION_INFO.SET_ACTION('2. Materialized Views');
    FOR r IN (SELECT MVIEW_NAME FROM DBA_MVIEWS WHERE OWNER = v_owner) LOOP
        BEGIN
            DBMS_APPLICATION_INFO.SET_CLIENT_INFO('MView: ' || r.MVIEW_NAME);
            EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW "' || v_owner || '"."' || r.MVIEW_NAME || '"';
            DBMS_OUTPUT.PUT_LINE('MView removida: ' || r.MVIEW_NAME);
            v_qtd := v_qtd + 1;
        EXCEPTION WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Erro MView ' || r.MVIEW_NAME || ': ' || SQLERRM);
        END;
    END LOOP;

    DBMS_APPLICATION_INFO.SET_ACTION('3. Tabelas');
    FOR r IN (SELECT TABLE_NAME FROM DBA_TABLES WHERE OWNER = v_owner AND IOT_NAME IS NULL) LOOP
        BEGIN
            DBMS_APPLICATION_INFO.SET_CLIENT_INFO('Tabela: ' || r.TABLE_NAME);
            v_sql := 'DROP TABLE "' || v_owner || '"."' || r.TABLE_NAME || '" CASCADE CONSTRAINTS PURGE';
            EXECUTE IMMEDIATE v_sql;
            DBMS_OUTPUT.PUT_LINE('Tabela removida: ' || r.TABLE_NAME);
            v_qtd := v_qtd + 1;
        EXCEPTION WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Erro tabela ' || r.TABLE_NAME || ': ' || SQLERRM);
        END;
    END LOOP;

    DBMS_APPLICATION_INFO.SET_ACTION('4. Demais Objetos');
    FOR r IN (
        SELECT OBJECT_TYPE, OBJECT_NAME
        FROM DBA_OBJECTS
        WHERE OWNER = v_owner
          AND OBJECT_TYPE IN (
              'VIEW', 'SEQUENCE', 'SYNONYM', 'PROCEDURE', 'FUNCTION',
              'PACKAGE', 'TRIGGER', 'TYPE', 'DATABASE LINK', 'LIBRARY', 'JAVA SOURCE', 'JAVA CLASS'
          )
        ORDER BY DECODE(OBJECT_TYPE, 'TYPE', 2, 'PACKAGE', 3, 1)
    ) LOOP
        BEGIN
            DBMS_APPLICATION_INFO.SET_CLIENT_INFO(r.OBJECT_TYPE || ': ' || r.OBJECT_NAME);
            IF r.OBJECT_TYPE = 'TYPE' THEN
                v_sql := 'DROP TYPE "' || v_owner || '"."' || r.OBJECT_NAME || '" FORCE';
            ELSE
                v_sql := 'DROP ' || r.OBJECT_TYPE || ' "' || v_owner || '"."' || r.OBJECT_NAME || '"';
            END IF;
            EXECUTE IMMEDIATE v_sql;
            DBMS_OUTPUT.PUT_LINE(r.OBJECT_TYPE || ' removido: ' || r.OBJECT_NAME);
            v_qtd := v_qtd + 1;
        EXCEPTION WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Erro ' || r.OBJECT_TYPE || ' ' || r.OBJECT_NAME || ': ' || SQLERRM);
        END;
    END LOOP;

    DBMS_APPLICATION_INFO.SET_ACTION('5. Recycle Bin');
    FOR r IN (SELECT OBJECT_NAME, TYPE FROM DBA_RECYCLEBIN WHERE OWNER = v_owner) LOOP
        BEGIN
            IF r.TYPE = 'TABLE' THEN
                EXECUTE IMMEDIATE 'PURGE TABLE "' || v_owner || '"."' || r.OBJECT_NAME || '"';
            ELSIF r.TYPE = 'INDEX' THEN
                EXECUTE IMMEDIATE 'PURGE INDEX "' || v_owner || '"."' || r.OBJECT_NAME || '"';
            END IF;
        EXCEPTION WHEN OTHERS THEN
            NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Total de objetos processados: ' || v_qtd || ' ---');
END;
/

PROMPT ==========================================
PROMPT Limpeza finalizada! Conferindo objetos restantes:
PROMPT ==========================================

SELECT OBJECT_TYPE, COUNT(*) AS RESTANTES
FROM DBA_OBJECTS
WHERE OWNER = 'CP_TELEMAT'
GROUP BY OBJECT_TYPE;

SPOOL OFF;
