-- 增量建表，保留 v1.0.0 运行库和历史表；旧硬件数据不再由 API 暴露。
CREATE TABLE IF NOT EXISTS accounts (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL COLLATE NOCASE UNIQUE,
  display_name TEXT NOT NULL,
  role TEXT NOT NULL CHECK(role IN ('admin','elder','family')),
  active INTEGER NOT NULL CHECK(active IN (0,1)),
  password_hash TEXT NOT NULL,
  password_salt TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS account_elders (
  account_id TEXT NOT NULL REFERENCES accounts(id),
  elder_id TEXT NOT NULL REFERENCES elders(id),
  PRIMARY KEY (account_id, elder_id)
);
CREATE TABLE IF NOT EXISTS admin_sessions (
  token_hash TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id),
  expires_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS admin_audit (
  id TEXT PRIMARY KEY,
  actor_id TEXT NOT NULL REFERENCES accounts(id),
  action TEXT NOT NULL,
  target_type TEXT NOT NULL,
  target_id TEXT NOT NULL,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS account_elders_elder ON account_elders(elder_id);
CREATE INDEX IF NOT EXISTS admin_sessions_account ON admin_sessions(account_id);
