/**
 * 全局枚举与常量定义。
 * 单一职责:本文件只负责类型常量,不含任何业务逻辑。
 */

// 预警等级:对应需求说明书"提示/警告/紧急"三级划分。
export enum AlertLevel {
  INFO = '提示',
  WARNING = '警告',
  EMERGENCY = '紧急'
}

// 预警处理状态:支持家属确认、管理员处理、超时升级的完整流转。
export enum AlertStatus {
  PENDING = '待处理',
  FAMILY_CONFIRMED = '家属已确认',
  PROCESSING = '处理中',
  CLOSED = '已关闭',
  ESCALATED = '已升级'
}

// 服务订单状态机。
export enum OrderStatus {
  PENDING_SCHEDULE = '待排班',
  SCHEDULED = '已排班',
  IN_SERVICE = '服务中',
  COMPLETED = '已完成',
  CANCELLED = '已取消'
}

// 账单支付状态,与订单执行状态相互独立(实验14的建模结论)。
export enum PayStatus {
  UNPAID = '待支付',
  PAID = '已支付（模拟）'
}

// 用药计划状态。
export enum PlanStatus {
  ACTIVE = '启用',
  PAUSED = '暂停',
  STOPPED = '停用'
}

// 设备连接状态。
export enum DeviceStatus {
  ONLINE = '在线',
  OFFLINE = '离线',
  UNBOUND = '未绑定'
}

// 监测指标类型,用于可扩展的预警规则。
export enum MetricType {
  HEART_RATE = '心率',
  SYSTOLIC = '收缩压',
  DIASTOLIC = '舒张压',
  OXYGEN = '血氧',
  GLUCOSE = '血糖',
  TEMPERATURE = '体温'
}

// 用户角色。
export enum UserRole {
  ELDER = '老人',
  FAMILY = '家属',
  ADMIN = '社区管理员'
}

// 演示账号常量。
export class AccountConfig {
  static readonly ELDER: string = 'elder';
  static readonly FAMILY: string = 'family';
  static readonly ADMIN: string = 'admin';
  static readonly PASSWORD: string = '123456';
}
