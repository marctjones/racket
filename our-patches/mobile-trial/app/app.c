/* Racket inside a real Android app: boot files read from the app's package, Racket on a thread of its own, output to results.txt. */
#include <fcntl.h>
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <android/log.h>
#define BOOT_EXTERN extern
#define RACKET_API_EXTERN extern
#include "chezscheme.h"
#include "racketcsboot.h"
#include "racketcs.h"

static char files[1024];
static int package_fd;
static jlong places[6];
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }

static void *map(int i, long *len) {
  long page = sysconf(_SC_PAGESIZE), at = places[2 * i], down = at & ~(page - 1);
  char *m = mmap(NULL, places[2 * i + 1] + at - down, PROT_READ, MAP_PRIVATE, package_fd, down);
  if (m == MAP_FAILED) { perror("fail map"); exit(2); }
  *len = places[2 * i + 1];
  return m + (at - down);
}

static void *racket(void *a) {
  racket_boot_arguments_t ba; char coll[1100], etc[1100], mod[1100]; double t0 = now();
  memset(&ba, 0, sizeof ba);
  ba.boot1_data = map(0, &ba.boot1_len); ba.boot2_data = map(1, &ba.boot2_len); ba.boot3_data = map(2, &ba.boot3_len);
  snprintf(coll, sizeof coll, "%s/collects", files); snprintf(etc, sizeof etc, "%s/etc", files);
  ba.exec_file = "trial"; ba.collects_dir = coll; ba.config_dir = etc;
  racket_boot(&ba);
  printf("Racket started from the package in %.0f ms\n", now() - t0);
  racket_namespace_require(Sstring_to_symbol("racket/base"));
  printf("racket/base after %.0f ms\n", now() - t0);
  snprintf(mod, sizeof mod, "%s/trial/app.rkt", files);
  racket_dynamic_require(Scons(Sstring_to_symbol("file"), Scons(Sstring(mod), Snil)), Sfalse);
  printf("== done\n");
  return NULL;
}

JNIEXPORT void JNICALL Java_dev_marctjones_rackettrial_TrialActivity_start(JNIEnv *e, jclass c, jstring f, jstring cache, jstring libs, jint fd, jlongArray p) {
  pthread_t t; pthread_attr_t at; char out[1100]; int o;
  const char *s = (*e)->GetStringUTFChars(e, f, NULL); snprintf(files, sizeof files, "%s", s); setenv("HOME", s, 1); setenv("TRIAL_FILES", s, 1);
  setenv("TMPDIR", (*e)->GetStringUTFChars(e, cache, NULL), 1); setenv("TRIAL_LIBS", (*e)->GetStringUTFChars(e, libs, NULL), 1);
  setenv("PLT_COMPILED_FILE_CHECK", "exists", 1);
  package_fd = fd; (*e)->GetLongArrayRegion(e, p, 0, 6, places);
  snprintf(out, sizeof out, "%s/results.txt", files);
  o = open(out, O_WRONLY | O_CREAT | O_APPEND, 0600); dup2(o, 1); dup2(o, 2); close(o); setvbuf(stdout, NULL, _IOLBF, 0);
  pthread_attr_init(&at); pthread_attr_setstacksize(&at, 64 << 20);
  pthread_create(&t, &at, racket, NULL); pthread_detach(t);
}
