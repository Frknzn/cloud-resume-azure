"""Visitor counter for the Cloud Resume Challenge.

POST /api/visitors -> atomically increments the counter in Cosmos DB
and returns {"count": <int>}.
"""
import json
import logging
import os

import azure.functions as func
from azure.cosmos import CosmosClient
from azure.cosmos.exceptions import CosmosHttpResponseError, CosmosResourceNotFoundError

COUNTER_ID = "visitors"

app = func.FunctionApp(http_auth_level=func.AuthLevel.ANONYMOUS)

_container = None


def get_container():
    """Create the Cosmos client once per worker and reuse it across invocations."""
    global _container
    if _container is None:
        client = CosmosClient.from_connection_string(os.environ["COSMOS_CONNECTION"])
        _container = client.get_database_client(os.environ["COSMOS_DB"]).get_container_client(
            os.environ["COSMOS_CONTAINER"]
        )
    return _container


def increment(container) -> int:
    """Atomic server-side increment; creates the document on first use."""
    try:
        item = container.patch_item(
            item=COUNTER_ID,
            partition_key=COUNTER_ID,
            patch_operations=[{"op": "incr", "path": "/count", "value": 1}],
        )
        return int(item["count"])
    except CosmosResourceNotFoundError:
        try:
            container.create_item({"id": COUNTER_ID, "count": 1})
            return 1
        except CosmosHttpResponseError as exc:
            if exc.status_code != 409:  # 409: another request created it first
                raise
            return increment(container)


def json_response(body: dict, status: int = 200) -> func.HttpResponse:
    return func.HttpResponse(
        json.dumps(body),
        status_code=status,
        mimetype="application/json",
        headers={"Cache-Control": "no-store"},
    )


@app.route(route="visitors", methods=["POST"])
def visitors(req: func.HttpRequest) -> func.HttpResponse:
    try:
        return json_response({"count": increment(get_container())})
    except Exception:
        logging.exception("Visitor counter update failed")
        return json_response({"error": "counter unavailable"}, status=503)
