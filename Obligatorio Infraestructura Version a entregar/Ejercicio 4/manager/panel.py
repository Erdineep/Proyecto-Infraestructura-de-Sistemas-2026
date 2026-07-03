#!/usr/bin/env python3

import http.server
import subprocess
import json
import os
import sys
import traceback

RUNNERS = ["bash-runner", "c-runner", "ada-runner"]
DOCKER_SOCK = "/var/run/docker.sock"


def log(msg):
    print(f"[panel] {msg}", flush=True)


def curl_docker(path, timeout=10):
    try:
        result = subprocess.run(
            ["curl", "-sf", "--unix-socket", DOCKER_SOCK,
             f"http://localhost{path}"],
            capture_output=True, text=True, timeout=timeout
        )
        if result.returncode != 0:
            log(f"curl falló para {path}: exit {result.returncode} stderr={result.stderr.strip()}")
            return None
        return json.loads(result.stdout)
    except subprocess.TimeoutExpired:
        log(f"timeout consultando {path}")
        return None
    except json.JSONDecodeError as e:
        log(f"JSON inválido de {path}: {e}")
        return None
    except Exception as e:
        log(f"error inesperado en curl_docker({path}): {e}")
        return None


def check_docker_socket():
    if not os.path.exists(DOCKER_SOCK):
        return False, f"Socket no encontrado: {DOCKER_SOCK}"
    data = curl_docker("/version", timeout=5)
    if data is None:
        return False, "No se pudo conectar al Docker socket"
    return True, data.get("Version", "desconocida")


def get_container_info(name):
    data = curl_docker(f"/containers/{name}/json")
    if data is None:
        return {"status": "error", "started": "N/A"}
    status = data.get("State", {}).get("Status", "unknown")
    started_raw = data.get("State", {}).get("StartedAt", "")
    started = started_raw[:19].replace("T", " ") if started_raw else "N/A"
    return {"status": status, "started": started}


def get_container_stats(name):
    data = curl_docker(f"/containers/{name}/stats?stream=false", timeout=15)
    if data is None:
        return {"cpu": "N/A", "mem": "N/A"}
    try:
        cpu_delta = (data["cpu_stats"]["cpu_usage"]["total_usage"]
                     - data["precpu_stats"]["cpu_usage"]["total_usage"])
        system_delta = (data["cpu_stats"]["system_cpu_usage"]
                        - data["precpu_stats"]["system_cpu_usage"])
        num_cpus = data["cpu_stats"].get("online_cpus", 1)
        cpu_pct = (cpu_delta / system_delta) * num_cpus * 100 if system_delta > 0 else 0.0
        mem_usage = data["memory_stats"]["usage"] / (1024 * 1024)
        mem_limit = data["memory_stats"]["limit"] / (1024 * 1024)
        return {"cpu": f"{cpu_pct:.2f}%", "mem": f"{mem_usage:.1f}MB / {mem_limit:.0f}MB"}
    except (KeyError, ZeroDivisionError) as e:
        log(f"error calculando stats de {name}: {e}")
        return {"cpu": "N/A", "mem": "N/A"}


def build_html():
    ok, docker_info = check_docker_socket()
    docker_banner = ""
    if not ok:
        docker_banner = f"""
        <div class="alert">
            ⚠ No se puede conectar al Docker socket: {docker_info}<br>
            Verificá que el volumen <code>/var/run/docker.sock</code> esté montado en el compose.
        </div>"""

    rows = ""
    for name in RUNNERS:
        info = get_container_info(name)
        stats = get_container_stats(name)
        status = info.get("status", "error")
        if status == "running":
            color = "#4caf50"
        elif status == "error":
            color = "#ff9800"
        else:
            color = "#f44336"
        rows += f"""
        <tr>
            <td>{name}</td>
            <td><span style="color:{color}; font-weight:bold;">{status}</span></td>
            <td>{stats.get('cpu', 'N/A')}</td>
            <td>{stats.get('mem', 'N/A')}</td>
            <td>{info.get('started', 'N/A')}</td>
        </tr>"""

    docker_ver = docker_info if ok else "no disponible"

    return f"""<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta http-equiv="refresh" content="5">
    <title>Panel de Monitoreo</title>
    <style>
        body {{ font-family: monospace; background: #1e1e1e; color: #ccc; padding: 2rem; }}
        h1 {{ color: #fff; }}
        table {{ border-collapse: collapse; width: 100%; margin-top: 1rem; }}
        th, td {{ border: 1px solid #444; padding: 0.6rem 1rem; text-align: left; }}
        th {{ background: #333; color: #fff; }}
        tr:nth-child(even) {{ background: #2a2a2a; }}
        .ssh-hint {{ margin-top: 1.5rem; background: #2a2a2a; padding: 1rem; border-left: 3px solid #4caf50; }}
        .ssh-hint code {{ color: #4caf50; }}
        .alert {{ margin-top: 1rem; background: #3a2000; padding: 1rem; border-left: 3px solid #ff9800; color: #ffb74d; }}
        .footer {{ margin-top: 1rem; font-size: 0.8rem; color: #666; }}
    </style>
</head>
<body>
    <h1>Panel de Monitoreo — Infraestructura Obligatorio</h1>
    {docker_banner}
    <table>
        <tr>
            <th>Contenedor</th><th>Estado</th><th>CPU</th><th>Memoria</th><th>Iniciado</th>
        </tr>
        {rows}
    </table>
    <div class="ssh-hint">
        <strong>Conectarse a un runner desde el manager:</strong><br>
        <code>ssh runner@bash-runner</code><br>
        <code>ssh runner@c-runner</code><br>
        <code>ssh runner@ada-runner</code>
    </div>
    <p class="footer">Actualización automática cada 5 segundos. Docker Engine: {docker_ver}</p>
</body>
</html>"""


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        try:
            html = build_html()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            self.wfile.write(html.encode())
        except Exception:
            log(f"error generando respuesta:\n{traceback.format_exc()}")
            self.send_response(500)
            self.end_headers()
            self.wfile.write(b"Error interno del panel")

    def log_message(self, format, *args):
        log(f"{self.address_string()} - {format % args}")


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 8080))

    ok, info = check_docker_socket()
    if ok:
        log(f"Docker socket OK — Engine {info}")
    else:
        log(f"ADVERTENCIA: {info}")
        log("El panel arrancará igual pero los datos de contenedores no estarán disponibles.")

    try:
        server = http.server.HTTPServer(("0.0.0.0", port), Handler)
        log(f"Escuchando en http://0.0.0.0:{port} (accesible en http://localhost:{port} desde el host)")
        server.serve_forever()
    except OSError as e:
        log(f"ERROR al abrir puerto {port}: {e}")
        sys.exit(1)
    except KeyboardInterrupt:
        log("Detenido por señal.")
        sys.exit(0)