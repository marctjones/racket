/* What an app does that has Racket inside it, tried on Android without an app around it: Racket starts on a thread of its own with a stack
   of a chosen size, its boot files come from memory (one file is mapped, as an app's package would be), its output goes to
   the system's log, and the program's first thread wakes it through a pipe. */
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>
#include <android/log.h>
#define BOOT_EXTERN extern
#define RACKET_API_EXTERN extern
#include "chezscheme.h"
#include "racketcsboot.h"
#include "racketcs.h"

static int wake[2];
static char *dir;
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static double t0;

__attribute__((visibility("default"))) int trial_fd(void) { return wake[0]; }
__attribute__((visibility("default"))) double trial_cpu(void) {      /* CPU time of the whole process, ms */
  struct timespec t; clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6;
}
__attribute__((visibility("default"))) long trial_switches(void) {   /* how often this thread went to sleep and woke */
  struct rusage r; getrusage(RUSAGE_THREAD, &r); return r.ru_nvcsw;
}

static void *map(const char *name, long *len) {
  char p[1024]; struct stat s; void *m; int fd;
  snprintf(p, sizeof p, "%s/boot/%s", dir, name);
  fd = open(p, O_RDONLY);
  if (fd < 0 || fstat(fd, &s)) { fprintf(stderr, "no %s\n", p); exit(2); }
  *len = s.st_size;
  m = mmap(NULL, s.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
  close(fd);
  return m;
}

static void *to_log(void *a) {                                        /* output and errors, line by line, to the log */
  FILE *f = fdopen((int)(intptr_t)a, "r"); char line[4000];
  while (fgets(line, sizeof line, f)) __android_log_write(ANDROID_LOG_INFO, "RacketTrial", line);
  return NULL;
}

static void *racket(void *a) {
  racket_boot_arguments_t ba; char coll[1024], etc[1024];
  memset(&ba, 0, sizeof ba);
  ba.boot1_data = map("petite.boot", &ba.boot1_len);
  ba.boot2_data = map("scheme.boot", &ba.boot2_len);
  ba.boot3_data = map("racket.boot", &ba.boot3_len);
  snprintf(coll, sizeof coll, "%s/collects", dir); snprintf(etc, sizeof etc, "%s/etc", dir);
  ba.exec_file = "embed"; ba.collects_dir = coll; ba.config_dir = etc;
  racket_boot(&ba);
  printf("booted after %.0f ms\n", now() - t0);
  racket_namespace_require(Sstring_to_symbol("racket/base"));
  printf("racket/base after %.0f ms\n", now() - t0); fflush(stdout);
  char mod[1024]; snprintf(mod, sizeof mod, "%s/embed.rkt", dir);
  racket_dynamic_require(Scons(Sstring_to_symbol("file"), Scons(Sstring(mod), Snil)), Sfalse);
  return NULL;
}

static void last_lines(void) { fflush(stdout); usleep(500000); }           /* the log's thread gets to read them, also when Racket ends the program */

int main(int argc, char **argv) {
  pthread_t rt, lt; pthread_attr_t at; int out[2];
  dir = argv[1]; t0 = now(); atexit(last_lines);
  pipe(wake); pipe(out);
  dup2(out[1], 1); dup2(out[1], 2); setvbuf(stdout, NULL, _IOLBF, 0);
  pthread_create(&lt, NULL, to_log, (void *)(intptr_t)out[0]);
  pthread_attr_init(&at); pthread_attr_setstacksize(&at, 64 << 20);
  pthread_create(&rt, &at, racket, NULL);
  sleep(6);                                                           /* Racket waits meanwhile */
  for (int i = 0; i < 20; i++) { double t = now(); write(wake[1], &t, sizeof t); usleep(50000); }
  pthread_join(rt, NULL);
  __android_log_write(ANDROID_LOG_INFO, "RacketTrial", "the program goes on after Racket");
  fflush(stdout); usleep(300000);
  return 0;
}
