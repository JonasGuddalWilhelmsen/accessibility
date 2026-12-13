/*
 * LD_PRELOAD shim for xbrlapi on Xwayland.
 *
 * xbrlapi injects braille input into Xwayland with XTest, but applies
 * modifiers such as Shift with XkbLockModifiers(). Xwayland (under Mutter)
 * does not reflect that locked modifier in the state of the injected key
 * event, so shifted characters arrive wrong: dots 4-6 ('%') becomes '5', and
 * dots 1-7 (capital 'A') becomes 'a'. A real modifier key press is forwarded
 * correctly, so this shim replaces XkbLockModifiers() with real modifier key
 * presses.
 *
 * Only the modifier bits xbrlapi actually uses are handled specially. Shift,
 * Control, Alt, Super and AltGr are held down across the injected key event;
 * Caps Lock and Num Lock are tapped because they are lock keys. Unknown bits
 * fall through to the real XkbLockModifiers().
 *
 * Build with braille/xbrlapi-shift-fix/build.sh; see docs/braille.md.
 *
 * Set XKB_SHIFT_FIX_DEBUG=1 to log each call to
 * $XKB_SHIFT_FIX_LOG (default /tmp/xbrlapi-shift-fix.log).
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct _XDisplay Display;
typedef unsigned char Bool;
typedef unsigned long KeySym;
typedef unsigned char KeyCode;

extern KeySym XStringToKeysym(const char *);
extern KeyCode XKeysymToKeycode(Display *, KeySym);
extern int XTestFakeKeyEvent(Display *, unsigned int, Bool, unsigned long);

typedef Bool (*XkbLockModifiers_fn)(Display *, unsigned int, unsigned int, unsigned int);

static XkbLockModifiers_fn real_XkbLockModifiers;
static Display *tracked_display;
static unsigned int held_mask;

#define SHIFT_MASK_BIT (1u << 0)
#define LOCK_MASK_BIT (1u << 1)
#define CONTROL_MASK_BIT (1u << 2)
#define MOD1_MASK_BIT (1u << 3)
#define MOD2_MASK_BIT (1u << 4)
#define MOD3_MASK_BIT (1u << 5)
#define MOD4_MASK_BIT (1u << 6)
#define MOD5_MASK_BIT (1u << 7)

static void
shim_log(const char *format, ...) {
  if (!getenv("XKB_SHIFT_FIX_DEBUG")) return;

  const char *path = getenv("XKB_SHIFT_FIX_LOG");
  if (!path) path = "/tmp/xbrlapi-shift-fix.log";

  FILE *stream = fopen(path, "a");
  if (!stream) return;

  va_list arguments;
  va_start(arguments, format);
  vfprintf(stream, format, arguments);
  va_end(arguments);
  fputc('\n', stream);
  fclose(stream);
}

static int
keycode_for(Display *display, const char *name) {
  KeySym keysym = XStringToKeysym(name);
  if (keysym == 0) return 0;
  return XKeysymToKeycode(display, keysym);
}

static int
is_lock_modifier(unsigned int bit) {
  return (bit == LOCK_MASK_BIT) || (bit == MOD2_MASK_BIT);
}

static int
modifier_keycode(Display *display, unsigned int bit) {
  switch (bit) {
    case SHIFT_MASK_BIT:   return keycode_for(display, "Shift_L");
    case LOCK_MASK_BIT:    return keycode_for(display, "Caps_Lock");
    case CONTROL_MASK_BIT: return keycode_for(display, "Control_L");
    case MOD1_MASK_BIT:    return keycode_for(display, "Alt_L");
    case MOD2_MASK_BIT:    return keycode_for(display, "Num_Lock");
    case MOD3_MASK_BIT:    return keycode_for(display, "ISO_Level5_Shift");
    case MOD4_MASK_BIT:    return keycode_for(display, "Super_L");
    case MOD5_MASK_BIT:    return keycode_for(display, "ISO_Level3_Shift");
    default:               return 0;
  }
}

static void
tap_key(Display *display, int keycode) {
  if (!keycode) return;
  XTestFakeKeyEvent(display, (unsigned int)keycode, 1, 0);
  XTestFakeKeyEvent(display, (unsigned int)keycode, 0, 0);
}

static void
press_key(Display *display, int keycode) {
  if (!keycode) return;
  XTestFakeKeyEvent(display, (unsigned int)keycode, 1, 0);
}

static void
release_key(Display *display, int keycode) {
  if (!keycode) return;
  XTestFakeKeyEvent(display, (unsigned int)keycode, 0, 0);
}

Bool
XkbLockModifiers(Display *display, unsigned int deviceSpec, unsigned int affect, unsigned int values) {
  if (!real_XkbLockModifiers) {
    real_XkbLockModifiers = (XkbLockModifiers_fn)dlsym(RTLD_NEXT, "XkbLockModifiers");
  }

  if (!display) return 0;

  if (display != tracked_display) {
    tracked_display = display;
    held_mask = 0;
  }

  const unsigned int locking = values & affect;
  const unsigned int unlocking = (~values) & affect;

  shim_log("XkbLockModifiers affect=0x%x values=0x%x held=0x%x locking=0x%x unlocking=0x%x",
           affect, values, held_mask, locking, unlocking);

  for (unsigned int bit = 1; bit; bit <<= 1) {
    if (!(locking & bit)) continue;

    int keycode = modifier_keycode(display, bit);
    if (!keycode) {
      if (real_XkbLockModifiers) {
        real_XkbLockModifiers(display, deviceSpec, bit, bit);
      }
      continue;
    }

    if (is_lock_modifier(bit)) {
      if (!(held_mask & bit)) {
        tap_key(display, keycode);
        held_mask |= bit;
      }
    } else if (!(held_mask & bit)) {
      press_key(display, keycode);
      held_mask |= bit;
    }
  }

  for (unsigned int bit = 1; bit; bit <<= 1) {
    if (!(unlocking & bit)) continue;

    int keycode = modifier_keycode(display, bit);
    if (!keycode) {
      if (real_XkbLockModifiers) {
        real_XkbLockModifiers(display, deviceSpec, bit, 0);
      }
      continue;
    }

    if (is_lock_modifier(bit)) {
      if (held_mask & bit) {
        tap_key(display, keycode);
        held_mask &= ~bit;
      }
    } else if (held_mask & bit) {
      release_key(display, keycode);
      held_mask &= ~bit;
    }
  }

  /* Skip the real XkbLockModifiers on purpose: on Xwayland it does not
   * influence the state seen by injected key events, and leaving it active
   * could make modifiers stick. */
  return 1;
}
