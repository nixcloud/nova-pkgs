/* cmd-sh: the part of cmd.exe's language that Perl's makefiles for Windows are
 * written in, so that building Perl starts no cmd.exe, a program from outside
 * the store.
 *
 *   cmd-sh /c COMMAND       as make starts its shell: one argument
 *   cmd-sh /x/d/c COMMAND   as perl starts PERL5SHELL: the rest of the line
 *
 * It knows & && || | ( ) > >> < 2> 2>&1, ^ and quotes, %NAME%, if [not] exist,
 * and the commands in the table below.  Anything else of cmd.exe's, as a
 * batch file, is an error that says so.  A redirection to /dev/null is one to NUL.
 *
 * make takes a shell with "cmd" for its name for cmd.exe and gives it a batch
 * file, which Windows starts through cmd.exe itself, so this has another name.
 */
#include <windows.h>
#include <ctype.h>
#include <io.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void die(const char *format, ...) {
  va_list args;
  va_start(args, format);
  fflush(stdout);
  fprintf(stderr, "cmd-sh: ");
  vfprintf(stderr, format, args);
  fprintf(stderr, "\n");
  exit(1);
}

static char *copy_of(const char *s, size_t n) {
  char *t = malloc(n + 1);
  if (!t) die("out of memory");
  memcpy(t, s, n);
  t[n] = 0;
  return t;
}

/* ---- Words and paths. */

/* The words of a command's arguments, without their quotes. */
static int split(char *s, char **words, int max) {
  int n = 0;
  while (*s) {
    char *out;
    int quoted = 0;
    while (*s == ' ' || *s == '\t') s++;
    if (!*s) break;
    if (n == max) die("too many words");
    words[n++] = out = s;
    for (; *s && (quoted || (*s != ' ' && *s != '\t')); s++) {
      if (*s == '"') quoted = !quoted;
      else *out++ = *s;
    }
    if (*s) s++;
    *out = 0;
  }
  return n;
}

static int is_switch(const char *word) { return word[0] == '/' && isalpha((unsigned char)word[1]) && (!word[2] || word[2] == ':'); }

static int has_switch(char **words, int n, char letter) {
  for (int i = 0; i < n; i++)
    if (is_switch(words[i]) && tolower((unsigned char)words[i][1]) == letter) return 1;
  return 0;
}

static void backslashes(char *path) {
  for (; *path; path++)
    if (*path == '/') *path = '\\';
}

static int is_dir(const char *path) {
  DWORD a = GetFileAttributesA(path);
  return a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_DIRECTORY);
}

static int exists(const char *path) {
  WIN32_FIND_DATAA found;
  HANDLE h;
  if (!strpbrk(path, "*?")) return GetFileAttributesA(path) != INVALID_FILE_ATTRIBUTES;
  h = FindFirstFileA(path, &found);
  if (h == INVALID_HANDLE_VALUE) return 0;
  FindClose(h);
  return 1;
}

/* The directory of a path, with its last separator. */
static size_t dir_length(const char *path) {
  size_t n = strlen(path);
  while (n && path[n - 1] != '\\' && path[n - 1] != ':') n--;
  return n;
}

static void join(char *to, const char *dir, size_t n, const char *name) {
  if (n + strlen(name) + 2 > MAX_PATH) die("path too long: %.*s%s", (int)n, dir, name);
  memcpy(to, dir, n);
  if (n && to[n - 1] != '\\' && to[n - 1] != ':') to[n++] = '\\';
  strcpy(to + n, name);
}

static int make_dirs(const char *path) {
  char part[MAX_PATH];
  size_t n = strlen(path);
  if (n >= MAX_PATH) die("path too long: %s", path);
  strcpy(part, path);
  while (n && part[n - 1] == '\\') part[--n] = 0;
  if (!n || is_dir(part)) return 0;
  n = dir_length(part);
  if (n > 1) {
    char above[MAX_PATH];
    memcpy(above, part, n);
    above[n] = 0;
    if (strcmp(above, part) && !(n == 3 && above[1] == ':')) make_dirs(above);
  }
  if (CreateDirectoryA(part, NULL) || GetLastError() == ERROR_ALREADY_EXISTS) return 0;
  fprintf(stderr, "cmd-sh: cannot make the directory %s\n", part);
  return 1;
}

static int remove_tree(const char *path) {
  char inside[MAX_PATH];
  WIN32_FIND_DATAA found;
  HANDLE h;
  int bad = 0;
  join(inside, path, strlen(path), "*");
  h = FindFirstFileA(inside, &found);
  if (h != INVALID_HANDLE_VALUE) {
    do {
      if (!strcmp(found.cFileName, ".") || !strcmp(found.cFileName, "..")) continue;
      join(inside, path, strlen(path), found.cFileName);
      if (found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) bad |= remove_tree(inside);
      else {
        SetFileAttributesA(inside, FILE_ATTRIBUTE_NORMAL);
        bad |= !DeleteFileA(inside);
      }
    } while (FindNextFileA(h, &found));
    FindClose(h);
  }
  return bad | !RemoveDirectoryA(path);
}

/* Copies a file, or with newer one that is newer than what is there.  The copy
 * is writable, as every file of a build is. */
static int copy_file(const char *from, const char *to, int newer) {
  WIN32_FILE_ATTRIBUTE_DATA a, b;
  if (newer && GetFileAttributesExA(from, GetFileExInfoStandard, &a) && GetFileAttributesExA(to, GetFileExInfoStandard, &b) &&
      CompareFileTime(&a.ftLastWriteTime, &b.ftLastWriteTime) <= 0)
    return 0;
  if (exists(to)) SetFileAttributesA(to, FILE_ATTRIBUTE_NORMAL);
  if (!CopyFileA(from, to, FALSE)) {
    fprintf(stderr, "cmd-sh: cannot copy %s to %s: error %lu\n", from, to, GetLastError());
    return 1;
  }
  SetFileAttributesA(to, FILE_ATTRIBUTE_NORMAL);
  return 0;
}

/* Copies the files a pattern names into a directory, and with deep the
 * directories beside them. */
static int copy_into(const char *pattern, const char *dir, int deep, int newer, int *count) {
  char from[MAX_PATH], to[MAX_PATH];
  WIN32_FIND_DATAA found;
  size_t n = dir_length(pattern);
  int bad = 0;
  HANDLE h = FindFirstFileA(pattern, &found);
  if (h == INVALID_HANDLE_VALUE) return 0;
  do {
    if (!strcmp(found.cFileName, ".") || !strcmp(found.cFileName, "..")) continue;
    join(from, pattern, n, found.cFileName);
    join(to, dir, strlen(dir), found.cFileName);
    if (found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      if (deep) {
        char all[MAX_PATH];
        join(all, from, strlen(from), "*");
        bad |= make_dirs(to) | copy_into(all, to, deep, newer, count);
      }
    } else {
      bad |= make_dirs(dir) | copy_file(from, to, newer);
      ++*count;
    }
  } while (FindNextFileA(h, &found));
  FindClose(h);
  return bad;
}

/* ---- The commands.  Each takes its arguments as they are written. */

#define WORDS                                     \
  char *all[1024], *words[1024];                  \
  int count = split(args, all, 1024), n = 0;      \
  for (int i = 0; i < count; i++)                 \
    if (!is_switch(all[i])) {                     \
      backslashes(all[i]);                        \
      words[n++] = all[i];                        \
    }                                             \
  (void)words

static int do_echo(char *args) {
  if (*args == ' ' || *args == '\t' || *args == '.') args++;
  printf("%s\n", args);
  return 0;
}

static int do_rem(char *args) { (void)args; return 0; }

static int do_exit(char *args) {
  WORDS;
  fflush(stdout);
  exit(n ? atoi(words[0]) : 0);
}

static int do_cd(char *args) {
  WORDS;
  if (n != 1) die("cd takes a directory");
  if (SetCurrentDirectoryA(words[0])) return 0;
  fprintf(stderr, "cmd-sh: cannot enter %s\n", words[0]);
  return 1;
}

static int do_mkdir(char *args) {
  int bad = 0;
  WORDS;
  for (int i = 0; i < n; i++) bad |= make_dirs(words[i]);
  return bad;
}

static int do_rmdir(char *args) {
  int bad = 0;
  WORDS;
  for (int i = 0; i < n; i++) bad |= has_switch(all, count, 's') ? remove_tree(words[i]) : !RemoveDirectoryA(words[i]);
  return bad;
}

static int do_del(char *args) {
  WORDS;
  if (has_switch(all, count, 's')) die("del /s is not supported");
  for (int i = 0; i < n; i++) {
    WIN32_FIND_DATAA found;
    HANDLE h = FindFirstFileA(words[i], &found);
    if (h == INVALID_HANDLE_VALUE) continue;
    do {
      char path[MAX_PATH];
      if (found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) continue;
      join(path, words[i], dir_length(words[i]), found.cFileName);
      SetFileAttributesA(path, FILE_ATTRIBUTE_NORMAL);
      if (!DeleteFileA(path)) fprintf(stderr, "cmd-sh: cannot delete %s\n", path);
    } while (FindNextFileA(h, &found));
    FindClose(h);
  }
  return 0;
}

static int do_rename(char *args) {
  char to[MAX_PATH];
  WORDS;
  if (n != 2) die("rename takes a file and its new name");
  join(to, words[0], dir_length(words[0]), words[1]);
  if (MoveFileA(words[0], to)) return 0;
  fprintf(stderr, "cmd-sh: cannot rename %s to %s\n", words[0], to);
  return 1;
}

static int do_copy(char *args) {
  int done = 0, bad;
  WORDS;
  if (n != 2 || strchr(words[0], '+')) die("copy takes one file and where to copy it");
  if (is_dir(words[1])) bad = copy_into(words[0], words[1], 0, 0, &done);
  else {
    if (strpbrk(words[0], "*?")) die("copy: %s is no directory", words[1]);
    bad = copy_file(words[0], words[1], 0);
    done = 1;
  }
  if (!done) fprintf(stderr, "cmd-sh: copy: there is no %s\n", words[0]);
  return bad || !done;
}

/* A target is a directory, as /i has it, spelled dir, dir\ or dir\*.* */
static int do_xcopy(char *args) {
  char from[MAX_PATH], to[MAX_PATH];
  int done = 0, bad;
  size_t t;
  WORDS;
  if (n != 2) die("xcopy takes what to copy and a directory");
  if (is_dir(words[0])) join(from, words[0], strlen(words[0]), "*");
  else join(from, "", 0, words[0]);
  join(to, "", 0, words[1]);
  t = strlen(to);
  if (t > 3 && !strcmp(to + t - 3, "*.*")) to[t -= 3] = 0;
  while (t > 1 && to[t - 1] == '\\') to[--t] = 0;
  bad = copy_into(from, to, has_switch(all, count, 'e') || has_switch(all, count, 's'), has_switch(all, count, 'd'), &done);
  if (!done) fprintf(stderr, "cmd-sh: xcopy: there is no %s\n", words[0]);
  return bad || !done;
}

static int do_type(char *args) {
  WORDS;
  for (int i = 0; i < n; i++) {
    FILE *f = fopen(words[i], "r");
    int c;
    if (!f) {
      fprintf(stderr, "cmd-sh: there is no %s\n", words[i]);
      return 1;
    }
    while ((c = getc(f)) != EOF) putchar(c);
    fclose(f);
  }
  return 0;
}

static int do_set(char *args) {
  char *equals;
  while (*args == ' ') args++;
  if (*args == '"') {
    char *last = strrchr(++args, '"');
    if (last) *last = 0;
  }
  if (!(equals = strchr(args, '='))) die("set takes NAME=VALUE");
  *equals = 0;
  SetEnvironmentVariableA(args, equals[1] ? equals + 1 : NULL);
  return 0;
}

static const struct {
  const char *name;
  int (*run)(char *);
} commands[] = {
  {"echo", do_echo},     {"rem", do_rem},     {"exit", do_exit},   {"cd", do_cd},       {"chdir", do_cd},
  {"mkdir", do_mkdir},   {"md", do_mkdir},    {"rmdir", do_rmdir}, {"rd", do_rmdir},    {"del", do_del},
  {"erase", do_del},     {"rename", do_rename}, {"ren", do_rename}, {"copy", do_copy},   {"xcopy", do_xcopy},
  {"type", do_type},     {"set", do_set},
};

/* Starts a program with its line as it is written, and waits for it. */
static int run_program(char *line) {
  char name[MAX_PATH], path[MAX_PATH], *part;
  STARTUPINFOA start = {.cb = sizeof start};
  PROCESS_INFORMATION process;
  DWORD code;
  size_t n = 0;
  int quoted = 0;
  for (char *s = line; *s && (quoted || (*s != ' ' && *s != '\t')); s++) {
    if (*s == '"') quoted = !quoted;
    else if (n + 1 < sizeof name) name[n++] = *s;
  }
  name[n] = 0;
  backslashes(name);
  if (strchr(name, '\\') ? !((n = strlen(name)) + 5 < MAX_PATH && strcpy(path, name) && ((exists(path) && !is_dir(path) && strchr(path + dir_length(path), '.')) || exists(strcat(path, ".exe"))))
                         : !SearchPathA(NULL, name, ".exe", MAX_PATH, path, &part)) {
    fprintf(stderr, "cmd-sh: there is no program %s\n", name);
    return 9009;
  }
  n = strlen(path);
  if (n > 4 && (!_stricmp(path + n - 4, ".bat") || !_stricmp(path + n - 4, ".cmd"))) die("%s is a batch file, which only cmd.exe runs", path);
  fflush(stdout);
  start.dwFlags = STARTF_USESTDHANDLES;
  start.hStdInput = (HANDLE)_get_osfhandle(0);
  start.hStdOutput = (HANDLE)_get_osfhandle(1);
  start.hStdError = (HANDLE)_get_osfhandle(2);
  if (!CreateProcessA(path, line, NULL, NULL, TRUE, 0, NULL, NULL, &start, &process)) die("cannot start %s: error %lu", path, GetLastError());
  WaitForSingleObject(process.hProcess, INFINITE);
  GetExitCodeProcess(process.hProcess, &code);
  CloseHandle(process.hProcess);
  CloseHandle(process.hThread);
  return (int)code;
}

/* ---- The language. */

static char *at;    /* what is left of the line */

static void blanks(void) {
  while (*at == ' ' || *at == '\t' || *at == '\r' || *at == '\n') at++;
}

/* One word, with its quotes off, as the target of a redirection. */
static char *word(void) {
  char *start, *out;
  int quoted = 0;
  blanks();
  out = start = copy_of(at, strlen(at));
  for (; *at && (quoted || !strchr(" \t&|<>()", *at)); at++) {
    if (*at == '"') quoted = !quoted;
    else if (*at == '^' && !quoted && at[1]) *out++ = *++at;
    else *out++ = *at;
  }
  *out = 0;
  if (!*start) die("a file name is missing");
  return start;
}

struct redirect {
  int fd, saved, same;
  char *file;
  const char *mode;
};

static int open_redirects(struct redirect *r, int n) {
  fflush(stdout);
  fflush(stderr);
  for (int i = 0; i < n; i++) {
    r[i].saved = _dup(r[i].fd);
    if (r[i].file) {
      FILE *f = fopen(_stricmp(r[i].file, "nul") && strcmp(r[i].file, "/dev/null") ? r[i].file : "NUL", r[i].mode);
      if (!f) die("cannot open %s", r[i].file);
      _dup2(_fileno(f), r[i].fd);
      fclose(f);
    } else
      _dup2(r[i].same, r[i].fd);
  }
  return 0;
}

static void close_redirects(struct redirect *r, int n) {
  fflush(stdout);
  fflush(stderr);
  while (n--) {
    _dup2(r[n].saved, r[n].fd);
    _close(r[n].saved);
  }
}

/* Takes a redirection at the cursor, if one is there. */
static int redirection(struct redirect *r, int *n) {
  char *s = at;
  int fd = -1;
  if (isdigit((unsigned char)*s) && (s[1] == '>' || s[1] == '<')) fd = *s++ - '0';
  if (*s != '>' && *s != '<') return 0;
  if (*n == 8) die("too many redirections");
  r[*n].mode = *s == '<' ? "r" : s[1] == '>' ? "a" : "w";
  r[*n].fd = fd >= 0 ? fd : *s == '<' ? 0 : 1;
  r[*n].file = NULL;
  s += s[0] == '>' && s[1] == '>' ? 2 : 1;
  if (*s == '&') {
    if (!isdigit((unsigned char)s[1])) die("a number is missing after &");
    r[*n].same = s[1] - '0';
    at = s + 2;
  } else {
    at = s;
    r[*n].file = word();
  }
  ++*n;
  return 1;
}

static int list(int run, int inside);

/* One command: a group, an if, one of the table's or a program.  With run off
 * it is read and not run. */
static int command(int run) {
  struct redirect r[8];
  int n = 0, code = 0;
  char *text, *out, *s;
  size_t k;
  blanks();
  while (*at == '@') at++, blanks();

  if (*at == '(') {
    /* The redirections of a group come after it, so it is read twice. */
    char *start = ++at, *end;
    list(0, 1);
    if (*at != ')') die("a ) is missing");
    at++;
    for (blanks(); redirection(r, &n);) blanks();
    end = at;
    if (run) {
      open_redirects(r, n);
      at = start;
      code = list(1, 1);
      close_redirects(r, n);
      at = end;
    }
    return code;
  }

  if (!_strnicmp(at, "if ", 3)) {
    int wanted = 1, holds;
    char *file;
    at += 3;
    blanks();
    if (!_strnicmp(at, "not ", 4)) at += 4, wanted = 0, blanks();
    if (_strnicmp(at, "exist ", 6)) die("if without exist is not supported: %s", at);
    at += 6;
    file = word();
    backslashes(file);
    holds = exists(file) == wanted;
    return command(run && holds);
  }

  /* The command's text, with ^ and the redirections taken out. */
  out = text = copy_of(at, strlen(at));
  for (int quoted = 0; *at;) {
    if (*at == '"') quoted = !quoted;
    if (!quoted) {
      if (strchr("&|)", *at)) break;
      if ((out == text || isspace((unsigned char)out[-1]) || !isdigit((unsigned char)*at)) && redirection(r, &n)) continue;
      if (*at == '^' && at[1]) at++;
      else if (*at == '\n' || *at == '\r') {
        at++;
        *out++ = ' ';
        continue;
      }
    }
    *out++ = *at++;
  }
  while (out > text && (out[-1] == ' ' || out[-1] == '\t')) out--;
  *out = 0;
  if (!*text || !run) return 0;

  open_redirects(r, n);
  for (k = 0; isalpha((unsigned char)text[k]);) k++;
  for (s = NULL, code = -1; code == -1;) {
    for (size_t i = 0; i < sizeof commands / sizeof *commands; i++)
      if (strlen(commands[i].name) == k && !_strnicmp(text, commands[i].name, k) && (!text[k] || strchr(" \t./\\", text[k]))) {
        code = commands[i].run(text + k);
        s = text;
        break;
      }
    if (!s) code = run_program(text);
    break;
  }
  close_redirects(r, n);
  return code;
}

/* A command, or commands joined by |.  Each writes to a file that the next one
 * reads, one after the other, as no command here runs without an end. */
static int pipeline(int run) {
  char dir[MAX_PATH], from[MAX_PATH] = "", to[MAX_PATH];
  int code;
  if (!run) {
    for (command(0), blanks(); at[0] == '|' && at[1] != '|'; blanks()) at++, command(0);
    return 0;
  }
  for (;;) {
    char *start = at;
    int more, n = 0;
    struct redirect r[2];
    command(0);
    blanks();
    more = at[0] == '|' && at[1] != '|';
    if (*from) r[n++] = (struct redirect){.fd = 0, .file = from, .mode = "rb"};
    if (more) {
      if (!GetTempPathA(sizeof dir, dir) || !GetTempFileNameA(dir, "sh", 0, to)) die("cannot make a temporary file");
      r[n++] = (struct redirect){.fd = 1, .file = to, .mode = "wb"};
    }
    at = start;
    open_redirects(r, n);
    code = command(1);
    close_redirects(r, n);
    if (*from) DeleteFileA(from);
    if (!more) return code;
    strcpy(from, to);
    blanks();
    at++;
  }
}

/* Commands joined by &, && and ||, up to the end or, inside a group, its ). */
static int list(int run, int inside) {
  int code = pipeline(run);
  for (;;) {
    blanks();
    if (!*at || (inside && *at == ')')) return code;
    if (at[0] == '&' && at[1] == '&') at += 2, code = code ? (pipeline(0), code) : pipeline(run);
    else if (at[0] == '|' && at[1] == '|') at += 2, code = code ? pipeline(run) : (pipeline(0), code);
    else if (*at == '&') {
      at++;
      blanks();
      if (*at && *at != ')') code = pipeline(run);
    } else die("not understood: %s", at);
  }
}

/* The line with %NAME% replaced, %% as %, as a batch file has it, and each
 * backslash that ends a line dropped with the line's end. */
static char *expand(const char *s) {
  size_t size = strlen(s) + 1, n = 0;
  char *out = malloc(size);
  while (out && *s) {
    const char *value = s, *end;
    char buffer[32768];
    size_t length = 1;
    if (s[0] == '\\' && (s[1] == '\n' || (s[1] == '\r' && s[2] == '\n'))) {
      s += s[1] == '\n' ? 2 : 3;
      continue;
    }
    if (s[0] == '%' && s[1] == '%') s += 2;
    else if (s[0] == '%' && (end = strchr(s + 1, '%')) && end - s < 64 && strspn(s + 1, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_") == (size_t)(end - s - 1)) {
      char *name = copy_of(s + 1, end - s - 1);
      length = GetEnvironmentVariableA(name, buffer, sizeof buffer);
      free(name);
      value = buffer;
      s = end + 1;
    } else s++;
    out = realloc(out, size += length);
    if (!out) break;
    memcpy(out + n, value, length);
    n += length;
  }
  if (!out) die("out of memory");
  out[n] = 0;
  return out;
}

int main(int argc, char **argv) {
  char *line;
  setvbuf(stdout, NULL, _IOFBF, 65536);
  if (argc < 3 || argv[1][0] != '/' || !strstr(argv[1], "/c")) die("usage: cmd-sh /c COMMAND, not %s", GetCommandLineA());
  if (argc == 3 && !strcmp(argv[1], "/c")) line = argv[2];
  else {
    /* perl gives the command unquoted, or in one pair of quotes. */
    int quoted = 0;
    size_t n;
    for (line = GetCommandLineA(); *line && (quoted || (*line != ' ' && *line != '\t')); line++)
      if (*line == '"') quoted = !quoted;
    line = strstr(line, "/c") + 2;
    while (*line == ' ' || *line == '\t') line++;
    n = strlen(line);
    if (line[0] == '"' && n > 1 && line[n - 1] == '"' && (strchr(line + 1, '"') != line + n - 1 || strpbrk(line, " &<>()^|"))) {
      line = copy_of(line + 1, n - 2);
    }
  }
  at = expand(line);
  return list(1, 0);
}
