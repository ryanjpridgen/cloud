import asyncio
import hashlib
import hmac
import json
import logging
import os
from urllib.parse import quote

import websockets
from fastapi import FastAPI, WebSocket, WebSocketDisconnect

logger = logging.getLogger("voice-media-bridge")

SYSTEM_INSTRUCTIONS = """
Eres un asistente de voz amable y breve para llamadas de México. Habla en español de México.
Mantén una conversación natural y responde preguntas generales. Este servicio solo conversa:
no envía mensajes, no verifica identidades, no ejecuta herramientas y no accede a recursos de Azure.
Si te piden realizar una acción externa, explica que no puedes hacerla durante esta llamada.
""".strip()

app = FastAPI()


@app.get("/")
async def health() -> dict[str, str]:
    return {"service": "voice-media-bridge", "status": "ready"}


def _valid_session_token(call_sid: str, caller: str, supplied_token: str) -> bool:
    signing_key = os.environ.get("VOICE_SESSION_SIGNING_KEY", "")
    if not signing_key or not call_sid or not caller or not supplied_token:
        return False
    message = f"{call_sid}\n{caller}".encode("utf-8")
    expected = hmac.new(signing_key.encode("utf-8"), message, hashlib.sha256).hexdigest()
    return hmac.compare_digest(supplied_token, expected)


async def _wait_for_stream_start(websocket: WebSocket) -> dict | None:
    while True:
        event = await asyncio.wait_for(websocket.receive_json(), timeout=20)
        if event.get("event") == "start":
            return event
        if event.get("event") == "stop":
            return None


async def _send_openai(openai_socket, send_lock: asyncio.Lock, event: dict) -> None:
    async with send_lock:
        await openai_socket.send(json.dumps(event, separators=(",", ":")))


@app.websocket("/media-stream")
async def media_stream(websocket: WebSocket) -> None:
    """Bridge one Twilio Media Stream and one OpenAI Realtime session."""
    await websocket.accept()

    try:
        start_event = await _wait_for_stream_start(websocket)
        if start_event is None:
            return

        start = start_event.get("start", {})
        parameters = start.get("customParameters", {})
        call_sid = str(parameters.get("callSid", ""))
        caller = str(parameters.get("caller", ""))
        session_token = str(parameters.get("sessionToken", ""))
        stream_sid = str(start.get("streamSid", ""))

        if call_sid != str(start.get("callSid", "")) or not _valid_session_token(
            call_sid, caller, session_token
        ):
            logger.warning("Rejected a media stream with an invalid call token.")
            await websocket.close(code=1008, reason="Invalid call session")
            return

        api_key = os.environ.get("OPENAI_API_KEY", "")
        if not api_key:
            logger.error("Voice media bridge is missing its OpenAI API key.")
            await websocket.close(code=1011, reason="Voice service unavailable")
            return

        model = os.environ.get("OPENAI_REALTIME_MODEL", "gpt-realtime")
        realtime_url = f"wss://api.openai.com/v1/realtime?model={quote(model, safe='')}"
        async with websockets.connect(
            realtime_url,
            additional_headers={"Authorization": f"Bearer {api_key}"},
            open_timeout=15,
            ping_interval=20,
            ping_timeout=20,
            max_size=4 * 1024 * 1024,
        ) as openai_socket:
            send_lock = asyncio.Lock()
            await _send_openai(
                openai_socket,
                send_lock,
                {
                    "type": "session.update",
                    "session": {
                        "type": "realtime",
                        "model": model,
                        "output_modalities": ["audio"],
                        "audio": {
                            "input": {
                                "format": {"type": "audio/pcmu"},
                                "turn_detection": {"type": "server_vad"},
                            },
                            "output": {
                                "format": {"type": "audio/pcmu"},
                                "voice": os.environ.get("OPENAI_REALTIME_VOICE", "marin"),
                            },
                        },
                        "instructions": SYSTEM_INSTRUCTIONS,
                    },
                },
            )
            greeting_requested = False

            async def twilio_to_openai() -> None:
                async for raw_message in websocket.iter_text():
                    event = json.loads(raw_message)
                    if event.get("streamSid") not in (None, stream_sid):
                        continue
                    if event.get("event") == "media":
                        await _send_openai(
                            openai_socket,
                            send_lock,
                            {
                                "type": "input_audio_buffer.append",
                                "audio": event.get("media", {}).get("payload", ""),
                            },
                        )
                    elif event.get("event") == "stop":
                        return

            async def openai_to_twilio() -> None:
                nonlocal greeting_requested
                async for raw_message in openai_socket:
                    event = json.loads(raw_message)
                    event_type = event.get("type", "")
                    if event_type == "session.updated" and not greeting_requested:
                        greeting_requested = True
                        await _send_openai(
                            openai_socket,
                            send_lock,
                            {
                                "type": "response.create",
                                "response": {
                                    "instructions": "Saluda brevemente en español y empieza una conversación natural.",
                                    "output_modalities": ["audio"],
                                },
                            },
                        )
                    elif event_type in ("response.output_audio.delta", "response.audio.delta"):
                        payload = event.get("delta")
                        if payload:
                            await websocket.send_json(
                                {
                                    "event": "media",
                                    "streamSid": stream_sid,
                                    "media": {"payload": payload},
                                }
                            )
                    elif event_type == "input_audio_buffer.speech_started":
                        await websocket.send_json({"event": "clear", "streamSid": stream_sid})
                    elif event_type == "error":
                        # Do not log event payloads, which can contain conversation data.
                        logger.warning("OpenAI Realtime returned an error event.")

            readers = {
                asyncio.create_task(twilio_to_openai()),
                asyncio.create_task(openai_to_twilio()),
            }
            done, pending = await asyncio.wait(readers, return_when=asyncio.FIRST_COMPLETED)
            for task in pending:
                task.cancel()
            await asyncio.gather(*readers, return_exceptions=True)
            for task in done:
                if task.cancelled():
                    continue
                error = task.exception()
                if error and not isinstance(error, WebSocketDisconnect):
                    raise error

    except (WebSocketDisconnect, asyncio.TimeoutError):
        return
    except Exception:
        logger.exception("Voice media stream ended because of a server error.")
        try:
            await websocket.close(code=1011, reason="Voice service error")
        except Exception:
            pass
