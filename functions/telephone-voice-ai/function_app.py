import hashlib
import hmac
import os
import re
from urllib.parse import parse_qsl

import azure.functions as func
from twilio.request_validator import RequestValidator
from twilio.twiml.voice_response import Connect, Stream, VoiceResponse

app = func.FunctionApp()


def _session_token(call_sid: str, caller: str) -> str:
    signing_key = os.environ.get("VOICE_SESSION_SIGNING_KEY", "")
    if not signing_key:
        raise RuntimeError("Voice session signing key is not configured.")

    message = f"{call_sid}\n{caller}".encode("utf-8")
    return hmac.new(signing_key.encode("utf-8"), message, hashlib.sha256).hexdigest()


def _is_mexican_e164(phone_number: str) -> bool:
    return re.fullmatch(r"\+52\d{10}", phone_number) is not None


@app.route(route="voice/incoming", methods=["POST"], auth_level=func.AuthLevel.ANONYMOUS)
async def incoming_call(req: func.HttpRequest) -> func.HttpResponse:
    """Validate Twilio's signed webhook and return TwiML for its media stream."""
    auth_token = os.environ.get("TWILIO_AUTH_TOKEN", "")
    media_stream_url = os.environ.get("VOICE_MEDIA_STREAM_URL", "")
    if not auth_token or not media_stream_url:
        return func.HttpResponse("Voice service is not configured.", status_code=503)

    form = dict(parse_qsl(req.get_body().decode("utf-8"), keep_blank_values=True))
    signature = req.headers.get("X-Twilio-Signature", "")
    if not RequestValidator(auth_token).validate(req.url, form, signature):
        return func.HttpResponse("Invalid Twilio signature.", status_code=403)

    call_sid = form.get("CallSid", "")
    caller = form.get("From", "")
    if not call_sid or not _is_mexican_e164(caller):
        response = VoiceResponse()
        response.say(
            "Lo sentimos. Este servicio está disponible para números móviles de México.",
            language="es-MX",
        )
        response.hangup()
        return func.HttpResponse(response.to_xml(), mimetype="application/xml")

    try:
        token = _session_token(call_sid, caller)
    except RuntimeError:
        return func.HttpResponse("Voice service is not configured.", status_code=503)

    response = VoiceResponse()
    connect = Connect()
    stream = Stream(url=media_stream_url)
    stream.parameter(name="callSid", value=call_sid)
    stream.parameter(name="caller", value=caller)
    stream.parameter(name="sessionToken", value=token)
    connect.append(stream)
    response.append(connect)
    return func.HttpResponse(response.to_xml(), mimetype="application/xml")
