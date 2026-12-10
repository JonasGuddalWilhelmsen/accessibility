"""Add a keybinding that repeats the most recent thing Orca spoke.

Bound to the Orca modifier (Insert by default) + Left arrow. Listens to Orca's
speech-output hook to remember recent utterances, then re-speaks the latest one.
"""

import time

from orca import keybindings, speech_manager, speech_presenter
from orca.command import KeyboardCommand
from orca.extension import Extension

# Chunks spoken within this many seconds are treated as one utterance.
_UTTERANCE_WINDOW = 0.9
_MAX_BUFFER = 40


class SpeakLastExtension(Extension):
    GROUP_LABEL = "Speak Last Utterance"
    DESCRIPTION = "Adds a command to repeat the most recent thing Orca spoke."
    VERSION = "1.0.0"

    def __init__(self) -> None:
        super().__init__()
        self._buffer: list[str] = []
        self._last_time = 0.0
        self._replaying = False

    def on_ready(self) -> None:
        try:
            with open("/tmp/orca_repeat.loaded", "w", encoding="utf-8") as beacon:
                beacon.write(str(time.time()))
        except Exception:
            pass

    def on_speech_output(self, output):
        if self._replaying:
            return None
        text = (output.text or "").strip()
        if not text:
            return None
        now = time.monotonic()
        if now - self._last_time > _UTTERANCE_WINDOW:
            self._buffer = []
        self._buffer.append(text)
        if len(self._buffer) > _MAX_BUFFER:
            self._buffer = self._buffer[-_MAX_BUFFER:]
        self._last_time = now
        return None

    def repeat_last(self) -> bool:
        text = "\n".join(self._buffer).strip()
        if not text:
            speech_presenter.get_presenter().speak_message("Nothing to repeat.")
            return True

        mgr = speech_manager.get_manager()
        try:
            mgr.interrupt_speech()
        except Exception:
            pass

        self._replaying = True
        try:
            speech_presenter.get_presenter().speak_message(text)
        finally:
            self._replaying = False
        return True

    def _get_commands(self):
        kb = keybindings.KeyBinding("Left", keybindings.ORCA_MODIFIER_MASK)
        return [
            KeyboardCommand(
                "repeatLastUtterance",
                self.repeat_last,
                self.GROUP_LABEL,
                "Repeat the last thing Orca spoke.",
                desktop_keybinding=kb,
                laptop_keybinding=kb,
            )
        ]
