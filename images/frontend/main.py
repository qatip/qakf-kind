from starlette.applications import Starlette
from starlette.requests import Request
from starlette.responses import JSONResponse, Response, PlainTextResponse
from starlette.routing import Route
from starlette.templating import Jinja2Templates
from starlette_prometheus import metrics, PrometheusMiddleware
from pathlib import Path
import urllib.request
import uvicorn
import os
import traceback


templates = Jinja2Templates(directory='/code/app/templates')


async def root(request):
    accept = request.headers.get('accept', '*/*')
    agent = request.headers.get('user-agent', '')
    nodename = os.getenv('NODE_NAME', 'unknown')
    podname = os.getenv('POD_NAME', 'unknown')
    namespace = os.getenv('NAMESPACE', 'unknown')
    colour = os.getenv('COLOUR', 'unknown')
    try:
        response = urllib.request.urlopen("http://backend")
        backend_response = response.read().decode('utf-8')
    except Exception as e:
        print(traceback.format_exc())
        backend_response = "no backing service found"
    try:
        password = Path('/data/password').read_text()
    except:
        password = 'unknown'

    if "text/html" not in accept:
        return PlainTextResponse(
            "Hello Kubernetes!\n\n"
            f"Namespace:        {namespace}\n"
            f"Node name:        {nodename}\n"
            f"Pod name:         {podname}\n"
            f"Favourite colour: {colour}\n"
            f"Secret password:  {password}\n"
            f"Backend response: {backend_response}\n"
            "\nCopyright QA Ltd 2026\n",
            headers={"Vary": "Accept"}
        )

    return templates.TemplateResponse('index.html',{
        'request': request,
        'nodename': nodename,
        'namespace': namespace,
        'podname': podname,
        'colour': colour,
        'password': password,
        'backend_response': backend_response
    }, headers={'Vary': 'Accept'})


async def readyz(request):
    return PlainTextResponse("ok")


routes = [
    Route('/', root),
    Route('/readyz', readyz),
]

app = Starlette(debug=True, routes=routes)

app.add_middleware(PrometheusMiddleware)
app.add_route("/metrics", metrics)

if __name__ == "__main__":
    uvicorn.run(app, host='0.0.0.0', port=8080)
