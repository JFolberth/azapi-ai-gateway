from __future__ import annotations

import logging
import os
from collections.abc import Awaitable, Callable
from typing import Any
from urllib.parse import urlsplit

os.environ.setdefault("OTEL_INSTRUMENTATION_GENAI_CAPTURE_MESSAGE_CONTENT", "false")
os.environ.setdefault("ENABLE_SENSITIVE_DATA", "false")
os.environ.setdefault("APPLICATIONINSIGHTS_AUTH_MODE", "entra")

from agent_framework import (  # noqa: E402
    Agent,
    ChatContext,
    ChatMiddleware,
    ChatResponse,
    ChatResponseUpdate,
)
from agent_framework.openai import OpenAIChatClient  # noqa: E402
from agent_framework_foundry_hosting import ResponsesHostServer  # noqa: E402
from azure.identity.aio import ManagedIdentityCredential, get_bearer_token_provider  # noqa: E402
from openai import AsyncOpenAI, DefaultAsyncHttpxClient  # noqa: E402
from openai.types.responses import ResponseErrorEvent, ResponseStreamEvent  # noqa: E402

GATEWAY_TOKEN_SCOPE = "https://ai.gateway.azure.com/.default"
LOG = logging.getLogger("foundry.agent")
MODEL_ERROR_CODES = ("rate_limit_exceeded", "server_error", "invalid_prompt")
MODEL_INCOMPLETE_REASONS = ("max_output_tokens", "max_messages", "content_filter", "steered")


def safe_diagnostic(value: Any, allowed: tuple[str, ...]) -> str:
    if type(value) is str and value in allowed:
        return value
    return "unknown"


def field(value: Any, name: str) -> Any:
    if isinstance(value, dict):
        return value.get(name)
    return getattr(value, name, None)


class SafeOpenAIChatClient(OpenAIChatClient):
    def _parse_chunk_from_openai(
        self,
        event: ResponseStreamEvent,
        options: dict[str, Any],
        function_call_ids: dict[int, tuple[str, str]],
        seen_reasoning_delta_item_ids: set[str] | None = None,
    ) -> ChatResponseUpdate:
        if event.type == "error":
            code = safe_diagnostic(field(event, "code"), MODEL_ERROR_CODES)
            LOG.warning("Model stream did not complete: event=error code=%s", code)
            event = ResponseErrorEvent(
                type="error",
                sequence_number=0,
                code=code,
                message="Model response did not complete.",
                param=None,
            )
        return super()._parse_chunk_from_openai(
            event, options, function_call_ids, seen_reasoning_delta_item_ids
        )


class RequireCompletedModelStream(ChatMiddleware):
    async def process(
        self,
        context: ChatContext,
        call_next: Callable[[], Awaitable[None]],
    ) -> None:
        if context.stream:
            completed = False

            def check_update(update: ChatResponseUpdate) -> ChatResponseUpdate:
                nonlocal completed
                event = update.raw_representation
                kind = safe_diagnostic(
                    field(event, "type"),
                    (
                        "error",
                        "response.failed",
                        "response.incomplete",
                        "response.cancelled",
                        "response.completed",
                    ),
                )
                if kind in ("error", "response.failed"):
                    error = event if kind == "error" else field(field(event, "response"), "error")
                    code = safe_diagnostic(field(error, "code"), MODEL_ERROR_CODES)
                    LOG.warning("Model stream did not complete: event=%s code=%s", kind, code)
                    raise RuntimeError("Model response did not complete.")
                if kind == "response.incomplete":
                    response = field(event, "response")
                    details = field(response, "incomplete_details")
                    reason = safe_diagnostic(field(details, "reason"), MODEL_INCOMPLETE_REASONS)
                    LOG.warning("Model stream did not complete: event=%s reason=%s", kind, reason)
                    raise RuntimeError("Model response did not complete.")
                if kind == "response.cancelled":
                    LOG.warning("Model stream did not complete: event=%s", kind)
                    raise RuntimeError("Model response did not complete.")
                if kind == "response.completed":
                    completed = True
                return update

            def check_result(response: ChatResponse[Any]) -> ChatResponse[Any]:
                if not completed:
                    LOG.warning("Model stream ended without a completion event")
                    raise RuntimeError("Model stream ended before completion.")
                return response

            context.stream_transform_hooks.append(check_update)
            context.stream_result_hooks.append(check_result)
        await call_next()


def required_setting(name: str) -> str:
    value = os.environ.get(name, "")
    if not value or value != value.strip():
        raise ValueError(f"{name} must be set and must not contain surrounding whitespace.")
    return value


def validated_gateway_endpoint(value: str):
    try:
        endpoint = urlsplit(value)
        port = endpoint.port
    except ValueError as error:
        raise ValueError("AI_GATEWAY_BASE_URL is not a valid HTTPS gateway URL.") from error

    path = endpoint.path.rstrip("/")
    if (
        endpoint.scheme != "https"
        or not endpoint.hostname
        or endpoint.username is not None
        or endpoint.password is not None
        or port not in (None, 443)
        or endpoint.query
        or endpoint.fragment
        or not path.endswith("/models/openai/v1")
        or any(segment in (".", "..") for segment in path.split("/"))
    ):
        raise ValueError(
            "AI_GATEWAY_BASE_URL must be an HTTPS gateway model API base URL "
            "ending in /models/openai/v1, without credentials, a nonstandard port, "
            "query, or fragment."
        )
    return endpoint, path


def create_server() -> ResponsesHostServer:
    base_url = required_setting("AI_GATEWAY_BASE_URL")
    endpoint, gateway_path = validated_gateway_endpoint(base_url)
    model_alias = required_setting("AI_GATEWAY_MODEL_ALIAS")
    if any(character.isspace() for character in model_alias):
        raise ValueError("AI_GATEWAY_MODEL_ALIAS must not contain whitespace.")

    credential = ManagedIdentityCredential()
    token_provider = get_bearer_token_provider(credential, GATEWAY_TOKEN_SCOPE)

    async def authorize_gateway(request: Any) -> None:
        request_url = request.url
        if (
            request_url.scheme != "https"
            or request_url.host != endpoint.hostname
            or request_url.port not in (None, 443)
            or request_url.path != f"{gateway_path}/responses"
            or request.method != "POST"
        ):
            raise ValueError("Model transport refused a request outside the configured HTTPS gateway endpoint.")

    transport = DefaultAsyncHttpxClient(
        event_hooks={"request": [authorize_gateway]},
        follow_redirects=False,
        timeout=60.0,
    )
    gateway = AsyncOpenAI(
        base_url=base_url.rstrip("/") + "/",
        api_key=token_provider,
        timeout=60.0,
        max_retries=0,
        http_client=transport,
    )
    client = SafeOpenAIChatClient(model=model_alias, async_client=gateway)
    agent = Agent(
        client=client,
        middleware=[RequireCompletedModelStream()],
        name="minimal-foundry-agent",
        instructions="You are a helpful assistant. Answer clearly and accurately.",
        default_options={"store": False},
    )
    server = ResponsesHostServer(agent=agent, history_source="agent_server")

    @server.shutdown_handler
    async def close_clients() -> None:
        try:
            await agent.close()
        finally:
            try:
                await gateway.close()
            finally:
                await credential.close()

    return server


if __name__ == "__main__":
    create_server().run()
