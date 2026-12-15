#!/usr/bin/env python3
"""Pruebas de la ocultación de la ventana antes de capturar.

Se ejecutan sin abrir la interfaz: crean una MainWindow sin inicializar GTK y
sustituyen los widgets y las llamadas externas por dobles de prueba.

Uso:
    python3 -m unittest discover -s ~/.config/hypr/scripts/tests -v
"""

from __future__ import annotations

import importlib.util
import json
import os
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] / "capturadora.py"
SPEC = importlib.util.spec_from_file_location("capturadora", SCRIPT)
capturadora = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(capturadora)


class FakeWidget:
    def __init__(self) -> None:
        self.text = ""
        self.sensitive = True

    def set_text(self, text: str) -> None:
        self.text = text

    def set_sensitive(self, sensitive: bool) -> None:
        self.sensitive = sensitive


def make_window() -> capturadora.MainWindow:
    """Crea una ventana sin ejecutar Gtk.Window.__init__."""
    window = capturadora.MainWindow.__new__(capturadora.MainWindow)
    window._capture_mode_index = 0
    window._capture_action_index = 1
    window.capture_status = FakeWidget()
    window.capture_button = FakeWidget()
    window._hidden_for_capture = False
    window._capture_hide_started = 0.0
    window._visible = True
    window.set_visible = lambda visible: setattr(window, "_visible", visible)
    window.hide = lambda: setattr(window, "_visible", False)
    window.present = lambda: None
    return window


class CaptureHideTests(unittest.TestCase):
    def test_start_capture_hides_immediately(self) -> None:
        window = make_window()
        with mock.patch.object(capturadora.GLib, "timeout_add", return_value=1) as add:
            window._start_capture()

        self.assertFalse(window._visible, "la ventana debe ocultarse al capturar")
        self.assertTrue(window._hidden_for_capture)
        self.assertFalse(window.capture_button.sensitive)

        args = add.call_args.args
        self.assertEqual(args[0], capturadora.CAPTURE_POLL_MS)
        self.assertEqual(args[1], window._wait_until_hidden)
        self.assertEqual(args[2:], (0, 1))

    def test_capture_does_not_run_before_the_hide_is_confirmed(self) -> None:
        window = make_window()
        window._run_async = mock.Mock()
        with mock.patch.object(capturadora.GLib, "timeout_add", return_value=1):
            window._start_capture()

        window._run_async.assert_not_called()

    def test_while_mapped_keeps_polling(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._capture_hide_started = 100.0
        window._window_is_mapped = lambda: True
        window._show_error = mock.Mock()
        window._run_async = mock.Mock()

        with mock.patch.object(capturadora.time, "monotonic", return_value=100.1):
            result = window._wait_until_hidden(0, 1)

        self.assertTrue(result, "debe seguir comprobando mientras esté visible")
        window._show_error.assert_not_called()
        window._run_async.assert_not_called()

    def test_timeout_while_mapped_cancels_and_restores(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._capture_hide_started = 100.0
        window._window_is_mapped = lambda: True
        window._show_error = mock.Mock()
        window._run_async = mock.Mock()

        timeout_s = capturadora.CAPTURE_UNMAP_TIMEOUT_MS / 1000
        with mock.patch.object(capturadora.time, "monotonic", return_value=100.0 + timeout_s):
            result = window._wait_until_hidden(0, 1)

        self.assertFalse(result)
        window._show_error.assert_called_once()
        window._run_async.assert_not_called()
        self.assertTrue(window._visible, "debe restaurarse al cancelar")
        self.assertFalse(window._hidden_for_capture)
        self.assertTrue(window.capture_button.sensitive)

    def test_unmapped_waits_one_second_before_capturing(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._visible = False
        window._window_is_mapped = lambda: False
        window._run_async = mock.Mock()

        with mock.patch.object(capturadora.GLib, "timeout_add", return_value=1) as add:
            result = window._wait_until_hidden(0, 1)

        self.assertFalse(result)
        add.assert_called_once()
        args = add.call_args.args
        self.assertEqual(args[0], 1000)
        self.assertEqual(capturadora.CAPTURE_HIDE_DELAY_MS, 1000)
        self.assertEqual(args[1], window._capture_when_hidden)
        self.assertEqual(args[2:], (0, 1))
        window._run_async.assert_not_called()
        self.assertFalse(window._visible, "no debe mostrarse antes de capturar")

    def test_capture_runs_hidden_after_settle(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._visible = False
        window._window_is_mapped = lambda: False
        window._run_async = mock.Mock()

        window._capture_when_hidden(0, 1)

        window._run_async.assert_called_once()
        self.assertFalse(window._visible, "no debe mostrarse hasta terminar la captura")

    def test_remapped_during_settle_polls_again(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._visible = False
        window._window_is_mapped = lambda: True
        window._run_async = mock.Mock()

        with mock.patch.object(capturadora.GLib, "timeout_add", return_value=1) as add:
            result = window._capture_when_hidden(0, 1)

        self.assertFalse(result)
        window._run_async.assert_not_called()
        self.assertEqual(add.call_args.args[0], capturadora.CAPTURE_POLL_MS)
        self.assertEqual(add.call_args.args[1], window._wait_until_hidden)

    def test_capture_done_restores_window(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._visible = False

        window._on_capture_done(("Captura guardada", None))

        self.assertTrue(window._visible)
        self.assertFalse(window._hidden_for_capture)
        self.assertTrue(window.capture_button.sensitive)
        self.assertEqual(window.capture_status.text, "Captura guardada")

    def test_capture_error_restores_window(self) -> None:
        window = make_window()
        window._hidden_for_capture = True
        window._visible = False
        window._show_error = mock.Mock()

        window._on_capture_error("Captura cancelada.")

        window._show_error.assert_called_once_with("Captura cancelada.")
        self.assertTrue(window._visible)
        self.assertTrue(window.capture_button.sensitive)

    def test_every_capture_action_goes_through_hide_flow(self) -> None:
        for mode in range(3):
            for action in range(4):
                window = make_window()
                window._capture_mode_index = mode
                window._capture_action_index = action
                window._run_async = mock.Mock()
                with mock.patch.object(capturadora.GLib, "timeout_add", return_value=1) as add:
                    window._start_capture()
                self.assertFalse(window._visible)
                self.assertTrue(window._hidden_for_capture)
                self.assertEqual(add.call_args.args[2:], (mode, action))


class WindowCloseTests(unittest.TestCase):
    def test_escape_closes_only_the_current_window(self) -> None:
        window = make_window()
        window.close = mock.Mock()

        handled = window._on_key_pressed(
            None, capturadora.Gdk.KEY_Escape, 0, capturadora.Gdk.ModifierType(0)
        )

        self.assertTrue(handled)
        window.close.assert_called_once_with()

    def test_other_keys_do_not_close_the_window(self) -> None:
        window = make_window()
        window.close = mock.Mock()

        handled = window._on_key_pressed(
            None, capturadora.Gdk.KEY_Return, 0, capturadora.Gdk.ModifierType(0)
        )

        self.assertFalse(handled)
        window.close.assert_not_called()


class ApplicationFlagsTests(unittest.TestCase):
    def test_application_allows_multiple_instances(self) -> None:
        # Se evita inicializar GTK para que la prueba no dependa de un display.
        with mock.patch.object(
            capturadora.Gtk.Application, "__init__", return_value=None
        ) as init:
            app = capturadora.CapturadoraApp()

        flags = init.call_args.kwargs["flags"]
        self.assertTrue(flags & capturadora.Gio.ApplicationFlags.NON_UNIQUE)
        self.assertIsNone(app.window)


class WindowMappedTests(unittest.TestCase):
    @staticmethod
    def fake_clients(*clients: dict) -> SimpleNamespace:
        return SimpleNamespace(stdout=json.dumps(list(clients)))

    def test_ignores_other_capturadora_instances(self) -> None:
        window = make_window()
        payload = self.fake_clients(
            {"class": "org.patrick.capturadora", "pid": 999999, "mapped": True}
        )
        with mock.patch.object(capturadora.subprocess, "run", return_value=payload):
            self.assertFalse(window._window_is_mapped())

    def test_detects_own_mapped_window(self) -> None:
        window = make_window()
        payload = self.fake_clients(
            {"class": "org.patrick.capturadora", "pid": os.getpid(), "mapped": True}
        )
        with mock.patch.object(capturadora.subprocess, "run", return_value=payload):
            self.assertTrue(window._window_is_mapped())

    def test_detects_window_without_reported_pid(self) -> None:
        window = make_window()
        payload = self.fake_clients(
            {"class": "org.patrick.capturadora", "pid": 0, "mapped": True}
        )
        with mock.patch.object(capturadora.subprocess, "run", return_value=payload):
            self.assertTrue(window._window_is_mapped())

    def test_detects_own_window_after_hiding(self) -> None:
        window = make_window()
        payload = self.fake_clients(
            {"class": "org.patrick.capturadora", "pid": os.getpid(), "mapped": False}
        )
        with mock.patch.object(capturadora.subprocess, "run", return_value=payload):
            self.assertFalse(window._window_is_mapped())


if __name__ == "__main__":
    unittest.main(verbosity=2)
