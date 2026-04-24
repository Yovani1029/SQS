import json
import os
import time
import boto3
import requests

def lambda_handler(event, context):
    dynamodb = boto3.resource("dynamodb")
    sqs      = boto3.client("sqs")
    table    = dynamodb.Table(os.environ["DYNAMODB_TABLE"])

    for record in event["Records"]:
        body     = json.loads(record["body"])
        trace_id = body["traceId"]

        # Actualizar status a IN_PROGRESS
        table.update_item(
            Key={"traceId": trace_id},
            UpdateExpression="SET #s = :s",
            ExpressionAttributeNames={"#s": "status"},
            ExpressionAttributeValues={":s": "IN_PROGRESS"}
        )

        item    = table.get_item(Key={"traceId": trace_id}).get("Item", {})
        card_id = item.get("cardId")
        user_id = item.get("userId")
        service = json.loads(item.get("service", "{}"))
        amount  = float(service.get("price", 0))

        print(f"cardId: {card_id}, userId: {user_id}, amount: {amount}")

        try:
            # Consultar tarjetas del usuario en el API de cards del compañero
            cards_api = os.environ["FIRST_CORTE_CARDS_API_URL"]
            response  = requests.get(f"{cards_api}/card/{user_id}", timeout=10)
            cards     = response.json()

            print(f"Cards response: {cards}")

            # Buscar la tarjeta específica por cardId
            card    = next((c for c in cards if c.get("uuid") == card_id), None)

            if not card:
                raise Exception("Tarjeta no encontrada en el API de cards")

            balance = float(card.get("balance", 0))
            print(f"Balance: {balance}, Amount: {amount}")

            time.sleep(5)

            if balance >= amount:
                sqs.send_message(
                    QueueUrl=os.environ["TRANSACTION_QUEUE_URL"],
                    MessageBody=json.dumps({"traceId": trace_id})
                )
            else:
                table.update_item(
                    Key={"traceId": trace_id},
                    UpdateExpression="SET #s = :s, #e = :e",
                    ExpressionAttributeNames={"#s": "status", "#e": "error"},
                    ExpressionAttributeValues={
                        ":s": "FAILED",
                        ":e": "Saldo insuficiente"
                    }
                )

        except Exception as e:
            print(f"ERROR: {str(e)}")
            table.update_item(
                Key={"traceId": trace_id},
                UpdateExpression="SET #s = :s, #e = :e",
                ExpressionAttributeNames={"#s": "status", "#e": "error"},
                ExpressionAttributeValues={":s": "FAILED", ":e": str(e)}
            )

    return {"statusCode": 200}