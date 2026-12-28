from __future__ import annotations

import json
import mimetypes
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlsplit

import export_runner


HOST = "127.0.0.1"
PORT = 8765
MAX_JSON_REQUEST_BYTES = 512 * 1024
MAX_GLB_BYTES = 100 * 1024 * 1024
MAX_TEXTURE_BYTES = 16 * 1024 * 1024
JOBS = export_runner.JobManager()


class WorkbenchHandler(BaseHTTPRequestHandler):
    server_version = "AssetWorkbench/1.0"

    def log_message(self, format_string: str, *args: object) -> None:
        message = format_string % args
        print(f"[asset-workbench] {self.address_string()} {message}")

    def _send_headers(self, status: int, content_type: str, length: int) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(length))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Cache-Control", "no-store")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'self'; script-src 'self' 'unsafe-inline'; "
            "style-src 'self'; img-src 'self' blob: data:; connect-src 'self'; "
            "object-src 'none'; base-uri 'none'; frame-ancestors 'none'",
        )
        self.end_headers()

    def _send_json(self, status: int, payload: dict[str, object]) -> None:
        body = json.dumps(payload, ensure_ascii=True).encode("utf-8")
        self._send_headers(status, "application/json; charset=utf-8", len(body))
        self.wfile.write(body)

    def _send_file(self, path: Path, content_type: str | None = None) -> None:
        body = path.read_bytes()
        mime_type = content_type or mimetypes.guess_type(path.name)[0]
        self._send_headers(
            200,
            mime_type or "application/octet-stream",
            len(body),
        )
        self.wfile.write(body)

    def _local_request(self) -> bool:
        host = self.headers.get("Host", "")
        allowed_hosts = {
            f"127.0.0.1:{PORT}",
            f"localhost:{PORT}",
        }
        if host not in allowed_hosts:
            return False
        origin = self.headers.get("Origin")
        return origin is None or origin in {
            f"http://127.0.0.1:{PORT}",
            f"http://localhost:{PORT}",
        }

    def do_GET(self) -> None:
        parsed = urlsplit(self.path)
        try:
            if parsed.path == "/api/assets":
                assets = export_runner.read_inventory()
                self._send_json(
                    200,
                    {
                        "assets": assets,
                        "summary": export_runner.project_summary(assets),
                        "scripts": export_runner.list_export_scripts(),
                    },
                )
                return

            if parsed.path.startswith("/api/jobs/"):
                job_id = unquote(parsed.path.removeprefix("/api/jobs/"))
                self._send_json(200, JOBS.get(job_id))
                return

            if parsed.path.startswith("/api/models/"):
                asset_key = unquote(parsed.path.removeprefix("/api/models/"))
                model_path = export_runner.model_file(asset_key)
                self._send_file(model_path, "model/gltf-binary")
                return

            if parsed.path.startswith("/node_modules/"):
                dependency = unquote(parsed.path.removeprefix("/node_modules/"))
                dependency_path = export_runner.frontend_dependency_path(dependency)
                self._send_file(dependency_path, "text/javascript; charset=utf-8")
                return

            static_files = {
                "/": "index.html",
                "/index.html": "index.html",
                "/app.js": "app.js",
                "/styles.css": "styles.css",
            }
            filename = static_files.get(parsed.path)
            if filename is None:
                self._send_json(404, {"error": "Not found."})
                return
            self._send_file(export_runner.app_root() / filename)
        except (FileNotFoundError, OSError, ValueError) as exc:
            self._send_json(404, {"error": str(exc)})

    def do_POST(self) -> None:
        if not self._local_request():
            self._send_json(403, {"error": "Requests must come from this local app."})
            return

        parsed = urlsplit(self.path)
        content_length = self.headers.get("Content-Length")
        if not content_length or not content_length.isdigit():
            self._send_json(411, {"error": "Content-Length is required."})
            return
        body_length = int(content_length)
        content_type = self.headers.get("Content-Type", "").split(";", 1)[0].strip()
        if parsed.path == "/api/models/import":
            if body_length > MAX_GLB_BYTES:
                self._send_json(413, {"error": "GLB files must be 100 MB or smaller."})
                return
            if content_type != "model/gltf-binary":
                self._send_json(415, {"error": "Choose a binary glTF (.glb) file."})
                return
            asset_key = parse_qs(parsed.query).get("assetKey", [""])[0]
            overwrite = parse_qs(parsed.query).get("overwrite", [""])[0] == "true"
            try:
                result = export_runner.import_glb(
                    asset_key,
                    self.rfile.read(body_length),
                    overwrite=overwrite,
                )
                self._send_json(201, result)
            except (FileExistsError, OSError, ValueError) as exc:
                self._send_json(400, {"error": str(exc)})
            return

        if parsed.path == "/api/jobs/upload" and content_type in {
            "image/png",
            "image/jpeg",
        }:
            if body_length > MAX_TEXTURE_BYTES:
                self._send_json(413, {"error": "Texture images must be 16 MB or smaller."})
                return
            texture_path: Path | None = None
            try:
                content = self.rfile.read(body_length)
                suffix = export_runner.texture_file_suffix(content_type, content)
                with tempfile.NamedTemporaryFile(
                    prefix="asset-workbench-texture-",
                    suffix=suffix,
                    delete=False,
                ) as temporary:
                    temporary.write(content)
                    texture_path = Path(temporary.name)
                asset_key = parse_qs(parsed.query).get("assetKey", [""])[0]
                job = JOBS.start(
                    "upload",
                    asset_key,
                    texture_path=texture_path,
                )
                self._send_json(202, job)
            except (OSError, RuntimeError, TimeoutError, ValueError) as exc:
                if texture_path is not None:
                    texture_path.unlink(missing_ok=True)
                self._send_json(400, {"error": str(exc)})
            return

        if body_length > MAX_JSON_REQUEST_BYTES:
            self._send_json(413, {"error": "Request is too large."})
            return
        try:
            body = export_runner.load_json_body(self.rfile.read(body_length))

            if parsed.path == "/api/specs/generate":
                result = export_runner.generate_model_request_specs()
                self._send_json(201, result)
                return

            if parsed.path == "/api/jobs/export":
                job = JOBS.start(
                    "export",
                    str(body.get("assetKey", "")),
                    str(body.get("script", "")),
                )
                self._send_json(202, job)
                return

            if parsed.path == "/api/exporters":
                exporter = export_runner.save_export_script(
                    str(body.get("name", "")),
                    str(body.get("source", "")),
                )
                self._send_json(201, exporter)
                return

            if parsed.path == "/api/jobs/upload":
                job = JOBS.start("upload", str(body.get("assetKey", "")))
                self._send_json(202, job)
                return

            if parsed.path.startswith("/api/jobs/") and parsed.path.endswith("/apply"):
                job_id = unquote(
                    parsed.path.removeprefix("/api/jobs/").removesuffix("/apply")
                ).strip("/")
                if body.get("confirm") is not True:
                    raise ValueError("Confirm the reviewed patch before applying it.")
                JOBS.apply(job_id, str(body.get("token", "")))
                self._send_json(200, {"applied": True})
                return

            self._send_json(404, {"error": "Not found."})
        except (OSError, RuntimeError, TimeoutError, ValueError) as exc:
            self._send_json(400, {"error": str(exc)})

    def do_OPTIONS(self) -> None:
        self._send_json(405, {"error": "Cross-origin requests are not supported."})


def main() -> None:
    server = ThreadingHTTPServer((HOST, PORT), WorkbenchHandler)
    print(f"Asset Workbench is ready at http://{HOST}:{PORT}")
    print("Press Ctrl+C to stop the local server.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopping Asset Workbench.")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
