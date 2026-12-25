/* The handheld's buttons as one SDL joystick and game controller. cubevol
 * publishes them as a bit mask in SysV shared memory. Replaces SDL's dummy
 * joystick. SDL_SF3000_JOYKEY overrides the key file, /tmp/joy_key. */
#include "../../SDL_internal.h"
#if defined(SDL_JOYSTICK_DUMMY) || defined(SDL_JOYSTICK_DISABLED)

#include "../SDL_joystick_c.h"
#include "../SDL_sysjoystick.h"
#include "SDL_events.h"
#include "SDL_hints.h"
#include "SDL_joystick.h"
#include "SDL_thread.h"
#include "SDL_timer.h"
#include <sys/ipc.h>
#include <sys/shm.h>

/* Joystick buttons 0.. in this order, by the printed label. */
static const int bit_of[] = {13 /*A*/,     14 /*B*/,    12 /*X*/, 15 /*Y*/,
                             10 /*L1*/,    11 /*R1*/,   8 /*L2*/, 9 /*R2*/,
                             0 /*SELECT*/, 3 /*START*/, 16 /*FN*/};
#define BUTTONS ((int)SDL_arraysize(bit_of))

static const volatile Uint32 *keys;
static SDL_atomic_t stable, running;
static SDL_Thread *thread;
static SDL_JoystickID instance;

/* Two programs write the mask, so it flickers: a bit must hold for 3 samples.
 */
static int sample(void *unused) {
  Uint32 state = 0;
  Uint8 count[32] = {0};
  int b;
  while (SDL_AtomicGet(&running)) {
    Uint32 raw = *keys;
    for (b = 0; b < 32; ++b) {
      Uint32 m = 1u << b;
      if ((raw & m) == (state & m))
        count[b] = 0;
      else if (++count[b] >= 3)
        state ^= m, count[b] = 0;
    }
    SDL_AtomicSet(&stable, (int)state);
    SDL_Delay(8);
  }
  return 0;
}

static int SF3000_JoystickInit(void) {
  const char *path = SDL_getenv("SDL_SF3000_JOYKEY");
  key_t key = ftok(path ? path : "/tmp/joy_key", 'a');
  int id = key == (key_t)-1 ? -1 : shmget(key, 4, 0666);
  void *p = id < 0 ? (void *)-1 : shmat(id, NULL, SHM_RDONLY);

  if (p == (void *)-1)
    return 0; /* no buttons here */
  keys = p;
  SDL_AtomicSet(&running, 1);
  SDL_AtomicSet(&stable, 0);
  thread = SDL_CreateThread(sample, "sf3000 buttons", NULL);
  if (!thread)
    return -1;

  SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
  instance = SDL_GetNextJoystickInstanceID();
  SDL_PrivateJoystickAdded(instance);
  return 0;
}

static int SF3000_JoystickGetCount(void) { return keys ? 1 : 0; }
static void SF3000_JoystickDetect(void) {}
static const char *SF3000_JoystickGetDeviceName(int i) {
  return "SF3000 buttons";
}
static const char *SF3000_JoystickGetDevicePath(int i) { return NULL; }
static int SF3000_JoystickGetDeviceSteamVirtualGamepadSlot(int i) { return -1; }
static int SF3000_JoystickGetDevicePlayerIndex(int i) { return 0; }
static void SF3000_JoystickSetDevicePlayerIndex(int i, int p) {}
static SDL_JoystickID SF3000_JoystickGetDeviceInstanceID(int i) {
  return instance;
}

static SDL_JoystickGUID SF3000_JoystickGetDeviceGUID(int i) {
  SDL_JoystickGUID guid;
  SDL_zero(guid);
  SDL_memcpy(guid.data, "SF3000 buttons", 14);
  return guid;
}

static int SF3000_JoystickOpen(SDL_Joystick *joystick, int i) {
  joystick->instance_id = instance;
  joystick->nbuttons = BUTTONS;
  joystick->nhats = 1;
  joystick->naxes = 0;
  return 0;
}

static int SF3000_JoystickRumble(SDL_Joystick *j, Uint16 l, Uint16 h) {
  return SDL_Unsupported();
}
static int SF3000_JoystickRumbleTriggers(SDL_Joystick *j, Uint16 l, Uint16 r) {
  return SDL_Unsupported();
}
static Uint32 SF3000_JoystickGetCapabilities(SDL_Joystick *j) { return 0; }
static int SF3000_JoystickSetLED(SDL_Joystick *j, Uint8 r, Uint8 g, Uint8 b) {
  return SDL_Unsupported();
}
static int SF3000_JoystickSendEffect(SDL_Joystick *j, const void *d, int s) {
  return SDL_Unsupported();
}
static int SF3000_JoystickSetSensorsEnabled(SDL_Joystick *j, SDL_bool e) {
  return SDL_Unsupported();
}

static void SF3000_JoystickUpdate(SDL_Joystick *joystick) {
  Uint32 k = (Uint32)SDL_AtomicGet(&stable);
  Uint8 hat = SDL_HAT_CENTERED;
  int i;
  for (i = 0; i < BUTTONS; ++i)
    SDL_PrivateJoystickButton(joystick, i, (k >> bit_of[i]) & 1);
  if (k & 1u << 4)
    hat |= SDL_HAT_UP;
  if (k & 1u << 5)
    hat |= SDL_HAT_RIGHT;
  if (k & 1u << 6)
    hat |= SDL_HAT_DOWN;
  if (k & 1u << 7)
    hat |= SDL_HAT_LEFT;
  SDL_PrivateJoystickHat(joystick, 0, hat);
}

static void SF3000_JoystickClose(SDL_Joystick *joystick) {}

static void SF3000_JoystickQuit(void) {
  SDL_AtomicSet(&running, 0);
  if (thread)
    SDL_WaitThread(thread, NULL);
  thread = NULL;
  if (keys)
    shmdt((const void *)keys);
  keys = NULL;
}

static void button(SDL_InputMapping *m, int target) {
  m->kind = EMappingKind_Button;
  m->target = (Uint8)target;
}

static void hat(SDL_InputMapping *m, int mask) {
  m->kind = EMappingKind_Hat;
  m->target = (Uint8)mask; /* hat 0 */
}

/* SDL names face buttons by position (A at the bottom). Printed A is on the
 * right and B at the bottom, so those pairs are swapped. */
static SDL_bool SF3000_JoystickGetGamepadMapping(int i,
                                                 SDL_GamepadMapping *out) {
  SDL_zerop(out);
  button(&out->a, 1);
  button(&out->b, 0);
  button(&out->x, 3);
  button(&out->y, 2);
  button(&out->leftshoulder, 4);
  button(&out->rightshoulder, 5);
  button(&out->lefttrigger, 6);
  button(&out->righttrigger, 7);
  button(&out->back, 8);
  button(&out->start, 9);
  button(&out->guide, 10);
  hat(&out->dpup, SDL_HAT_UP);
  hat(&out->dpright, SDL_HAT_RIGHT);
  hat(&out->dpdown, SDL_HAT_DOWN);
  hat(&out->dpleft, SDL_HAT_LEFT);
  return SDL_TRUE;
}

/* SDL already lists this symbol. */
SDL_JoystickDriver SDL_DUMMY_JoystickDriver = {
    SF3000_JoystickInit,
    SF3000_JoystickGetCount,
    SF3000_JoystickDetect,
    SF3000_JoystickGetDeviceName,
    SF3000_JoystickGetDevicePath,
    SF3000_JoystickGetDeviceSteamVirtualGamepadSlot,
    SF3000_JoystickGetDevicePlayerIndex,
    SF3000_JoystickSetDevicePlayerIndex,
    SF3000_JoystickGetDeviceGUID,
    SF3000_JoystickGetDeviceInstanceID,
    SF3000_JoystickOpen,
    SF3000_JoystickRumble,
    SF3000_JoystickRumbleTriggers,
    SF3000_JoystickGetCapabilities,
    SF3000_JoystickSetLED,
    SF3000_JoystickSendEffect,
    SF3000_JoystickSetSensorsEnabled,
    SF3000_JoystickUpdate,
    SF3000_JoystickClose,
    SF3000_JoystickQuit,
    SF3000_JoystickGetGamepadMapping};
#endif
