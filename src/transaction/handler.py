import json
import os
import time
import boto3
import requests

def lambda_handler(event, context):
    dynamodb = boto3.resource("dynamodb")
    table    = dynamodb.Table(os.environ["DYNAMODB_TABLE"])

    for record in event["Records"]:
        body     = json.loads(record["body"])
        trace_id = body["traceId"]

        item    = table.get_item(Key={"traceId": trace_id}).get("Item", {})
        card_id = item.get("cardId")
        service = json.loads(item.get("service", "{}"))
        amount  = service.get("price", 0)
        merchant = service.get("proveedor", "Servicio")  # ← usamos proveedor como merchant

        try:
            txn_url = os.environ["FIRST_CORTE_TXN_API_URL"]
            purchase_response = requests.post(
                f"{txn_url}/transactions/purchase",
                json={
                    "cardId":   card_id,
                    "amount":   amount,
                    "merchant": merchant
                },
                timeout=10
            )

            print(f"Purchase response: {purchase_response.status_code} - {purchase_response.text}")

            time.sleep(5)

            if purchase_response.status_code == 200:
                table.update_item(
                    Key={"traceId": trace_id},
                    UpdateExpression="SET #s = :s",
                    ExpressionAttributeNames={"#s": "status"},
                    ExpressionAttributeValues={":s": "FINISH"}
                )
            else:
                table.update_item(
                    Key={"traceId": trace_id},
                    UpdateExpression="SET #s = :s, #e = :e",
                    ExpressionAttributeNames={"#s": "status", "#e": "error"},
                    ExpressionAttributeValues={
                        ":s": "FAILED",
                        ":e": purchase_response.text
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