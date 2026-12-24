#include <sqlite3.h>
#include <stdio.h>

int main(void) {
  sqlite3 *db;
  sqlite3_stmt *query;
  if (sqlite3_open(":memory:", &db)) return 1;
  if (sqlite3_exec(db, "create virtual table t using fts5(body); insert into t values ('one two'), ('three');", 0, 0, 0)) return 2;
  if (sqlite3_prepare_v2(db, "select body from t where t match 'two'", -1, &query, 0) || sqlite3_step(query) != SQLITE_ROW) return 3;
  printf("sqlite finds %s\n", sqlite3_column_text(query, 0));
  sqlite3_finalize(query);
  return sqlite3_close(db);
}
