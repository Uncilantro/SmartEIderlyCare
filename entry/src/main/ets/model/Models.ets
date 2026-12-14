/**
 * 数据模型层。每个 interface 对应实验14数据设计中的一张表。
 * 单一职责:只描述数据结构,不含行为。
 */

// 对应 elder 表。
export interface Elder {
  elderId: number;
  name: string;
  age: number;
  gender: string;
  phone: string;
  idCard: string;
  address: string;
  medicalHistory: string;
  emergencyContact: string;
  emergencyPhone: string;
  status: string;
}

// 对应 family_member 表。
export interface FamilyMember {
  memberId: number;
  elderId: number;
  name: string;
  relationship: string;
  phone: string;
  account: string;
}

// 对应 staff 表。
export interface Staff {
  staffId: number;
  name: string;
  role: string;
  phone: string;
  status: string;
}

// 对应 device 表(设备绑定)。
export interface Device {
  deviceId: number;
  elderId: number;
  deviceCode: string;
  deviceType: string;
  status: string;
  lastSeen: string;
}

// 对应 health_record 表。窄表按时间追加,保留趋势。
export interface HealthRecord {
  recordId: number;
  elderId: number;
  heartRate: number;
  systolic: number;
  diastolic: number;
  oxygen: number;
  glucose: number;
  temperature: number;
  measureTime: string;
  source: string;
}

// 对应 alert 表,增加来源记录编号便于追溯(实验14改进点)。
export interface CareAlert {
  alertId: number;
  elderId: number;
  sourceRecordId: number;
  level: string;
  metric: string;
  title: string;
  detail: string;
  status: string;
  occurTime: string;
  handler: string;
  handledAt: string;
  escalated: boolean;
}

// 对应 service_item 表。
export interface ServiceItem {
  itemId: number;
  name: string;
  category: string;
  description: string;
  price: number;
  duration: string;
  enabled: boolean;
}

// 对应 service_order 表。
export interface ServiceOrder {
  orderId: number;
  elderId: number;
  itemId: number;
  itemName: string;
  staffName: string;
  scheduledTime: string;
  status: string;
  amount: number;
  createdAt: string;
}

// 对应 medicine 表。
export interface Medicine {
  medId: number;
  name: string;
  specification: string;
  unit: string;
  stock: number;
}

// 对应 medication_plan 表。
export interface MedicationPlan {
  planId: number;
  elderId: number;
  medId: number;
  medicineName: string;
  dosage: string;
  frequency: string;
  reminder: string;
  status: string;
  takenToday: boolean;
}

// 对应 bill 表。支付状态独立于订单执行状态。
export interface CareBill {
  billId: number;
  orderId: number;
  title: string;
  amount: number;
  payStatus: string;
  createdAt: string;
}

// 对应 notification 表(站内信)。
export interface CareNotification {
  notificationId: number;
  elderId: number;
  alertId: number;
  title: string;
  content: string;
  read: boolean;
  createdAt: string;
}

// 对应 operation_log 表。
export interface OperationLog {
  logId: number;
  operator: string;
  action: string;
  targetType: string;
  createdAt: string;
}

// 健康趋势摘要,用于图表与报告。
export interface TrendPoint {
  label: string;
  value: number;
}

/**
 * 一次预警规则判定的结果。业务服务据此生成 CareAlert。
 * 属于规则接口与业务服务之间的数据契约。
 */
export interface RuleResult {
  level: string;
  metric: string;
  title: string;
  detail: string;
}
