/* SDL audio output through the device's driver.so. Replaces SDL's dummy audio.
 * SDL_SF3000_DRIVER=path   driver.so to use
 * SDL_SF3000_VOLUME=0..100 default: cubegm/sndgain.txt, else 100
 * SDL_SF3000_MONO=0        keep stereo (default mixes down: one speaker) */
#include "../../SDL_internal.h"
#ifdef SDL_AUDIO_DRIVER_DUMMY

#include <dlfcn.h>
#include <stdio.h>
#include <unistd.h>
#include "SDL_timer.h"
#include "SDL_audio.h"
#include "SDL_log.h"
#include "../SDL_audio_c.h"
#include "../SDL_sysaudio.h"
#define _THIS SDL_AudioDevice *_this

#define RATE 48000
#define FRAMES 480                  /* 10 ms */

struct SDL_PrivateAudioData {
    int (*init)(void *device, int rate, int channels);
    int (*play)(const void *buffer, int frames);
    int (*deinit)(void);
    Uint8 *buf;
    Uint32 next;
    int ready, mono, gain;          /* gain: 256 = unchanged */
};

static void *driver;

static const char *driver_path(void)
{
    static const char *models[][2] = {
        { "R36SX", "/mnt/sdcard/cubegm/driver_r36sx.so" },
        { "SF3500", "/mnt/sdcard/cubegm/driver_sf3500.so" },
        { "GB350", "/mnt/sdcard/cubegm/driver_gb350.so" },
    };
    const char *env = SDL_getenv("SDL_SF3000_DRIVER");
    char line[128] = "";
    FILE *f;
    int i;

    if (env) return env;
    env = SDL_getenv("TF_DEVICE");
    if (env) {
        SDL_snprintf(line, sizeof line, "TF_DEVICE=%s", env);
    } else if ((f = fopen("/tmp/tfdevice.env", "r")) != NULL) {
        while (fgets(line, sizeof line, f) && !SDL_strstr(line, "TF_DEVICE=")) {}
        fclose(f);
    }
    for (i = 0; i < 3; ++i) {
        if (SDL_strstr(line, models[i][0]) && !access(models[i][1], R_OK)) return models[i][1];
    }
    env = "/mnt/sdcard/cubegm/driver_sf3000.so";
    return access(env, R_OK) ? "/mnt/sdcard/cubegm/driver.so" : env;
}

static int volume_percent(void)
{
    const char *env = SDL_getenv("SDL_SF3000_VOLUME");
    int v = 100;
    FILE *f;
    if (env) {
        v = SDL_atoi(env);
    } else if ((f = fopen("/mnt/sdcard/cubegm/sndgain.txt", "r")) != NULL) {
        if (fscanf(f, "%d", &v) != 1) v = 100;
        fclose(f);
    }
    return SDL_clamp(v, 0, 100);
}

static int SF3000_OpenDevice(_THIS, const char *devname)
{
    struct SDL_PrivateAudioData *h = SDL_calloc(1, sizeof *h);
    const char *mono = SDL_getenv("SDL_SF3000_MONO");
    if (!h) return SDL_OutOfMemory();
    _this->hidden = h;
    *(void **)&h->init = dlsym(driver, "sound_driver_init");
    *(void **)&h->play = dlsym(driver, "sound_driver_playframe");
    *(void **)&h->deinit = dlsym(driver, "sound_driver_deinit");
    if (!h->init || !h->play || !h->deinit) return SDL_SetError("driver.so has no sound functions");
    h->mono = !mono || SDL_atoi(mono) != 0;
    h->gain = volume_percent() * 256 / 100;

    /* SDL converts whatever the program asked for into this. */
    _this->spec.freq = RATE;
    _this->spec.format = AUDIO_S16SYS;
    _this->spec.channels = 2;
    _this->spec.samples = FRAMES;
    SDL_CalculateAudioSpec(&_this->spec);
    h->buf = SDL_calloc(1, _this->spec.size);
    return h->buf ? 0 : SDL_OutOfMemory();
}

static int start(struct SDL_PrivateAudioData *h)
{
    int i;
    for (i = 0; i < 20; ++i) {
        if (h->init(NULL, RATE, 2) >= 0) return 1;
        SDL_Delay(100);
    }
    SDL_Log("sf3000 audio: sound_driver_init failed");
    return 0;
}

/* The driver's handle is thread-local on some models: init, play and deinit
 * all happen on SDL's audio thread. */
static void SF3000_ThreadInit(_THIS)
{
    struct SDL_PrivateAudioData *h = _this->hidden;
    /* The device can be left half open by the previous program, reporting
     * success but silent. One close and reopen clears that. */
    if (start(h)) {
        h->deinit();
        SDL_Delay(100);
        h->ready = start(h);
    }
    h->next = SDL_GetTicks();
}

static void SF3000_PlayDevice(_THIS)
{
    struct SDL_PrivateAudioData *h = _this->hidden;
    Sint16 *s = (Sint16 *)h->buf;
    int i;
    if (!h->ready) return;
    for (i = 0; i < FRAMES * 2; i += 2) {
        int l = s[i], r = s[i + 1];
        if (h->mono) l = r = (l + r) >> 1;
        s[i] = (Sint16)((l * h->gain) >> 8);
        s[i + 1] = (Sint16)((r * h->gain) >> 8);
    }
    if (h->play(h->buf, FRAMES) < 0) {
        h->deinit();
        SDL_Delay(100);
        h->ready = start(h);
    }
}

/* Some drivers block while playing, others return at once: keep time here. */
static void SF3000_WaitDevice(_THIS)
{
    struct SDL_PrivateAudioData *h = _this->hidden;
    Uint32 now = SDL_GetTicks();
    h->next += FRAMES * 1000 / RATE;
    if ((Sint32)(h->next - now) > 0) SDL_Delay(SDL_min(h->next - now, 20));
    else if ((Sint32)(now - h->next) > 20) h->next = now;
}

static Uint8 *SF3000_GetDeviceBuf(_THIS)
{
    return _this->hidden->buf;
}

static void SF3000_ThreadDeinit(_THIS)
{
    if (_this->hidden->ready) _this->hidden->deinit();
    _this->hidden->ready = 0;
}

static void SF3000_CloseDevice(_THIS)
{
    if (_this->hidden) SDL_free(_this->hidden->buf);
    SDL_free(_this->hidden);
}

static SDL_bool SF3000_Init(SDL_AudioDriverImpl *impl)
{
    /* Left loaded: the driver may keep threads of its own. */
    if (!driver) driver = dlopen(driver_path(), RTLD_LAZY);
    if (!driver) {
        SDL_SetError("sf3000 audio: %s", dlerror());
        return SDL_FALSE;
    }
    impl->OpenDevice = SF3000_OpenDevice;
    impl->ThreadInit = SF3000_ThreadInit;
    impl->ThreadDeinit = SF3000_ThreadDeinit;
    impl->PlayDevice = SF3000_PlayDevice;
    impl->WaitDevice = SF3000_WaitDevice;
    impl->GetDeviceBuf = SF3000_GetDeviceBuf;
    impl->CloseDevice = SF3000_CloseDevice;
    impl->OnlyHasDefaultOutputDevice = SDL_TRUE;
    return SDL_TRUE;
}

/* SDL already lists this symbol. */
AudioBootStrap DUMMYAUDIO_bootstrap = {
    "sf3000", "SF3000 driver.so audio", SF3000_Init, SDL_FALSE
};
#endif
