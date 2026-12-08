/* monterey.c - Monterey-specific shell defaults.
 *
 * Copyright (c) 2026 BoxyGT (comportedboxMPG)
 * SPDX-License-Identifier: MIT
 */
#include "config.h"

#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>

#include "shell.h"
#include "variables.h"
#include "monterey.h"

#define HISTNAME ".monterey_history"

static int
writable_dir (const char *path)
{
  struct stat sb;
  return path && *path && stat (path, &sb) == 0 && S_ISDIR (sb.st_mode) &&
	 access (path, W_OK | X_OK) == 0;
}

static char *
join_hist (const char *dir)
{
  size_t len = strlen (dir);
  char *r = (char *) xmalloc (len + sizeof (HISTNAME) + 2);
  strcpy (r, dir);
  if (len == 0 || dir[len - 1] != '/')
    strcat (r, "/");
  strcat (r, HISTNAME);
  return r;
}

/* Persistent history: prefer $HOME when it is a real, writable directory.
   On Android HOME is usually unset or "/" (read-only rootfs), so fall back
   to /data/local/tmp, which both root and the adb shell user can write. */
char *
monterey_default_histfile (void)
{
  char *home = get_string_value ("HOME");

  if (home && strcmp (home, "/") != 0 && writable_dir (home))
    return join_hist (home);
#if defined (__ANDROID__)
  if (writable_dir ("/data/local/tmp"))
    return join_hist ("/data/local/tmp");
#endif
  if (home && *home)
    return join_hist (home);
  return join_hist (".");
}

#if defined (__ANDROID__) && __ANDROID_API__ < 26
/* Oculus Go (Android 7.1, API 25): bionic gained mblen() and the
   getgrent() family only in API 26.  Provide minimal equivalents. */
#include <stdlib.h>
#include <grp.h>

int
mblen (const char *s, size_t n)
{
  return mbtowc ((wchar_t *) NULL, s, n);
}

/* Group enumeration is only used for group-name completion. */
void setgrent (void) { }
struct group *getgrent (void) { return (struct group *) NULL; }
void endgrent (void) { }
#endif
