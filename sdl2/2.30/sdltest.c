/* SDL2 test screen for the SF3000 family: FPS, buttons and sound.
 * usage: sdltest [seconds]     SELECT+START quits, A beeps. */
#include <SDL.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>

static int W = 854, H = 480; /* used if the size can't be read */
static volatile sig_atomic_t quit;
static void stop(int s) {
  (void)s;
  quit = 1;
}

/* One big-endian 32-bit device tree value, 0 if it can't be read. */
static int dt_u32(const char *path) {
  unsigned char b[4];
  int v = 0;
  FILE *f = fopen(path, "rb");
  if (!f)
    return 0;
  if (fread(b, 1, 4, f) == 4)
    v = (int)((unsigned)b[0] << 24 | (unsigned)b[1] << 16 |
              (unsigned)b[2] << 8 | b[3]);
  fclose(f);
  return v;
}

/* Boot size from the device tree, else TF_PANEL_W/H, as landscape. */
static void screen_size(void) {
  int w = dt_u32("/proc/device-tree/hcrtos/boot-fb0/xres");
  int h = dt_u32("/proc/device-tree/hcrtos/boot-fb0/yres");
  if (w <= 0 || h <= 0) {
    const char *ew = getenv("TF_PANEL_W"), *eh = getenv("TF_PANEL_H");
    w = ew ? atoi(ew) : 0;
    h = eh ? atoi(eh) : 0;
  }
  if (w > 0 && h > 0) {
    W = w > h ? w : h;
    H = w > h ? h : w;
  }
}

static void fill(SDL_Renderer *r, int x, int y, int w, int h, int cr, int cg,
                 int cb) {
  SDL_Rect a = {x, y, w, h};
  SDL_SetRenderDrawColor(r, cr, cg, cb, 255);
  SDL_RenderFillRect(r, &a);
}

/* 3x5 digits, one bit per cell, top row in the highest bits. */
static void number(SDL_Renderer *r, int value, int x, int y, int s) {
  static const unsigned short font[10] = {0x7b6f, 0x2c97, 0x73e7, 0x72cf,
                                          0x5bc9, 0x79cf, 0x79ef, 0x7249,
                                          0x7bef, 0x7bcf};
  char text[12];
  snprintf(text, sizeof text, "%d", value);
  for (int i = 0; text[i]; ++i)
    for (int bit = 0; bit < 15; ++bit)
      if (font[text[i] - '0'] >> (14 - bit) & 1)
        fill(r, x + i * 4 * s + bit % 3 * s, y + bit / 3 * s, s, s, 255, 255,
             255);
}

static SDL_atomic_t beep; /* audio frames still to sound */

static void tone(void *unused, Uint8 *out, int bytes) {
  static int phase;
  Sint16 *s = (Sint16 *)out;
  int frames = bytes / 4, left = SDL_AtomicGet(&beep);
  for (int i = 0; i < frames; ++i, ++phase)
    s[2 * i] = s[2 * i + 1] =
        i < left ? (phase / 54 & 1 ? 3000 : -3000) : 0; /* ~440 Hz */
  SDL_AtomicAdd(&beep, left > frames ? -frames : -left);
}

int main(int argc, char **argv) {
  int seconds = argc > 1 ? atoi(argv[1]) : 30;
  setenv("SDL_VIDEODRIVER", "dummy", 0);
  setenv("SDL_FBDEV", "/dev/fb0", 0);
  screen_size();
  printf("window %dx%d\n", W, H);
  fflush(stdout);
  if (SDL_Init(SDL_INIT_VIDEO)) {
    fprintf(stderr, "SDL_Init: %s\n", SDL_GetError());
    return 1;
  }
  /* Sound and buttons are optional: the screen test runs without them. */
  SDL_AudioSpec want = {0};
  want.freq = 48000;
  want.format = AUDIO_S16SYS;
  want.channels = 2;
  want.samples = 480;
  want.callback = tone;
  SDL_AudioDeviceID audio = 0;
  if (!SDL_InitSubSystem(SDL_INIT_AUDIO))
    audio = SDL_OpenAudioDevice(NULL, 0, &want, NULL, 0);
  if (!audio)
    printf("no audio: %s\n", SDL_GetError());
  SDL_AtomicSet(&beep, 14400); /* 0.3 s at start */
  if (audio)
    SDL_PauseAudioDevice(audio, 0);
  SDL_GameController *pad = NULL;
  if (!SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER))
    pad = SDL_GameControllerOpen(0);
  if (!pad)
    printf("no buttons: %s\n", SDL_GetError());
  signal(SIGINT, stop);
  signal(SIGTERM, stop);
  SDL_Window *win = SDL_CreateWindow("fps", 0, 0, W, H, 0);
  SDL_Renderer *r =
      win ? SDL_CreateRenderer(win, -1, SDL_RENDERER_SOFTWARE) : NULL;
  if (!r) {
    fprintf(stderr, "SDL: %s\n", SDL_GetError());
    SDL_Quit();
    return 1;
  }

  Uint64 freq = SDL_GetPerformanceFrequency();
  Uint64 start = SDL_GetPerformanceCounter(), mark = start, draw = 0, show = 0;
  int frames = 0, fps = 0, x = 0, y = 100, dx = 4, dy = 3;
  while (!quit &&
         SDL_GetPerformanceCounter() - start < (Uint64)seconds * freq) {
    Uint64 t0 = SDL_GetPerformanceCounter();
    fill(r, 0, 0, W, H, 16, 16, 32);
    static const Uint8 bar[8][3] = {
        {255, 255, 255}, {255, 255, 0}, {0, 255, 255}, {0, 255, 0},
        {255, 0, 255},   {255, 0, 0},   {0, 0, 255},   {0, 0, 0}};
    for (int i = 0; i < 8; ++i)
      fill(r, i * W / 8, H - 80, W / 8 + 1, 80, bar[i][0], bar[i][1],
           bar[i][2]);
    /* One-pixel border and a moving line show cropping and tearing. */
    SDL_Rect edge = {0, 0, W, H};
    SDL_SetRenderDrawColor(r, 255, 0, 0, 255);
    SDL_RenderDrawRect(r, &edge);
    fill(r, (int)((t0 - start) * 240 / freq % W), 0, 4, H - 80, 0, 200, 0);
    fill(r, x, y, 48, 48, 255, 160, 0);
    number(r, fps, 24, 24, 12);
    x += dx;
    y += dy;
    if (x <= 0 || x >= W - 48)
      dx = -dx;
    if (y <= 0 || y >= H - 128)
      dy = -dy;

    /* One square per button, lit while held. */
    int step = (W - 48) / (SDL_CONTROLLER_BUTTON_MAX + 2);
    if (step > 34)
      step = 34; /* narrower screens get smaller squares */
    for (int i = 0; pad && i < SDL_CONTROLLER_BUTTON_MAX + 2; ++i) {
      int held =
          i < SDL_CONTROLLER_BUTTON_MAX
              ? SDL_GameControllerGetButton(pad, (SDL_GameControllerButton)i)
              : SDL_GameControllerGetAxis(
                    pad,
                    (SDL_GameControllerAxis)(SDL_CONTROLLER_AXIS_TRIGGERLEFT +
                                             i - SDL_CONTROLLER_BUTTON_MAX)) >
                    0;
      fill(r, 24 + i * step, H - 120, step - 6, step - 6, held ? 0 : 70, held ? 255 : 70,
           held ? 0 : 70);
    }
    if (pad) {
      /* SDL's B is the button printed A. */
      if (SDL_GameControllerGetButton(pad, SDL_CONTROLLER_BUTTON_B))
        SDL_AtomicSet(&beep, 4800);
      if (SDL_GameControllerGetButton(pad, SDL_CONTROLLER_BUTTON_BACK) &&
          SDL_GameControllerGetButton(pad, SDL_CONTROLLER_BUTTON_START))
        quit = 1;
    }

    SDL_RenderFlush(r);
    Uint64 t1 = SDL_GetPerformanceCounter();
    SDL_RenderPresent(r);
    Uint64 t2 = SDL_GetPerformanceCounter();
    draw += t1 - t0;
    show += t2 - t1;
    SDL_PumpEvents();

    ++frames;
    if (t2 - mark >= freq) {
      fps = (int)(frames * freq / (t2 - mark));
      printf("fps=%d draw=%.1fms present=%.1fms\n", fps,
             1000.0 * draw / freq / frames, 1000.0 * show / freq / frames);
      fflush(stdout);
      frames = 0;
      draw = show = 0;
      mark = t2;
    }
  }
  if (audio)
    SDL_CloseAudioDevice(audio);
  if (pad)
    SDL_GameControllerClose(pad);
  SDL_DestroyRenderer(r);
  SDL_DestroyWindow(win);
  SDL_Quit();
  return 0;
}
