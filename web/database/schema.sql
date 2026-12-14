PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS elders (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  age INTEGER NOT NULL CHECK(age BETWEEN 1 AND 120),
  sex TEXT NOT NULL,
  area TEXT NOT NULL,
  address TEXT NOT NULL DEFAULT '',
  contact TEXT NOT NULL,
  phone TEXT NOT NULL DEFAULT '',
  history TEXT NOT NULL DEFAULT '',
  device_id TEXT NOT NULL DEFAULT '',
  consent INTEGER NOT NULL CHECK(consent IN (0, 1)),
  relation TEXT NOT NULL DEFAULT ''
);

CREATE TABLE IF NOT EXISTS devices (
  id TEXT PRIMARY KEY,
  model TEXT NOT NULL,
  elder_id TEXT NOT NULL REFERENCES elders(id),
  status TEXT NOT NULL CHECK(status IN ('在线', '离线')),
  battery INTEGER NOT NULL CHECK(battery BETWEEN 0 AND 100)
);

CREATE TABLE IF NOT EXISTS readings (
  id TEXT PRIMARY KEY,
  elder_id TEXT NOT NULL REFERENCES elders(id),
  time TEXT NOT NULL,
  heart REAL NOT NULL,
  systolic REAL NOT NULL,
  diastolic REAL NOT NULL,
  oxygen REAL NOT NULL,
  temp REAL NOT NULL,
  fall INTEGER NOT NULL DEFAULT 0 CHECK(fall IN (0, 1))
);

CREATE TABLE IF NOT EXISTS alerts (
  id TEXT PRIMARY KEY,
  elder_id TEXT NOT NULL REFERENCES elders(id),
  time TEXT NOT NULL,
  level TEXT NOT NULL,
  title TEXT NOT NULL,
  detail TEXT NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('待处理', '跟进中', '已处理')),
  note TEXT NOT NULL DEFAULT ''
);

CREATE TABLE IF NOT EXISTS notifications (
  id TEXT PRIMARY KEY,
  alert_id TEXT NOT NULL REFERENCES alerts(id),
  elder_id TEXT NOT NULL REFERENCES elders(id),
  time TEXT NOT NULL,
  channel TEXT NOT NULL,
  recipient TEXT NOT NULL,
  status TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS readings_elder_time ON readings(elder_id, time DESC);
CREATE INDEX IF NOT EXISTS alerts_elder_time ON alerts(elder_id, time DESC);
CREATE INDEX IF NOT EXISTS notifications_alert ON notifications(alert_id);
