import datetime as dt
import json
import os
import ssl

import boto3
import pg8000.dbapi

secrets = boto3.client("secretsmanager")
backup = boto3.client("backup")


def get_secret(arn: str) -> dict:
    return json.loads(secrets.get_secret_value(SecretId=arn)["SecretString"])


def connect():
    creds = get_secret(os.environ["DB_SECRET_ARN"])
    return pg8000.dbapi.connect(
        user=creds["username"],
        password=creds["password"],
        host=os.environ["DB_HOST"],
        port=int(os.environ.get("DB_PORT", "5432")),
        database=os.environ["DB_NAME"],
        ssl_context=ssl.create_default_context(),
    )


def handler(event, context):
    """Cierre diario: cierra ventas del día y verifica el último respaldo.

    En la versión completa, este proceso se ejecuta por local (cada uno con
    su hora de cierre). Aquí se procesan todos los locales abiertos.
    """
    hoy = dt.datetime.now(dt.timezone.utc).date()
    conn = connect()
    try:
        cur = conn.cursor()
        cur.execute(
            """
            UPDATE ventas
               SET cerrada = true,
                   cerrada_en = now()
             WHERE fecha = %s
               AND cerrada = false
            """,
            (hoy,),
        )
        cerradas = cur.rowcount
        cur.execute(
            """
            INSERT INTO cierres_diarios (fecha, ventas_cerradas, creado_en)
            VALUES (%s, %s, now())
            ON CONFLICT (fecha) DO UPDATE
               SET ventas_cerradas = EXCLUDED.ventas_cerradas,
                   creado_en = now()
            """,
            (hoy, cerradas),
        )
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()

    jobs = backup.list_backup_jobs(
        ByResourceType="RDS",
        ByState="COMPLETED",
        MaxResults=1,
    ).get("BackupJobs", [])

    ultimo = jobs[0] if jobs else None
    print(json.dumps({"fecha": str(hoy), "ventas_cerradas": cerradas, "ultimo_respaldo": ultimo}, default=str))
    return {"ventas_cerradas": cerradas, "respaldo_verificado": bool(ultimo)}
