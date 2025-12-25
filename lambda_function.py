import json
import boto3
import uuid
from datetime import datetime
from decimal import Decimal

dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table("reviews-table")

def decimal_to_native(obj):
    if isinstance(obj, list):
        return [decimal_to_native(i) for i in obj]
    elif isinstance(obj, dict):
        return {k: decimal_to_native(v) for k, v in obj.items()}
    elif isinstance(obj, Decimal):
        return int(obj)
    else:
        return obj

def response(status, body):
    return {
        "statusCode": status,
        "headers": {
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Headers": "Content-Type",
            "Access-Control-Allow-Methods": "OPTIONS,GET,POST"
        },
        "body": json.dumps(body)
    }

def lambda_handler(event, context):
    method = event.get("httpMethod")

    # CORS
    if method == "OPTIONS":
        return response(200, "OK")

    # CREATE review
    if method == "POST":
        body = json.loads(event["body"])

        item = {
            "review_id": str(uuid.uuid4()),
            "created_at": datetime.utcnow().isoformat(),
            "name": body["name"],
            "rating": int(body["rating"]),
            "review": body["review"]
        }

        table.put_item(Item=item)
        return response(200, {"message": "Review saved successfully"})

    # READ reviews
    if method == "GET":
        result = table.scan()
        items = decimal_to_native(result.get("Items", []))
        return response(200, items)

    return response(400, {"error": "Unsupported method"})
