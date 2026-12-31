/* Starts the iOS build of Racket in the Simulator and loads the file named by RACKET_SCRIPT.
   Adapted from Marc Jones's racket-mobile (Apache-2.0 OR MIT). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define BOOT_EXTERN extern
#define RACKET_API_EXTERN extern
#include "scheme.h"
#include "boot.h"
#include "api.h"

static ptr list1(ptr a) { return Scons(a, Snil); }
static ptr sym(const char *s) { return Sstring_to_symbol(s); }

int main(int argc, char **argv) {
  char b1[1024], b2[1024], b3[1024];
  const char *dir = getenv("RACKET_BOOT");
  racket_boot_arguments_t ba;
  snprintf(b1, sizeof b1, "%s/petite.boot", dir);
  snprintf(b2, sizeof b2, "%s/scheme.boot", dir);
  snprintf(b3, sizeof b3, "%s/racket.boot", dir);
  memset(&ba, 0, sizeof ba);
  ba.boot1_path = b1; ba.boot2_path = b2; ba.boot3_path = b3;
  ba.exec_file = argv[0];
  ba.collects_dir = getenv("RACKET_COLLECTS");
  ba.config_dir = getenv("RACKET_CONFIG");
  racket_boot(&ba);
  racket_namespace_require(Scons(sym("quote"), list1(sym("#%kernel"))));
  racket_namespace_require(sym("racket/base"));
  racket_eval(Scons(sym("load"), list1(Sstring(getenv("RACKET_SCRIPT")))));
  racket_eval(list1(sym("flush-output")));
  return 0;
}
