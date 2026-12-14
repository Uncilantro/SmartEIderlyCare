import { OrderStatus, AlertStatus, PayStatus, PlanStatus } from '../model/Enums';

/**
 * 数据完整性校验器(实验13"数据完整性"要求)。
 * 集中处理输入范围校验与状态机校验,避免非法数据入库与非法状态迁移。
 * 单一职责:只做校验,不修改数据。
 */
export class ValidationResult {
  valid: boolean;
  message: string;

  constructor(valid: boolean, message: string) {
    this.valid = valid;
    this.message = message;
  }
}

export class Validator {
  // 数值合法性:范围依据需求说明书 3.3 输入输出要求。
  static validateHealth(heartRate: number, systolic: number, diastolic: number,
    oxygen: number, glucose: number, temperature: number): ValidationResult {
    if (!Number.isFinite(heartRate) || heartRate < 30 || heartRate > 220) {
      return new ValidationResult(false, '心率须在 30~220 次/分之间');
    }
    if (!Number.isFinite(systolic) || systolic < 50 || systolic > 250) {
      return new ValidationResult(false, '收缩压须在 50~250 mmHg 之间');
    }
    if (!Number.isFinite(diastolic) || diastolic < 30 || diastolic > 150) {
      return new ValidationResult(false, '舒张压须在 30~150 mmHg 之间');
    }
    if (systolic <= diastolic) {
      return new ValidationResult(false, '收缩压必须大于舒张压');
    }
    if (!Number.isFinite(oxygen) || oxygen < 60 || oxygen > 100) {
      return new ValidationResult(false, '血氧须在 60%~100% 之间');
    }
    if (!Number.isFinite(glucose) || glucose < 1 || glucose > 40) {
      return new ValidationResult(false, '血糖须在 1~40 mmol/L 之间');
    }
    if (!Number.isFinite(temperature) || temperature < 34 || temperature > 43) {
      return new ValidationResult(false, '体温须在 34~43 ℃ 之间');
    }
    return new ValidationResult(true, '校验通过');
  }

  // 手机号:11 位数字。
  static validatePhone(phone: string): boolean {
    return /^1[0-9]{10}$/.test(phone);
  }

  // 身份证:18 位,末位可为数字或 X。
  static validateIdCard(id: string): boolean {
    return /^[0-9]{17}[0-9Xx]$/.test(id);
  }

  // 订单状态机:仅允许合法迁移,防止越级/回退。
  static canTransitionOrder(current: string, next: string): boolean {
    if (current === OrderStatus.COMPLETED || current === OrderStatus.CANCELLED) {
      return false;
    }
    switch (current) {
      case OrderStatus.PENDING_SCHEDULE:
        return next === OrderStatus.SCHEDULED || next === OrderStatus.CANCELLED;
      case OrderStatus.SCHEDULED:
        return next === OrderStatus.IN_SERVICE || next === OrderStatus.CANCELLED;
      case OrderStatus.IN_SERVICE:
        return next === OrderStatus.COMPLETED;
      default:
        return false;
    }
  }

  // 预警状态机:待处理→家属确认→处理中→已关闭;超时可升级。
  static canTransitionAlert(current: string, next: string): boolean {
    if (current === AlertStatus.CLOSED) {
      return false;
    }
    switch (current) {
      case AlertStatus.PENDING:
        return next === AlertStatus.FAMILY_CONFIRMED ||
          next === AlertStatus.ESCALATED || next === AlertStatus.CLOSED;
      case AlertStatus.FAMILY_CONFIRMED:
        return next === AlertStatus.PROCESSING || next === AlertStatus.CLOSED;
      case AlertStatus.PROCESSING:
        return next === AlertStatus.CLOSED;
      case AlertStatus.ESCALATED:
        return next === AlertStatus.PROCESSING || next === AlertStatus.CLOSED;
      default:
        return false;
    }
  }

  // 账单支付状态机:仅待支付可转为已支付。
  static canPay(current: string): boolean {
    return current === PayStatus.UNPAID;
  }

  // 用药计划状态机:停用后不可再打卡。
  static canTakeMedicine(status: string, takenToday: boolean): boolean {
    return status === PlanStatus.ACTIVE && !takenToday;
  }
}
