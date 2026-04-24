import json
import os
import time
import boto3

def lambda_handler(event, context):
    dynamodb = boto3.resource("dynamodb")
    sqs      = boto3.client("sqs")
    table    = dynamodb.Table(os.environ["DYNAMODB_TABLE"])

    for record in event["Records"]:
        body     = json.loads(record["body"])
        trace_id = body["traceId"]

        # Guardar en DynamoDB con status INITIAL
        table.put_item(Item={
            "traceId":   trace_id,
            "userId":    body["userId"],
            "cardId":    body["cardId"],
            "service":   json.dumps(body["service"]),
            "status":    "INITIAL",
            "timestamp": str(int(time.time()))
        })

        # Simular procesamiento bancario
        time.sleep(5)

        # Enviar solo el traceId a check-balance-sqs
        sqs.send_message(
            QueueUrl=os.environ["CHECK_BALANCE_QUEUE_URL"],
            MessageBody=json.dumps({"traceId": trace_id})
        )

    return {"statusCode": 200}