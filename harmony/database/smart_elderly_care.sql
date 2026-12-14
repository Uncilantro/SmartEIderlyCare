-- 社区智慧养老服务平台数据库脚本（MySQL 8.0）
CREATE DATABASE IF NOT EXISTS smart_elderly_care DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE smart_elderly_care;

CREATE TABLE IF NOT EXISTS elder (
  elder_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(50) NOT NULL,
  id_card VARCHAR(18) UNIQUE,
  gender VARCHAR(8),
  birth_date DATE,
  phone VARCHAR(20),
  address VARCHAR(255),
  medical_history TEXT,
  status VARCHAR(20) NOT NULL DEFAULT '在住',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS family_member (
  member_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  name VARCHAR(50) NOT NULL,
  relationship VARCHAR(20),
  phone VARCHAR(20) NOT NULL,
  account VARCHAR(50) UNIQUE,
  CONSTRAINT fk_family_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS staff (
  staff_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(50) NOT NULL,
  role VARCHAR(30) NOT NULL,
  phone VARCHAR(20),
  status VARCHAR(20) NOT NULL DEFAULT '在岗'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS service_item (
  item_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(80) NOT NULL,
  description VARCHAR(255),
  price DECIMAL(10,2) NOT NULL DEFAULT 0,
  duration_minutes INT NOT NULL DEFAULT 30,
  enabled TINYINT NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS service_order (
  order_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  item_id BIGINT NOT NULL,
  staff_id BIGINT NULL,
  scheduled_at DATETIME NULL,
  status VARCHAR(20) NOT NULL DEFAULT '待排班',
  amount DECIMAL(10,2) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_order_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id),
  CONSTRAINT fk_order_item FOREIGN KEY (item_id) REFERENCES service_item(item_id),
  CONSTRAINT fk_order_staff FOREIGN KEY (staff_id) REFERENCES staff(staff_id),
  INDEX idx_order_elder_status (elder_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS health_record (
  record_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  heart_rate DECIMAL(5,2),
  systolic DECIMAL(5,2),
  diastolic DECIMAL(5,2),
  oxygen DECIMAL(5,2),
  glucose DECIMAL(5,2),
  temperature DECIMAL(4,2),
  measure_time DATETIME NOT NULL,
  source VARCHAR(30) NOT NULL DEFAULT '手动录入',
  CONSTRAINT fk_health_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id),
  INDEX idx_health_elder_time (elder_id, measure_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS medicine (
  med_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100) NOT NULL,
  specification VARCHAR(100),
  unit VARCHAR(20),
  enabled TINYINT NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS medication_plan (
  plan_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  med_id BIGINT NOT NULL,
  dosage VARCHAR(50) NOT NULL,
  frequency VARCHAR(50) NOT NULL,
  reminder_time TIME,
  start_date DATE,
  end_date DATE,
  status VARCHAR(20) NOT NULL DEFAULT '启用',
  CONSTRAINT fk_plan_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id),
  CONSTRAINT fk_plan_medicine FOREIGN KEY (med_id) REFERENCES medicine(med_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS bill (
  bill_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id BIGINT NOT NULL,
  title VARCHAR(100) NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  pay_status VARCHAR(20) NOT NULL DEFAULT '待支付',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_bill_order FOREIGN KEY (order_id) REFERENCES service_order(order_id),
  INDEX idx_bill_status (pay_status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS alert (
  alert_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  source_record_id BIGINT NULL,
  handler_id BIGINT NULL,
  level VARCHAR(20) NOT NULL,
  title VARCHAR(100) NOT NULL,
  detail VARCHAR(500),
  occur_time DATETIME NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT '待处理',
  handled_at DATETIME NULL,
  CONSTRAINT fk_alert_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id),
  CONSTRAINT fk_alert_record FOREIGN KEY (source_record_id) REFERENCES health_record(record_id),
  CONSTRAINT fk_alert_handler FOREIGN KEY (handler_id) REFERENCES staff(staff_id),
  INDEX idx_alert_status_time (status, occur_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 扩展支撑表：设备、通知、报告和审计日志。
CREATE TABLE IF NOT EXISTS device (
  device_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  device_code VARCHAR(80) NOT NULL UNIQUE,
  device_type VARCHAR(40) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT '未连接',
  last_seen DATETIME NULL,
  CONSTRAINT fk_device_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS notification (
  notification_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  alert_id BIGINT NULL,
  title VARCHAR(100) NOT NULL,
  content VARCHAR(500) NOT NULL,
  read_status TINYINT NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_notification_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id),
  CONSTRAINT fk_notification_alert FOREIGN KEY (alert_id) REFERENCES alert(alert_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS health_report (
  report_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  elder_id BIGINT NOT NULL,
  period_type VARCHAR(20) NOT NULL,
  period_start DATE NOT NULL,
  period_end DATE NOT NULL,
  summary TEXT,
  generated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_report_elder FOREIGN KEY (elder_id) REFERENCES elder(elder_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS operation_log (
  log_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  operator_account VARCHAR(50) NOT NULL,
  action VARCHAR(100) NOT NULL,
  target_type VARCHAR(50),
  target_id BIGINT,
  detail VARCHAR(500),
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 预警规则表:把阈值抽成可配置数据,规则可扩展而不改代码(对应实验14改进点与开闭原则)。
CREATE TABLE IF NOT EXISTS alert_rule (
  rule_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  metric VARCHAR(30) NOT NULL,
  unit VARCHAR(10),
  warn_low DECIMAL(8,2),
  warn_high DECIMAL(8,2),
  critical_low DECIMAL(8,2),
  critical_high DECIMAL(8,2),
  enabled TINYINT NOT NULL DEFAULT 1,
  CONSTRAINT uq_alert_rule_metric UNIQUE (metric)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 初始化预警规则(心率/收缩压/血氧/血糖/体温)。
INSERT INTO alert_rule(metric, unit, warn_low, warn_high, critical_low, critical_high) VALUES
('心率', '次/分', 60, 100, 50, 120),
('收缩压', 'mmHg', 90, 140, 80, 160),
('血氧', '%', 95, 100, 90, 100),
('血糖', 'mmol/L', 3.9, 7.0, 3.0, 11.0),
('体温', '℃', 36.0, 37.3, 35.0, 38.5);

-- 初始化服务目录。
INSERT INTO service_item(name, description, price, duration_minutes) VALUES
('助餐送餐', '社区营养餐配送服务', 18.00, 30),
('上门助浴', '工作人员上门协助安全洗浴', 60.00, 60),
('陪诊服务', '就医陪同及流程协助', 80.00, 120),
('康复训练', '按计划开展基础康复活动', 50.00, 45);
