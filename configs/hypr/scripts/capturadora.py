#!/usr/bin/env python3
"""Capturadora de pantalla para Hyprland.

Incluye las capturas de pantalla de siempre (pantalla completa, ventana o
selección; con retardo y con copia/guardado/edición) y el control de la
grabación de OBS mediante obs-websocket.

Todas las notificaciones del escritorio están desactivadas: la información y
los errores se muestran dentro de la propia ventana.
"""

from __future__ import annotations

import base64
import hashlib
import json
import os
import re
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
import uuid
from datetime import datetime
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Pango", "1.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango  # noqa: E402

HOME = Path.home()
SETTINGS_DIR = HOME / ".config" / "dotfiles" / "settings"
SCREENSHOTS_DIR = HOME / "Pictures" / "Screenshots"
OBS_DIR = HOME / "Videos" / "OBS"
OBS_WS_HOST = "127.0.0.1"
OBS_WS_PORT = 4455
OBS_WS_CONFIG = HOME / ".config" / "obs-studio" / "plugin_config" / "obs-websocket" / "config.json"


# ---------------------------------------------------------------------------
# Ajustes de capturas de pantalla (se conservan los del sistema actual)
# ---------------------------------------------------------------------------

def _read_setting(name: str, default: str) -> str:
    path = SETTINGS_DIR / name
    try:
        value = path.read_text(encoding="utf-8").strip()
        return value or default
    except OSError:
        return default


def save_dir() -> Path:
    # Ruta fija solicitada: todas las capturas van aquí.
    return SCREENSHOTS_DIR


def filename_template() -> str:
    return _read_setting("screenshot-filename", "screenshot_$(date +%Y%m%d_%H%M%S).jpg")


def screenshot_editor() -> str:
    return _read_setting("screenshot-editor", "")


def expand_filename(template: str) -> str:
    """Expande $(date +FORMATO) igual que lo hacía el script de shell."""

    def replace(match: re.Match[str]) -> str:
        return datetime.now().strftime(match.group(1))

    return re.sub(r"\$\(date \+([^)]*)\)", replace, template)


def new_screenshot_path() -> tuple[Path, str]:
    folder = save_dir()
    folder.mkdir(parents=True, exist_ok=True)
    name = expand_filename(filename_template())
    extension = Path(name).suffix.lower().lstrip(".")
    image_format = {"jpg": "jpeg", "jpeg": "jpeg", "ppm": "ppm"}.get(extension, "png")
    return folder / name, image_format


# ---------------------------------------------------------------------------
# Cliente mínimo de obs-websocket v5 (sin dependencias externas)
# ---------------------------------------------------------------------------

class ObsError(Exception):
    """Error que se puede mostrar tal cual al usuario."""


class ObsConnectionError(ObsError):
    pass


class ObsRPCError(ObsError):
    pass


def obs_password() -> str:
    env_password = os.environ.get("OBS_WEBSOCKET_PASSWORD")
    if env_password is not None:
        return env_password
    try:
        data = json.loads(OBS_WS_CONFIG.read_text(encoding="utf-8"))
        return str(data.get("server_password") or "")
    except (OSError, ValueError, TypeError):
        return ""


class ObsClient:
    """Cliente websocket síncrono para el protocolo de OBS (v5)."""

    def __init__(self, host: str = OBS_WS_HOST, port: int = OBS_WS_PORT,
                 password: str | None = None) -> None:
        self.host = host
        self.port = port
        self.password = obs_password() if password is None else password
        self._sock: socket.socket | None = None
        self._buffer = b""

    @property
    def connected(self) -> bool:
        return self._sock is not None

    # -- conexión ---------------------------------------------------------
    def connect(self, timeout: float = 2.0) -> None:
        self.close()
        try:
            sock = socket.create_connection((self.host, self.port), timeout=timeout)
        except OSError as exc:
            raise ObsConnectionError(
                f"No se puede conectar con OBS en {self.host}:{self.port} ({exc.strerror or exc})."
            ) from exc

        try:
            sock.settimeout(timeout)
            key = base64.b64encode(os.urandom(16)).decode("ascii")
            request = (
                f"GET / HTTP/1.1\r\n"
                f"Host: {self.host}:{self.port}\r\n"
                "Upgrade: websocket\r\n"
                "Connection: Upgrade\r\n"
                f"Sec-WebSocket-Key: {key}\r\n"
                "Sec-WebSocket-Version: 13\r\n"
                "\r\n"
            ).encode("ascii")
            sock.sendall(request)

            raw = b""
            while b"\r\n\r\n" not in raw:
                chunk = sock.recv(4096)
                if not chunk:
                    raise ObsConnectionError("OBS cerró la conexión durante el saludo WebSocket.")
                raw += chunk
            header, _, rest = raw.partition(b"\r\n\r\n")
            status_line = header.split(b"\r\n", 1)[0]
            if b" 101 " not in status_line:
                raise ObsConnectionError(
                    f"OBS rechazó la conexión WebSocket ({status_line.decode('latin-1', 'replace')})."
                )

            self._sock = sock
            self._buffer = rest

            hello = self._recv_json(timeout)
            if hello.get("op") != 0:
                raise ObsConnectionError("OBS no envió el saludo esperado (Hello).")

            hello_data = hello.get("d") or {}
            auth = None
            authentication = hello_data.get("authentication")
            if authentication:
                if not self.password:
                    raise ObsConnectionError(
                        "OBS requiere contraseña para el servidor WebSocket. "
                        "Configúrala en OBS o en OBS_WEBSOCKET_PASSWORD."
                    )
                salt = str(authentication.get("salt", ""))
                challenge = str(authentication.get("challenge", ""))
                secret = base64.b64encode(
                    hashlib.sha256((self.password + salt).encode("utf-8")).digest()
                ).decode("ascii")
                auth = base64.b64encode(
                    hashlib.sha256((secret + challenge).encode("utf-8")).digest()
                ).decode("ascii")

            identify = {
                "op": 1,
                "d": {"rpcVersion": 1, "eventSubscriptions": 0},
            }
            if auth:
                identify["d"]["authentication"] = auth
            self._send_json(identify)

            response = self._recv_json(timeout)
            if response.get("op") != 2:
                raise ObsConnectionError(
                    "OBS rechazó la autenticación del WebSocket. "
                    "Comprueba la contraseña de obs-websocket."
                )
        except ObsConnectionError:
            self.close()
            raise
        except (OSError, ValueError, KeyError) as exc:
            self.close()
            raise ObsConnectionError(f"Error al conectar con OBS: {exc}") from exc

    def close(self) -> None:
        sock, self._sock = self._sock, None
        self._buffer = b""
        if sock is not None:
            try:
                sock.close()
            except OSError:
                pass

    # -- peticiones -------------------------------------------------------
    def request(self, request_type: str, request_data: dict | None = None,
                timeout: float = 4.0) -> dict:
        if self._sock is None:
            raise ObsConnectionError("No hay conexión con OBS.")
        request_id = str(uuid.uuid4())
        payload = {
            "op": 6,
            "d": {
                "requestType": request_type,
                "requestId": request_id,
            },
        }
        if request_data:
            payload["d"]["requestData"] = request_data
        self._send_json(payload)

        deadline = time.monotonic() + timeout
        while True:
            message = self._recv_json(max(0.1, deadline - time.monotonic()))
            if message.get("op") != 7:
                continue
            data = message.get("d") or {}
            if data.get("requestId") != request_id:
                continue
            status = data.get("requestStatus") or {}
            if not status.get("result", False):
                detail = status.get("comment") or f"código {status.get('code', '?')}"
                raise ObsRPCError(f"OBS no pudo completar {request_type}: {detail}")
            return data.get("responseData") or {}

    # -- framing WebSocket ------------------------------------------------
    def _send_json(self, payload: dict) -> None:
        self._send_frame(0x1, json.dumps(payload, separators=(",", ":")).encode("utf-8"))

    def _send_frame(self, opcode: int, payload: bytes) -> None:
        if self._sock is None:
            raise ObsConnectionError("No hay conexión con OBS.")
        length = len(payload)
        header = bytes([0x80 | opcode])
        if length < 126:
            header += bytes([0x80 | length])
        elif length < 65536:
            header += bytes([0x80 | 126]) + struct.pack("!H", length)
        else:
            header += bytes([0x80 | 127]) + struct.pack("!Q", length)
        mask = os.urandom(4)
        masked = bytes(byte ^ mask[index % 4] for index, byte in enumerate(payload))
        try:
            self._sock.sendall(header + mask + masked)
        except OSError as exc:
            self.close()
            raise ObsConnectionError(f"Se perdió la conexión con OBS: {exc}") from exc

    def _read_exact(self, count: int, timeout: float) -> bytes:
        if self._sock is None:
            raise ObsConnectionError("No hay conexión con OBS.")
        deadline = time.monotonic() + timeout
        while len(self._buffer) < count:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise ObsConnectionError("OBS no respondió a tiempo.")
            self._sock.settimeout(remaining)
            try:
                chunk = self._sock.recv(65536)
            except socket.timeout as exc:
                raise ObsConnectionError("OBS no respondió a tiempo.") from exc
            except OSError as exc:
                self.close()
                raise ObsConnectionError(f"Se perdió la conexión con OBS: {exc}") from exc
            if not chunk:
                self.close()
                raise ObsConnectionError("OBS cerró la conexión.")
            self._buffer += chunk
        data, self._buffer = self._buffer[:count], self._buffer[count:]
        return data

    def _recv_json(self, timeout: float = 4.0) -> dict:
        deadline = time.monotonic() + timeout
        fragments = bytearray()
        while True:
            first = self._read_exact(2, max(0.1, deadline - time.monotonic()))
            fin = bool(first[0] & 0x80)
            opcode = first[0] & 0x0F
            masked = bool(first[1] & 0x80)
            length = first[1] & 0x7F
            if length == 126:
                length = struct.unpack("!H", self._read_exact(2, 0.5))[0]
            elif length == 127:
                length = struct.unpack("!Q", self._read_exact(8, 0.5))[0]
            mask = self._read_exact(4, 0.5) if masked else None
            payload = self._read_exact(length, max(0.1, deadline - time.monotonic()))
            if mask:
                payload = bytes(byte ^ mask[index % 4] for index, byte in enumerate(payload))

            if opcode == 0x9:  # ping
                self._send_frame(0xA, payload)
                continue
            if opcode == 0xA:  # pong
                continue
            if opcode == 0x8:  # close
                self.close()
                raise ObsConnectionError("OBS cerró la conexión WebSocket.")
            if opcode in (0x1, 0x2, 0x0):
                fragments.extend(payload)
                if not fin:
                    continue
                try:
                    return json.loads(fragments.decode("utf-8"))
                except (UnicodeDecodeError, ValueError) as exc:
                    raise ObsConnectionError("OBS envió una respuesta no válida.") from exc


# ---------------------------------------------------------------------------
# Controlador de OBS
# ---------------------------------------------------------------------------

class ObsController:
    def __init__(self) -> None:
        self._client: ObsClient | None = None
        self._lock = threading.RLock()
        # PID de la instancia de OBS que abrió esta capturadora. Se usa para
        # cerrarla al detener la grabación, pero nunca una que ya estuviera
        # abierta antes.
        self._launched_pid: int | None = None
        self._launched_process: subprocess.Popen | None = None

    def _close(self) -> None:
        if self._client is not None:
            self._client.close()
            self._client = None

    def _connect(self, auto_launch: bool = False) -> ObsClient:
        if self._client is not None and self._client.connected:
            return self._client
        self._close()

        last_error: Exception | None = None
        try:
            client = ObsClient()
            client.connect(timeout=1.5)
            self._client = client
            return client
        except ObsError as exc:
            last_error = exc

        if not auto_launch:
            raise last_error

        obs_binary = shutil.which("obs")
        if obs_binary is None:
            raise ObsError("OBS no está instalado o no se encuentra en el PATH.")

        if not self._obs_running():
            try:
                process = subprocess.Popen(
                    [obs_binary, "--minimize-to-tray"],
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )
                self._launched_pid = process.pid
                self._launched_process = process
            except OSError as exc:
                raise ObsError(f"No se pudo iniciar OBS: {exc}") from exc

            deadline = time.monotonic() + 35
            while time.monotonic() < deadline:
                time.sleep(0.5)
                try:
                    client = ObsClient()
                    client.connect(timeout=1.5)
                    self._client = client
                    return client
                except ObsError as exc:
                    last_error = exc
            raise ObsError(
                "OBS no respondió a tiempo. Se abrió OBS, pero su servidor WebSocket "
                "no está disponible. Revisa OBS > Herramientas > WebSocket."
            )

        raise ObsError(
            "OBS está abierto, pero su servidor WebSocket no responde. "
            "Reinicia OBS para aplicar la configuración de conexión. "
            f"Detalle: {last_error}"
        )

    @staticmethod
    def _obs_running() -> bool:
        try:
            result = subprocess.run(
                ["pgrep", "-x", "obs"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )
            return result.returncode == 0
        except OSError:
            return False

    @staticmethod
    def _pid_is_obs(pid: int) -> bool:
        try:
            comm = Path(f"/proc/{pid}/comm").read_text(encoding="utf-8").strip()
        except OSError:
            return False
        return comm == "obs"

    def _launched_by_us(self) -> bool:
        pid = self._launched_pid
        if pid is None:
            return False
        process = self._launched_process
        if process is not None and process.poll() is not None:
            self._launched_pid = None
            self._launched_process = None
            return False
        if self._pid_is_obs(pid):
            return True
        self._launched_pid = None
        self._launched_process = None
        return False

    def launched_by_us(self) -> bool:
        with self._lock:
            return self._launched_by_us()

    def _quit_launched_obs(self) -> None:
        """Cierra únicamente la instancia de OBS abierta por esta capturadora."""
        if not self._launched_by_us():
            return

        pid = self._launched_pid
        process = self._launched_process
        self._close()

        try:
            if process is not None:
                process.terminate()
            elif pid is not None:
                os.kill(pid, signal.SIGTERM)
        except (OSError, ProcessLookupError) as exc:
            raise ObsError(f"No se pudo cerrar OBS: {exc}") from exc

        try:
            if process is not None:
                process.wait(timeout=12)
            elif pid is not None:
                deadline = time.monotonic() + 12
                while time.monotonic() < deadline and self._pid_is_obs(pid):
                    time.sleep(0.2)
        except subprocess.TimeoutExpired:
            try:
                if process is not None:
                    process.kill()
                    process.wait(timeout=5)
                elif pid is not None:
                    os.kill(pid, signal.SIGKILL)
            except OSError:
                pass
        finally:
            self._launched_pid = None
            self._launched_process = None

    def _request(self, request_type: str, data: dict | None = None,
                 auto_launch: bool = False) -> dict:
        with self._lock:
            client = self._connect(auto_launch=auto_launch)
            try:
                return client.request(request_type, data)
            except ObsConnectionError:
                self._close()
                client = self._connect(auto_launch=False)
                return client.request(request_type, data)

    def _ensure_output_folder(self) -> None:
        OBS_DIR.mkdir(parents=True, exist_ok=True)

    def _point_obs_to_output_folder(self) -> None:
        # Se aplica también en tiempo de ejecución por si OBS ya estaba abierto.
        for category, parameter in (
            ("SimpleOutput", "FilePath"),
            ("AdvOut", "RecFilePath"),
            ("AdvOut", "FFFilePath"),
        ):
            try:
                self._request(
                    "SetProfileParameter",
                    {
                        "parameterCategory": category,
                        "parameterName": parameter,
                        "parameterValue": str(OBS_DIR),
                    },
                )
            except ObsError:
                # No es crítico: el archivo basic.ini ya apunta a esta carpeta.
                pass

    def _get_record_status(self, ready_timeout: float = 3.0) -> dict:
        """Espera a que OBS termine de arrancar antes de pedir su estado."""
        deadline = time.monotonic() + ready_timeout
        while True:
            try:
                return self._request("GetRecordStatus")
            except ObsRPCError as exc:
                if "not ready" in str(exc).lower() and time.monotonic() < deadline:
                    time.sleep(0.3)
                    continue
                raise

    def status(self) -> dict:
        """Devuelve el estado de grabación, o lanza ObsError si no hay conexión."""
        with self._lock:
            return self._get_record_status(ready_timeout=2.0)

    def start_recording(self) -> dict:
        with self._lock:
            self._ensure_output_folder()
            self._connect(auto_launch=True)
            self._point_obs_to_output_folder()
            current = self._get_record_status(ready_timeout=25.0)
            if not current.get("outputActive"):
                self._request("StartRecord")
                deadline = time.monotonic() + 5
                while time.monotonic() < deadline:
                    time.sleep(0.15)
                    current = self._request("GetRecordStatus")
                    if current.get("outputActive"):
                        return current
                raise ObsError("OBS aceptó la orden, pero la grabación no llegó a activarse.")
            return current

    def _wait_for_recording_saved(self, output_path: str | None) -> None:
        """Espera a que OBS haya terminado de escribir el archivo grabado."""
        if not output_path:
            time.sleep(0.5)
            return

        path = Path(output_path)
        deadline = time.monotonic() + 12
        last_size: int | None = None
        stable_checks = 0
        while time.monotonic() < deadline:
            try:
                size = path.stat().st_size
            except OSError:
                size = -1
            if size > 0:
                if size == last_size:
                    stable_checks += 1
                    if stable_checks >= 2:
                        return
                else:
                    stable_checks = 0
                last_size = size
            time.sleep(0.2)

        raise ObsError(
            f"No se pudo confirmar que la grabación se guardó en {path}. "
            "OBS permanece abierto para no perder el archivo."
        )

    def stop_recording(self) -> dict:
        with self._lock:
            current = self._get_record_status(ready_timeout=5.0)
            output_path: str | None = None
            if current.get("outputActive"):
                stop_response = self._request("StopRecord")
                output_path = stop_response.get("outputPath")
                deadline = time.monotonic() + 8
                while time.monotonic() < deadline:
                    time.sleep(0.15)
                    current = self._request("GetRecordStatus")
                    if not current.get("outputActive"):
                        break
                else:
                    raise ObsError("OBS aceptó la orden, pero la grabación no llegó a detenerse.")

            # Confirma que el archivo está escrito antes de cerrar OBS.
            self._wait_for_recording_saved(output_path)

            # Solo se cierra si esta capturadora fue quien abrió OBS.
            self._quit_launched_obs()
            return current

    def running(self) -> bool:
        return self._obs_running()


# ---------------------------------------------------------------------------
# Utilidades de captura de pantalla (sin notificaciones)
# ---------------------------------------------------------------------------

MODE_TARGETS = {
    0: "screen",
    1: "active",
    2: "area",
}
ACTION_COMMANDS = {
    0: "copy",
    1: "save",
    2: "copysave",
    3: "edit",
}
MODE_LABELS = ["Pantalla completa", "Ventana activa", "Selección de área"]
# Tras confirmar que la ventana ya no está mapeada se espera este tiempo
# antes de capturar. Así el compositor termina de repintar y de ejecutar
# cualquier animación de cierre; sin esta espera la ventana (o su último
# fotograma) puede seguir apareciendo en la imagen.
CAPTURE_HIDE_DELAY_MS = 1000
# Tiempo máximo para que Hyprland confirme que la ventana se ocultó. Si se
# supera, la captura se cancela en lugar de guardar una imagen con la ventana.
CAPTURE_UNMAP_TIMEOUT_MS = 3000
# Intervalo entre comprobaciones mientras se espera el desmapeado.
CAPTURE_POLL_MS = 50
DELAY_VALUES = [0, 5, 10, 20, 30, 60]
DELAY_LABELS = ["Sin retardo", "5 segundos", "10 segundos", "20 segundos", "30 segundos", "60 segundos"]
ACTION_LABELS = ["Copiar", "Guardar", "Copiar y guardar", "Editar"]


def take_screenshot(mode_index: int, action_index: int) -> tuple[str, Path | None]:
    grimblast = shutil.which("grimblast")
    if grimblast is None:
        raise ObsError("No se encontró grimblast, necesario para hacer capturas.")

    target = MODE_TARGETS[mode_index]
    action = ACTION_COMMANDS[action_index]
    path, image_format = new_screenshot_path()

    # El portapapeles de Wayland solo admite PNG.
    if action in ("copy", "copysave"):
        image_format = "png"
        if action == "copysave":
            path = path.with_suffix(".png")

    env = os.environ.copy()
    editor = screenshot_editor()
    if editor:
        env["GRIMBLAST_EDITOR"] = editor

    command = [grimblast, "--filetype", image_format, action, target]
    if action != "copy":
        command.append(str(path))

    # No usamos tuberías de salida: wl-copy se queda como dueño del
    # portapapeles y mantendría abierta la tubería, bloqueando la interfaz.
    with tempfile.TemporaryFile(mode="w+", encoding="utf-8") as error_file:
        result = subprocess.run(
            command,
            env=env,
            stdout=subprocess.DEVNULL,
            stderr=error_file,
            check=False,
        )
        error_file.seek(0)
        error_text = error_file.read()

    if result.returncode != 0:
        detail = error_text.strip().splitlines()
        message = detail[-1] if detail else f"código de salida {result.returncode}"
        if result.returncode == 1 and not detail:
            # grimblast devuelve 1 cuando se cancela la selección.
            raise ObsError("Captura cancelada.")
        raise ObsError(f"La captura falló: {message}")

    if action == "copy":
        return "Captura copiada al portapapeles.", None
    if action == "edit":
        return "Captura abierta en el editor.", path
    if action == "copysave":
        return f"Captura copiada y guardada en {path}", path
    return f"Captura guardada en {path}", path


def instant_full() -> None:
    path, image_format = new_screenshot_path()
    grim = shutil.which("grim")
    if grim is None:
        raise ObsError("No se encontró grim, necesario para hacer capturas.")
    result = subprocess.run([grim, "-t", image_format, str(path)], check=False)
    if result.returncode != 0:
        raise ObsError("La captura de pantalla completa falló.")


def instant_area() -> None:
    path, image_format = new_screenshot_path()
    grim = shutil.which("grim")
    slurp = shutil.which("slurp")
    picker = shutil.which("hyprpicker")
    if grim is None or slurp is None:
        raise ObsError("No se encontraron grim/slurp, necesarios para hacer capturas.")

    picker_process = None
    if picker is not None:
        picker_process = subprocess.Popen(
            [picker, "-r", "-z"],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        time.sleep(0.1)

    try:
        selection = subprocess.run(
            [slurp, "-b", "#00000080", "-c", "#888888ff", "-w", "1"],
            capture_output=True,
            text=True,
            check=False,
        )
    finally:
        if picker_process is not None:
            picker_process.terminate()
            try:
                picker_process.wait(timeout=1)
            except subprocess.TimeoutExpired:
                picker_process.kill()

    region = selection.stdout.strip()
    if selection.returncode != 0 or not region:
        return
    result = subprocess.run([grim, "-g", region, "-t", image_format, str(path)], check=False)
    if result.returncode != 0:
        raise ObsError("La captura del área seleccionada falló.")


# ---------------------------------------------------------------------------
# Interfaz GTK
# ---------------------------------------------------------------------------

CSS = b"""
.capturadora-card {
    padding: 14px;
    border-radius: 12px;
}
.error-banner {
    padding: 10px 12px;
    border-radius: 10px;
    background-color: alpha(#e01b24, 0.16);
}
.capture-status {
    font-size: 0.92em;
}
.folder-label {
    font-size: 0.88em;
    opacity: 0.75;
}
.capture-button {
    padding-top: 7px;
    padding-bottom: 7px;
}
"""


class MainWindow(Gtk.ApplicationWindow):
    def __init__(self, application: Gtk.Application) -> None:
        super().__init__(application=application, title="Capturadora de pantalla")
        self.set_default_size(470, -1)
        self.set_resizable(False)

        self.controller = ObsController()
        self._busy = False
        self._poll_busy = False
        self._recording = False
        self._countdown_source: int | None = None
        self._countdown_value = 0
        self._capture_mode_index = 0
        self._capture_action_index = 1
        self._hidden_for_capture = False
        self._capture_hide_started = 0.0

        self._install_css()
        self._build_ui()
        self._install_key_controller()
        self._refresh_status_async(show_error=False)

    # -- construcción de la interfaz --------------------------------------
    def _install_key_controller(self) -> None:
        key_controller = Gtk.EventControllerKey()
        key_controller.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        key_controller.connect("key-pressed", self._on_key_pressed)
        self.add_controller(key_controller)

    def _on_key_pressed(self, _controller: Gtk.EventControllerKey,
                        keyval: int, _keycode: int, _state: Gdk.ModifierType) -> bool:
        if keyval == Gdk.KEY_Escape:
            # Cerrar solo esta ventana/proceso: cada instancia es independiente
            # y no debe tocar otras capturadoras ni procesos externos (OBS).
            self.close()
            return True
        return False

    def _install_css(self) -> None:
        provider = Gtk.CssProvider()
        provider.load_from_data(CSS)
        display = Gdk.Display.get_default()
        if display is not None:
            Gtk.StyleContext.add_provider_for_display(
                display, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            )

    def _build_ui(self) -> None:
        header = Gtk.HeaderBar()
        header.set_show_title_buttons(True)

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        root.set_margin_top(16)
        root.set_margin_bottom(18)
        root.set_margin_start(18)
        root.set_margin_end(18)
        self.set_child(root)

        # Aviso de error dentro de la ventana.
        self.error_revealer = Gtk.Revealer()
        self.error_revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_DOWN)
        self.error_label = Gtk.Label()
        self.error_label.set_wrap(True)
        self.error_label.set_xalign(0)
        self.error_label.set_selectable(True)
        self.error_label.add_css_class("error-banner")
        self.error_revealer.set_child(self.error_label)
        root.append(self.error_revealer)

        # --- Grabación con OBS ---
        recording_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        recording_title = Gtk.Label(label="Grabación con OBS")
        recording_title.set_xalign(0)
        recording_title.add_css_class("heading")
        recording_box.append(recording_title)

        self.recording_status = Gtk.Label()
        self.recording_status.set_xalign(0)
        self.recording_status.set_markup(
            '<span foreground="#e5a50a">●</span>  Comprobando OBS…'
        )
        recording_box.append(self.recording_status)

        self.record_button = Gtk.Button(label="Iniciar grabación")
        self.record_button.add_css_class("suggested-action")
        self.record_button.add_css_class("capture-button")
        self.record_button.connect("clicked", self._on_record_clicked)
        recording_box.append(self.record_button)

        folder_label = Gtk.Label(label=f"Guardar grabaciones en: {OBS_DIR}")
        folder_label.set_xalign(0)
        folder_label.set_ellipsize(Pango.EllipsizeMode.END)
        folder_label.add_css_class("folder-label")
        recording_box.append(folder_label)

        recording_box.add_css_class("capturadora-card")
        root.append(recording_box)
        root.append(Gtk.Separator())

        # --- Capturas de pantalla ---
        screenshot_title = Gtk.Label(label="Capturas de pantalla")
        screenshot_title.set_xalign(0)
        screenshot_title.add_css_class("heading")
        root.append(screenshot_title)

        grid = Gtk.Grid(column_spacing=12, row_spacing=10)
        grid.set_hexpand(True)

        self.mode_dropdown = self._make_dropdown(MODE_LABELS, 0)
        self.delay_dropdown = self._make_dropdown(DELAY_LABELS, 0)
        self.action_dropdown = self._make_dropdown(ACTION_LABELS, 1)
        self.mode_dropdown.connect("notify::selected", self._on_mode_changed)
        self.action_dropdown.connect("notify::selected", self._on_action_changed)

        for row, (label_text, widget) in enumerate(
            [
                ("Modo", self.mode_dropdown),
                ("Retardo", self.delay_dropdown),
                ("Acción", self.action_dropdown),
            ]
        ):
            label = Gtk.Label(label=label_text)
            label.set_xalign(0)
            grid.attach(label, 0, row, 1, 1)
            widget.set_hexpand(True)
            grid.attach(widget, 1, row, 1, 1)
        grid.get_child_at(1, 0).set_hexpand(True)

        root.append(grid)

        self.capture_button = Gtk.Button(label="Hacer captura")
        self.capture_button.add_css_class("suggested-action")
        self.capture_button.add_css_class("capture-button")
        self.capture_button.connect("clicked", self._on_capture_clicked)
        root.append(self.capture_button)

        self.capture_status = Gtk.Label(label="")
        self.capture_status.set_xalign(0)
        self.capture_status.set_wrap(True)
        self.capture_status.set_selectable(True)
        self.capture_status.add_css_class("capture-status")
        root.append(self.capture_status)

        self.set_titlebar(header)

    @staticmethod
    def _make_dropdown(labels: list[str], selected: int) -> Gtk.DropDown:
        dropdown = Gtk.DropDown.new_from_strings(labels)
        dropdown.set_selected(selected)
        dropdown.set_hexpand(True)
        return dropdown

    # -- avisos -----------------------------------------------------------
    def _show_error(self, message: str) -> None:
        self.error_label.set_markup(
            f'<b>No se pudo completar la operación</b>\n{GLib.markup_escape_text(message)}'
        )
        self.error_revealer.set_reveal_child(True)

    def _clear_error(self) -> None:
        self.error_revealer.set_reveal_child(False)

    # -- estado de OBS ----------------------------------------------------
    def _set_recording_ui(self, active: bool, timecode: str | None = None,
                          unavailable: str | None = None) -> None:
        self._recording = active
        if active:
            elapsed = (timecode or "00:00:00").split(".")[0]
            self.recording_status.set_markup(
                f'<span foreground="#e01b24" size="large">●</span>  '
                f'<b>Grabando</b>  {GLib.markup_escape_text(elapsed)}'
            )
            self.record_button.set_label("Detener grabación")
            self.record_button.remove_css_class("suggested-action")
            self.record_button.add_css_class("destructive-action")
        else:
            if unavailable:
                self.recording_status.set_markup(
                    f'<span foreground="#e5a50a" size="large">●</span>  '
                    f'{GLib.markup_escape_text(unavailable)}'
                )
            else:
                self.recording_status.set_markup(
                    '<span foreground="#2ec27e" size="large">●</span>  '
                    '<b>Listo para grabar</b>'
                )
            self.record_button.set_label("Iniciar grabación")
            self.record_button.remove_css_class("destructive-action")
            self.record_button.add_css_class("suggested-action")

    def _set_busy(self, busy: bool) -> None:
        self._busy = busy
        self.record_button.set_sensitive(not busy)

    def _refresh_status_async(self, show_error: bool) -> None:
        if self._poll_busy:
            return
        self._poll_busy = True

        def work() -> None:
            try:
                status = self.controller.status()
            except ObsError as exc:
                running = self.controller.running()
                GLib.idle_add(self._apply_status_error, str(exc), running, show_error)
            else:
                GLib.idle_add(self._apply_status, status)

        threading.Thread(target=work, daemon=True).start()

    def _apply_status(self, status: dict) -> bool:
        self._poll_busy = False
        active = bool(status.get("outputActive"))
        timecode = status.get("outputTimecode") or "00:00:00"
        self._set_recording_ui(active, timecode)
        if active:
            self._clear_error()
        return False

    def _apply_status_error(self, message: str, running: bool, show_error: bool) -> bool:
        self._poll_busy = False
        if self._recording:
            unavailable = "Se perdió la conexión con OBS"
        elif running:
            unavailable = "OBS abierto, pero sin conexión WebSocket"
        else:
            unavailable = "OBS no está en ejecución"
        self._set_recording_ui(False, unavailable=unavailable)
        if show_error:
            self._show_error(message)
        return False

    def _poll(self) -> bool:
        if not self._busy:
            self._refresh_status_async(show_error=False)
        return True

    # -- acciones de grabación -------------------------------------------
    def _on_record_clicked(self, _button: Gtk.Button) -> None:
        if self._busy:
            return
        self._clear_error()
        if self._recording:
            stopping_text = (
                "Deteniendo la grabación y cerrando OBS…"
                if self.controller.launched_by_us()
                else "Deteniendo la grabación…"
            )
            self.recording_status.set_markup(
                f'<span foreground="#e5a50a">●</span>  {stopping_text}'
            )
            self._set_busy(True)
            self._run_async(self.controller.stop_recording,
                            self._on_record_stopped,
                            self._on_record_error)
        else:
            if self.controller.running():
                self.recording_status.set_markup(
                    '<span foreground="#e5a50a">●</span>  Conectando con OBS…'
                )
            else:
                self.recording_status.set_markup(
                    '<span foreground="#e5a50a">●</span>  Iniciando OBS…'
                )
            self._set_busy(True)
            self._run_async(self.controller.start_recording,
                            self._on_record_started,
                            self._on_record_error)

    def _on_record_started(self, status: dict) -> bool:
        self._set_busy(False)
        self._clear_error()
        self._apply_status(status)
        return False

    def _on_record_stopped(self, status: dict) -> bool:
        self._set_busy(False)
        self._clear_error()
        self._apply_status(status)
        return False

    def _on_record_error(self, message: str) -> bool:
        self._set_busy(False)
        self._show_error(message)
        self._refresh_status_async(show_error=False)
        return False

    # -- acciones de captura ---------------------------------------------
    def _on_mode_changed(self, dropdown: Gtk.DropDown, _param) -> None:
        self._capture_mode_index = dropdown.get_selected()

    def _on_action_changed(self, dropdown: Gtk.DropDown, _param) -> None:
        self._capture_action_index = dropdown.get_selected()

    def _on_capture_clicked(self, _button: Gtk.Button) -> None:
        if self._countdown_source is not None:
            return
        self._capture_mode_index = self.mode_dropdown.get_selected()
        self._capture_action_index = self.action_dropdown.get_selected()
        delay = DELAY_VALUES[self.delay_dropdown.get_selected()]
        if delay > 0:
            self._countdown_value = delay
            self.capture_button.set_sensitive(False)
            self._countdown_tick()
        else:
            self._start_capture()

    def _countdown_tick(self) -> bool:
        if self._countdown_value <= 0:
            self._countdown_source = None
            self.capture_status.set_text("")
            self._start_capture()
            return False
        self.capture_status.set_text(f"Captura en {self._countdown_value} segundos…")
        self._countdown_value -= 1
        self._countdown_source = GLib.timeout_add_seconds(1, self._countdown_tick)
        return False

    def _start_capture(self) -> None:
        self.capture_button.set_sensitive(False)
        action = self._capture_action_index
        if action == 3:
            self.capture_status.set_text("Abriendo el editor de imágenes…")
        elif self._capture_mode_index == 2:
            self.capture_status.set_text("Selecciona un área en la pantalla…")
        else:
            self.capture_status.set_text("Haciendo la captura…")

        # La ventana no debe salir en la captura: se oculta antes de capturar
        # y se restaura al terminar. No basta con esperar un tiempo fijo desde
        # la orden de ocultar: el compositor puede tardar en desmapearla y en
        # terminar su animación de cierre. Primero se confirma que ya no está
        # mapeada y después se espera un segundo completo.
        self._hidden_for_capture = True
        self._capture_hide_started = time.monotonic()
        self.hide()
        mode = self._capture_mode_index
        GLib.timeout_add(CAPTURE_POLL_MS, self._wait_until_hidden, mode, action)

    def _window_is_mapped(self) -> bool:
        try:
            result = subprocess.run(
                ["hyprctl", "clients", "-j"],
                capture_output=True,
                text=True,
                timeout=0.3,
                check=False,
            )
            clients = json.loads(result.stdout or "[]")
        except (OSError, subprocess.SubprocessError, ValueError):
            # Fuera de Hyprland no hay forma de comprobarlo; GTK ya la ocultó.
            return False
        return any(
            client.get("class") == "org.patrick.capturadora"
            # Algunos compositores no informan el PID (0/None). En ese caso
            # se tiene en cuenta la ventana por su clase.
            and client.get("pid") in (0, None, os.getpid())
            and client.get("mapped", True)
            for client in clients
        )

    def _cancel_capture_because_visible(self) -> None:
        # Nunca se captura con la ventana todavía visible.
        self.capture_status.set_text("")
        self._show_error(
            "No se pudo ocultar la ventana de la capturadora a tiempo. "
            "La captura se canceló para que la ventana no aparezca en ella."
        )
        self.capture_button.set_sensitive(True)
        self._restore_after_capture()

    def _wait_until_hidden(self, mode: int, action: int) -> bool:
        if not self._hidden_for_capture:
            return False

        if self._window_is_mapped():
            elapsed_ms = (time.monotonic() - self._capture_hide_started) * 1000
            if elapsed_ms >= CAPTURE_UNMAP_TIMEOUT_MS:
                self._cancel_capture_because_visible()
                return False
            return True

        # Ya no está mapeada. Se espera un segundo adicional para que el
        # compositor repinte la zona y termine cualquier animación de cierre.
        GLib.timeout_add(CAPTURE_HIDE_DELAY_MS, self._capture_when_hidden, mode, action)
        return False

    def _capture_when_hidden(self, mode: int, action: int) -> bool:
        if not self._hidden_for_capture:
            return False
        if self._window_is_mapped():
            # Defensa extra: si volvió a mapearse durante la espera, no se
            # captura hasta que vuelva a estar oculta.
            GLib.timeout_add(CAPTURE_POLL_MS, self._wait_until_hidden, mode, action)
            return False

        self._run_async(lambda: take_screenshot(mode, action),
                        self._on_capture_done,
                        self._on_capture_error)
        return False

    def _restore_after_capture(self) -> None:
        if not self._hidden_for_capture:
            return
        self._hidden_for_capture = False
        self.set_visible(True)
        self.present()

    def _on_capture_done(self, result: tuple[str, Path | None]) -> bool:
        message, _path = result
        self.capture_status.set_text(message)
        self.capture_button.set_sensitive(True)
        self._restore_after_capture()
        return False

    def _on_capture_error(self, message: str) -> bool:
        self.capture_status.set_text("")
        self._show_error(message)
        self.capture_button.set_sensitive(True)
        self._restore_after_capture()
        return False

    # -- hilos ------------------------------------------------------------
    @staticmethod
    def _run_async(function, on_success, on_error) -> None:
        def worker() -> None:
            try:
                result = function()
            except ObsError as exc:
                GLib.idle_add(on_error, str(exc))
            except Exception as exc:  # pragma: no cover - salvaguarda
                GLib.idle_add(on_error, f"Error inesperado: {exc}")
            else:
                GLib.idle_add(on_success, result)

        threading.Thread(target=worker, daemon=True).start()


class CapturadoraApp(Gtk.Application):
    def __init__(self) -> None:
        # NON_UNIQUE evita que GApplication derive la nueva ejecución a una
        # instancia ya abierta: cada lanzamiento crea su propia ventana.
        super().__init__(
            application_id="org.patrick.capturadora",
            flags=Gio.ApplicationFlags.NON_UNIQUE,
        )
        self.window: MainWindow | None = None

    def do_activate(self) -> None:
        if self.window is None:
            self.window = MainWindow(self)
            self.window.present()
            GLib.timeout_add_seconds(1, self.window._poll)
        elif not self.window._hidden_for_capture:
            self.window.present()


def watch_obs_status() -> int:
    """Emite 1/0 por stdout cuando cambia el estado de grabación de OBS.

    Lo consume el módulo SystemTrayModule de Quickshell para mostrar el punto
    rojo de grabación.
    """
    controller = ObsController()
    last_state: bool | None = None
    parent_pid = os.getppid()
    while True:
        # Si Quickshell se cierra o recarga, el proceso queda huérfano:
        # termina para no dejar consultas de estado en segundo plano.
        if os.getppid() != parent_pid:
            return 0

        try:
            active = bool(controller.status().get("outputActive"))
        except ObsError:
            active = False
        except Exception:
            active = False

        if active != last_state:
            try:
                print("1" if active else "0", flush=True)
            except (BrokenPipeError, OSError):
                return 0
            last_state = active

        time.sleep(1)


def main() -> int:
    args = sys.argv[1:]
    if "--watch-obs-status" in args:
        return watch_obs_status()
    if "--instant" in args:
        try:
            instant_full()
        except ObsError as exc:
            print(f"Error: {exc}", file=sys.stderr)
            return 1
        return 0
    if "--instant-area" in args:
        try:
            instant_area()
        except ObsError as exc:
            print(f"Error: {exc}", file=sys.stderr)
            return 1
        return 0

    try:
        SCREENSHOTS_DIR.mkdir(parents=True, exist_ok=True)
        OBS_DIR.mkdir(parents=True, exist_ok=True)
    except OSError:
        pass
    app = CapturadoraApp()
    return app.run(args)


if __name__ == "__main__":
    raise SystemExit(main())
