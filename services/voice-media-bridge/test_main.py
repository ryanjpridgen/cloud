import asyncio
import hashlib
import hmac
import json
import os
import threading
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient
from starlette.websockets import WebSocketDisconnect

import main


class FakeRealtimeSocket:
    def __init__(self):
        self.events = asyncio.Queue()
        self.sent_events = []
        self.audio_output_sent = threading.Event()
        self.audio_input_received = threading.Event()
        self.closed = threading.Event()

    async def __aenter__(self):
        return self

    async def __aexit__(self, _exc_type, _exc, _traceback):
        self.events.put_nowait(None)
        self.closed.set()

    async def send(self, raw_event):
        event = json.loads(raw_event)
        self.sent_events.append(event)

        if event.get("type") == "session.update":
            self.events.put_nowait(json.dumps({"type": "session.updated"}))
        elif event.get("type") == "response.create":
            self.events.put_nowait(
                json.dumps({"type": "response.output_audio.delta", "delta": "dGVzdC1hdWRpbw=="})
            )
        elif event.get("type") == "input_audio_buffer.append":
            self.audio_input_received.set()

    def __aiter__(self):
        return self

    async def __anext__(self):
        event = await self.events.get()
        if event is None:
            raise StopAsyncIteration
        if json.loads(event).get("type") == "response.output_audio.delta":
            self.audio_output_sent.set()
        return event


class VoiceBridgeTests(unittest.TestCase):
    def setUp(self):
        self.previous_environment = {
            name: os.environ.get(name)
            for name in ("VOICE_SESSION_SIGNING_KEY", "OPENAI_API_KEY", "OPENAI_REALTIME_MODEL")
        }
        os.environ["VOICE_SESSION_SIGNING_KEY"] = "local-test-signing-key"
        os.environ["OPENAI_API_KEY"] = "test-api-key"
        os.environ["OPENAI_REALTIME_MODEL"] = "gpt-realtime"

    def tearDown(self):
        for name, value in self.previous_environment.items():
            if value is None:
                os.environ.pop(name, None)
            else:
                os.environ[name] = value

    def _session_start_event(self, token):
        return {
            "event": "start",
            "start": {
                "callSid": "CA1234567890",
                "streamSid": "MZ1234567890",
                "customParameters": {
                    "callSid": "CA1234567890",
                    "caller": "+521234567890",
                    "sessionToken": token,
                },
            },
        }

    def _token(self):
        message = "CA1234567890\n+521234567890".encode("utf-8")
        return hmac.new(b"local-test-signing-key", message, hashlib.sha256).hexdigest()

    def test_health_does_not_require_azure_or_tool_configuration(self):
        with TestClient(main.app) as client:
            response = client.get("/")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"service": "voice-media-bridge", "status": "ready"})

    def test_media_audio_flows_both_directions_without_tools(self):
        realtime = FakeRealtimeSocket()

        with patch.object(main.websockets, "connect", return_value=realtime):
            with TestClient(main.app) as client:
                with client.websocket_connect("/media-stream") as twilio:
                    twilio.send_json(self._session_start_event(self._token()))
                    outgoing = twilio.receive_json()
                    self.assertEqual(outgoing["event"], "media")
                    self.assertEqual(outgoing["streamSid"], "MZ1234567890")
                    self.assertEqual(outgoing["media"]["payload"], "dGVzdC1hdWRpbw==")

                    twilio.send_json(
                        {
                            "event": "media",
                            "streamSid": "MZ1234567890",
                            "media": {"payload": "dHdpbGlvLW11bGF3"},
                        }
                    )
                    self.assertTrue(realtime.audio_input_received.wait(timeout=3))

                    session_update = next(
                        event for event in realtime.sent_events if event.get("type") == "session.update"
                    )
                    self.assertNotIn("tools", session_update["session"])
                    self.assertFalse(
                        any(event.get("type", "").startswith("conversation.item.create") for event in realtime.sent_events)
                    )
                    twilio.send_json({"event": "stop", "streamSid": "MZ1234567890"})
                    self.assertTrue(realtime.closed.wait(timeout=3))

    def test_invalid_call_token_is_rejected_before_openai_connects(self):
        with patch.object(main.websockets, "connect", side_effect=AssertionError("must not connect")):
            with TestClient(main.app) as client:
                with client.websocket_connect("/media-stream") as twilio:
                    twilio.send_json(self._session_start_event("invalid"))
                    with self.assertRaises(WebSocketDisconnect) as disconnect:
                        twilio.receive_json()

        self.assertEqual(disconnect.exception.code, 1008)


if __name__ == "__main__":
    unittest.main()
