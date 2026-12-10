"""Mute Orca speech automatically while OpenCode TTS is speaking."""

import os
from gi.repository import GLib
from orca import speech_manager
from orca.extension import Extension

LOCK_FILE = "/tmp/opencode-tts.speaking"


class OpenCodeDuckExtension(Extension):
    GROUP_LABEL = "OpenCode TTS Ducking"
    DESCRIPTION = "Automatically mutes Orca speech while OpenCode TTS audio is playing."
    VERSION = "1.1.0"

    def __init__(self) -> None:
        super().__init__()
        self._timeout_id: int | None = None
        self._muted_by_extension = False

    def _start(self) -> None:
        if self._timeout_id is not None:
            return
        self._poll_lock()
        self._timeout_id = GLib.timeout_add(150, self._poll_lock)

    def _stop(self) -> None:
        if self._timeout_id is not None:
            GLib.source_remove(self._timeout_id)
            self._timeout_id = None
        if self._muted_by_extension:
            speech_manager.get_manager().set_speech_is_muted(False)
            self._muted_by_extension = False

    def _poll_lock(self) -> bool:
        mgr = speech_manager.get_manager()
        speaking = os.path.exists(LOCK_FILE)

        if speaking and not self._muted_by_extension:
            if not mgr.get_speech_is_muted():
                mgr.interrupt_speech()
                mgr.set_speech_is_muted(True)
                self._muted_by_extension = True
        elif not speaking and self._muted_by_extension:
            mgr.set_speech_is_muted(False)
            self._muted_by_extension = False

        return True

    def on_ready(self) -> None:
        self._start()

    def on_enabled(self) -> None:
        self._start()

    def on_disabled(self) -> None:
        self._stop()

    def on_shutdown(self) -> None:
        self._stop()
