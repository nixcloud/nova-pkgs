#include <lauxlib.h>
#include <lua.h>
#include <lualib.h>
#include <stdio.h>

int main(void) {
  lua_State *state = luaL_newstate();
  luaL_openlibs(state);
  if (luaL_dostring(state, "return string.format('lua computes %d', 6 * 7)")) return 1;
  puts(lua_tostring(state, -1));
  lua_close(state);
  return 0;
}
