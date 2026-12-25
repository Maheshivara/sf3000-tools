/* Shows the dummy video driver's RGB565 window surface on a Linux framebuffer.
 * Enabled by SDL_FBDEV=/dev/fb0. SDL_FBDEV_ROTATE=0|90|270 overrides the
 * panel rotation read from the device tree. SDL_FBDEV_SCALE picks the size:
 * fit (default), integer, stretch or none. On a turned panel, a landscape
 * framebuffer is switched to the panel's own size and restored at exit. */
#include "../../SDL_internal.h"
#ifdef SDL_VIDEO_DRIVER_DUMMY

#include <fcntl.h>
#include <linux/fb.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>
#ifdef __mips__
#include <sys/cachectl.h>
#endif
#include "SDL_timer.h"
#include "SDL_log.h"
#include "SDL_stdinc.h"
#include "SDL_surface.h"

/* HiChip scaler: framebuffer size (div) to panel size (mul). */
struct hcfb_scale {
  uint16_t h_div, v_div, h_mul, v_mul;
};
#define HCFB_SET_SCALE _IOW(13, 0, struct hcfb_scale)

static struct fb_var_screeninfo var, saved;
static int switched;
static struct fb_fix_screeninfo fix;
static Uint8 *mem;
static int fd = -1, state, angle, pages, page;

static int panel_angle(void) {
  const char *env = SDL_getenv("SDL_FBDEV_ROTATE");
  unsigned char b[4];
  FILE *f;
  int a = 0;
  if (env)
    return SDL_atoi(env);
  f = fopen("/proc/device-tree/hcrtos/rotate/rotate", "rb");
  if (!f)
    return 0;
  if (fread(b, 1, 4, f) == 4)
    a = (int)((unsigned)b[2] << 8 | b[3]);
  fclose(f);
  return a;
}

static void set_scale(unsigned w, unsigned h, unsigned panel_w,
                      unsigned panel_h) {
  struct hcfb_scale s = {w, h, panel_w, panel_h};
  if (ioctl(fd, HCFB_SET_SCALE, &s) < 0)
    SDL_Log("fbdev: cannot set the scaler");
}

static unsigned panel_w, panel_h; /* native size of a turned panel */

/* One big-endian 32-bit device tree value, 0 if it can't be read. */
static unsigned dt_u32(const char *path) {
  unsigned char b[4];
  unsigned v = 0;
  FILE *f = fopen(path, "rb");
  if (!f)
    return 0;
  if (fread(b, 1, 4, f) == 4)
    v = (unsigned)b[0] << 24 | (unsigned)b[1] << 16 | (unsigned)b[2] << 8 |
        b[3];
  fclose(f);
  return v;
}

/* Boot size from the device tree, else zhijack's TF_PANEL_W/H, else the
 * framebuffer size turned sideways. */
static void find_panel(void) {
  const char *w, *h;

  panel_w = dt_u32("/proc/device-tree/hcrtos/boot-fb0/xres");
  panel_h = dt_u32("/proc/device-tree/hcrtos/boot-fb0/yres");
  if (panel_w && panel_h)
    return;

  /* These are landscape values, so they are swapped. */
  w = SDL_getenv("TF_PANEL_W");
  h = SDL_getenv("TF_PANEL_H");
  if (w && h && SDL_atoi(w) > 0 && SDL_atoi(h) > 0) {
    panel_w = SDL_atoi(h);
    panel_h = SDL_atoi(w);
    return;
  }

  panel_w = saved.yres;
  panel_h = saved.xres;
}

static void fb_restore(void) {
  if (!switched)
    return;
  switched = 0;
  saved.activate = FB_ACTIVATE_NOW;
  ioctl(fd, FBIOPUT_VSCREENINFO, &saved);
  set_scale(saved.xres, saved.yres, panel_w, panel_h);
}

/* Scan out the panel's own portrait size, so nothing resamples the picture. */
static int to_portrait(void) {
  struct fb_var_screeninfo v = var;
  v.xres = v.xres_virtual = panel_w;
  v.yres = panel_h;
  v.yres_virtual = 3 * v.yres;
  v.xoffset = v.yoffset = 0;
  v.activate = FB_ACTIVATE_NOW;
  if (ioctl(fd, FBIOPUT_VSCREENINFO, &v) < 0) {
    v.yres_virtual = 2 * v.yres; /* no room for three pages */
    if (ioctl(fd, FBIOPUT_VSCREENINFO, &v) < 0)
      return -1;
  }
  switched = 1;
  atexit(fb_restore);
  if (ioctl(fd, FBIOGET_VSCREENINFO, &var) < 0 || var.xres != panel_w ||
      var.yres != panel_h)
    return -1;
  return 0;
}

static int fb_start(const char *path) {
  fd = open(path, O_RDWR);
  if (fd < 0 || ioctl(fd, FBIOGET_VSCREENINFO, &var) < 0 ||
      (var.bits_per_pixel != 16 && var.bits_per_pixel != 32))
    return -1;
  saved = var;
  angle = panel_angle();
  if (angle != 90 && angle != 270)
    angle = 0;
  if (angle) {
    find_panel();
    if ((var.xres != panel_w || var.yres != panel_h) && to_portrait())
      return -1;

    set_scale(var.xres, var.yres, var.xres, var.yres);
  }

  if (ioctl(fd, FBIOBLANK, FB_BLANK_UNBLANK) < 0)
    SDL_Log("fbdev: cannot unblank");
  if (ioctl(fd, FBIOGET_FSCREENINFO, &fix) < 0)
    return -1;
  mem = mmap(NULL, fix.smem_len, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  if (mem == MAP_FAILED)
    return -1;
  /* Up to three: one on screen, one waiting for the flip, one to draw. */
  for (pages = 3; pages > 1; --pages)
    if (var.yres_virtual >= pages * var.yres &&
        (size_t)fix.line_length * var.yres * pages <= fix.smem_len)
      break;
  page = (var.yoffset / var.yres + 1) % pages;
  SDL_Log("fbdev: %ux%u %u bpp, rotate %d, %d page(s), %u KB", var.xres,
          var.yres, var.bits_per_pixel, angle, pages,
          (unsigned)(fix.smem_len / 1024));
  return 0;
}

/* Size of the picture on a W x H screen. Larger than the screen: it is cropped.
 */
static void picture_size(int src_w, int src_h, int W, int H, int *w, int *h) {
  const char *mode = SDL_getenv("SDL_FBDEV_SCALE");
  int n = W / src_w < H / src_h ? W / src_w : H / src_h;

  if (mode && !SDL_strcmp(mode, "stretch")) {
    *w = W, *h = H;
  } else if (mode && !SDL_strcmp(mode, "none")) {
    *w = src_w, *h = src_h;
  } else if (mode && !SDL_strcmp(mode, "integer") && n > 0) {
    *w = src_w * n, *h = src_h * n;
  } else { /* fit: keep the shape */
    *w = W, *h = src_h * W / src_w;
    if (*h > H)
      *h = H, *w = src_w * H / src_h;
  }
}

/* Paint every page black, so borders never show old pixels. */
static void clear_pages(Uint32 opaque) {
  size_t size = (size_t)fix.line_length * var.yres * pages, i;
  if (var.bits_per_pixel == 16)
    SDL_memset(mem, 0, size);
  else
    for (i = 0; i < size / 4; ++i)
      ((Uint32 *)mem)[i] = opaque;
#ifdef __mips__
  cacheflush((char *)mem, size, DCACHE);
#endif
}

/* src is RGB565. Scaling is nearest. */
void FBDEV_Present(SDL_Surface *src) {
  static int xmap[2048], last_w = -1, last_h = -1;
  int sideways, W, H, w, h, out_w, out_h, x, y, tx, ty, bytes, sx, sy;
  long pitch, dx, dy, origin;
  Uint8 *base;
  Uint32 opaque;
  /* SDL_FBDEV_STATS=1: log timings every 2 seconds. */
  static Uint64 since, copy_sum, flip_sum;
  static int frames;
  Uint64 t0, t1, t2;

  if (!state) {
    state = fb_start(SDL_getenv("SDL_FBDEV")) ? -1 : 1;
    if (state < 0) {
      fb_restore();
      SDL_Log("fbdev: cannot use the framebuffer");
    }
  }
  if (state < 0)
    return;
  t0 = SDL_GetPerformanceCounter();

  sideways = angle != 0;
  W = sideways ? var.yres : var.xres; /* screen as the player sees it */
  H = sideways ? var.xres : var.yres;
  picture_size(src->w, src->h, W, H, &out_w, &out_h);
  w = out_w < W ? out_w : W; /* visible part, centred */
  h = out_h < H ? out_h : H;
  sx = (out_w - w) / 2;
  sy = (out_h - h) / 2;
  if (w > 2048)
    return;
  for (x = 0; x < w; ++x)
    xmap[x] = (x + sx) * src->w / out_w;

  bytes = var.bits_per_pixel / 8;
  pitch = fix.line_length / bytes;
  /* Framebuffer index of screen pixel (x, y) is origin + x * dx + y * dy. */
  if (angle == 270) {
    dx = pitch;
    dy = -1;
    origin = H - 1;
  } /* clockwise */
  else if (angle == 90) {
    dx = -pitch;
    dy = 1;
    origin = (W - 1) * pitch;
  } else {
    dx = 1;
    dy = pitch;
    origin = 0;
  }
  origin += (W - w) / 2 * dx + (H - h) / 2 * dy;
  base = mem + (size_t)page * var.yres * fix.line_length;
  opaque = var.transp.length
               ? ((1u << var.transp.length) - 1) << var.transp.offset
               : 0;
  if (w != last_w || h != last_h) {
    clear_pages(opaque);
    last_w = w, last_h = h;
  }

  /* In tiles: a turned picture is written column-wise, which misses the cache.
   */
  for (ty = 0; ty < h; ty += 16) {
    for (tx = 0; tx < w; tx += 16) {
      int ye = ty + 16 < h ? ty + 16 : h, xe = tx + 16 < w ? tx + 16 : w;
      for (y = ty; y < ye; ++y) {
        const Uint16 *row =
            (const Uint16 *)((const Uint8 *)src->pixels +
                             ((y + sy) * src->h / out_h) * src->pitch);
        long at = origin + tx * dx + y * dy;
        if (bytes == 2) {
          Uint16 *out = (Uint16 *)base;
          for (x = tx; x < xe; ++x, at += dx)
            out[at] = row[xmap[x]];
        } else {
          Uint32 *out = (Uint32 *)base;
          for (x = tx; x < xe; ++x, at += dx) {
            Uint32 c = row[xmap[x]];
            out[at] = opaque | (c & 0xf800) << 8 | (c & 0x07e0) << 5 |
                      (c & 0x001f) << 3;
          }
        }
      }
    }
  }
#ifdef __mips__
  /* The mapping may be cached; the display reads RAM directly. */
  cacheflush((char *)base, var.yres * fix.line_length, DCACHE);
#endif
  t1 = SDL_GetPerformanceCounter();
  if (pages > 1) {
    var.xoffset = 0;
    var.yoffset = page * var.yres;
    if (ioctl(fd, FBIOPAN_DISPLAY, &var) == 0)
      page = (page + 1) % pages;
    else
      pages = 1, page = 0;
  }

  if (SDL_getenv("SDL_FBDEV_STATS")) {
    double ms = 1000.0 / SDL_GetPerformanceFrequency();
    t2 = SDL_GetPerformanceCounter();
    if (!since)
      since = t0;
    copy_sum += t1 - t0;
    flip_sum += t2 - t1;
    ++frames;
    if ((t2 - since) * ms >= 2000) {
      double total = (t2 - since) * ms;
      SDL_Log("perf: %dx%d->%dx%d fps=%.1f copy=%.1fms flip=%.1fms other=%.1fms",
              src->w, src->h, w, h, frames * 1000 / total,
              copy_sum * ms / frames, flip_sum * ms / frames,
              (total - (copy_sum + flip_sum) * ms) / frames);
      since = t2;
      copy_sum = flip_sum = 0;
      frames = 0;
    }
  }
}
#endif
