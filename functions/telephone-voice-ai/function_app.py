import azure.functions as func

app = func.FunctionApp()

@app.route(route="VoiceGateway", auth_level=func.AuthLevel.FUNCTION)
def VoiceGateway(req: func.HttpRequest) -> func.HttpResponse:
    return func.HttpResponse("Not implemented.", status_code=501)
