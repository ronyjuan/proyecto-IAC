import json
import os
import ssl

import boto3
import pg8000.dbapi

secrets = boto3.client("secretsmanager")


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
    """Descuenta inventario por cada pedido confirmado.

    La app publica en SQS un mensaje por pedido confirmado con la forma:
        {"pedido_id": 123, "items": [{"producto_id": 1, "cantidad": 2}]}
    Las tablas (pedidos, pedido_items, inventario) las crea la aplicación
    con sus migraciones.
    """
    procesados = 0
    conn = connect()
    try:
        cur = conn.cursor()
        for record in event.get("Records", []):
            body = json.loads(record["body"])
            pedido_id = body["pedido_id"]
            for item in body.get("items", []):
                cur.execute(
                    """
                    UPDATE inventario
                       SET stock = stock - %s,
                           actualizado_en = now()
                     WHERE producto_id = %s
                       AND stock >= %s
                    """,
                    (item["cantidad"], item["producto_id"], item["cantidad"]),
                )
                if cur.rowcount == 0:
                    raise RuntimeError(
                        f"Stock insuficiente para producto {item['producto_id']} (pedido {pedido_id})"
                    )
            cur.execute(
                "UPDATE pedidos SET inventario_descontado = true WHERE id = %s",
                (pedido_id,),
            )
            procesados += 1
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()

    print(f"pedidos procesados: {procesados}")
    return {"procesados": procesados}
