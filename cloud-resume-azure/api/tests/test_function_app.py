"""Unit tests for the visitor counter.

Cosmos DB is mocked at the SDK boundary: these tests check our logic
(increment, first-run creation, race handling, error response), not Azure.
"""
import json
from unittest.mock import MagicMock

import azure.functions as func
import pytest
from azure.cosmos.exceptions import CosmosHttpResponseError, CosmosResourceNotFoundError

import function_app


def make_request() -> func.HttpRequest:
    return func.HttpRequest(method="POST", url="/api/visitors", body=b"")


def call_handler(req: func.HttpRequest) -> func.HttpResponse:
    return function_app.visitors.build().get_user_function()(req)


@pytest.fixture
def container(monkeypatch):
    fake = MagicMock()
    monkeypatch.setattr(function_app, "get_container", lambda: fake)
    return fake


def test_increments_existing_counter(container):
    container.patch_item.return_value = {"id": "visitors", "count": 42}

    assert function_app.increment(container) == 42
    kwargs = container.patch_item.call_args.kwargs
    assert kwargs["item"] == "visitors"
    assert kwargs["partition_key"] == "visitors"
    assert kwargs["patch_operations"] == [{"op": "incr", "path": "/count", "value": 1}]
    container.create_item.assert_not_called()


def test_creates_counter_on_first_visit(container):
    container.patch_item.side_effect = CosmosResourceNotFoundError(status_code=404, message="not found")

    assert function_app.increment(container) == 1
    container.create_item.assert_called_once_with({"id": "visitors", "count": 1})


def test_concurrent_first_visit_falls_back_to_increment(container):
    container.patch_item.side_effect = [
        CosmosResourceNotFoundError(status_code=404, message="not found"),
        {"id": "visitors", "count": 2},
    ]
    container.create_item.side_effect = CosmosHttpResponseError(status_code=409, message="conflict")

    assert function_app.increment(container) == 2
    assert container.patch_item.call_count == 2


def test_handler_returns_count_as_json(container):
    container.patch_item.return_value = {"id": "visitors", "count": 7}

    resp = call_handler(make_request())

    assert resp.status_code == 200
    assert resp.mimetype == "application/json"
    assert json.loads(resp.get_body()) == {"count": 7}
    assert resp.headers["Cache-Control"] == "no-store"


def test_handler_hides_internal_errors(container):
    container.patch_item.side_effect = CosmosHttpResponseError(
        status_code=500, message="secret internal detail"
    )

    resp = call_handler(make_request())

    assert resp.status_code == 503
    body = resp.get_body().decode()
    assert json.loads(body) == {"error": "counter unavailable"}
    assert "secret" not in body
