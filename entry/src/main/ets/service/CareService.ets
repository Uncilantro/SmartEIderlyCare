import { HealthRecord, CareAlert, ServiceItem, ServiceOrder, CareBill,
  CareNotification, MedicationPlan, RuleResult, Device, TrendPoint } from '../model/Models';
import { AlertLevel, AlertStatus, OrderStatus, PayStatus, PlanStatus, DeviceStatus } from '../model/Enums';
import { CareRepository } from './CareRepository';
import { AlertEngine, createDefaultEngine, AlertRule } from './AlertRule';
import { Validator, ValidationResult } from './Validator';

/**
 * 操作结果:统一封装业务操作的状态与提示,便于 UI 展示。
 */
export class OpResult {
  success: boolean;
  message: string;
  constructor(success: boolean, message: string) {
    this.success = success;
    this.message = message;
  }
}

/**
 * 业务服务层 —— 单一职责:编排业务规则。
 * 依赖倒置:依赖 CareRepository(其本身依赖 IStorage 抽象)与 AlertEngine 抽象。
 * 包含健康监测→判定→预警→通知的完整链路。
 */
export class CareService {
  private repo: CareRepository;
  private engine: AlertEngine;

  constructor(repo: CareRepository) {
    this.repo = repo;
    this.engine = createDefaultEngine();
  }

  getRepository(): CareRepository {
    return this.repo;
  }

  // 注册自定义规则(开闭原则的对外扩展点)。
  registerRule(rule: AlertRule): void {
    this.engine.register(rule);
  }

  /**
   * 健康数据录入:校验 → 规则判定 → 生成预警与通知 → 持久化。
   */
  async submitHealth(record: HealthRecord): Promise<OpResult> {
    const check: ValidationResult = Validator.validateHealth(
      record.heartRate, record.systolic, record.diastolic,
      record.oxygen, record.glucose, record.temperature);
    if (!check.valid) {
      return new OpResult(false, check.message);
    }
    // 规则判定:命中的每一项生成一条预警(预警等级由规则给出)。
    const hits: RuleResult[] = this.engine.evaluateAll(record);
    this.repo.data.records.unshift(record);
    for (const hit of hits) {
      const alertId = Date.now() + Math.floor(Math.random() * 1000);
      const alert: CareAlert = {
        alertId: alertId,
        elderId: record.elderId,
        sourceRecordId: record.recordId,
        level: hit.level,
        metric: hit.metric,
        title: hit.title,
        detail: hit.detail,
        status: AlertStatus.PENDING,
        occurTime: record.measureTime === '刚刚' ? this.nowText() : record.measureTime,
        handler: '未分配',
        handledAt: '',
        escalated: false
      };
      this.repo.data.alerts.unshift(alert);
      this.repo.data.notifications.unshift({
        notificationId: alertId, elderId: record.elderId, alertId: alertId,
        title: '预警提醒 · ' + hit.level, content: hit.title + ':' + hit.detail,
        read: false, createdAt: alert.occurTime
      });
    }
    this.repo.log('family', '录入健康数据', 'health_record');
    await this.repo.persist();
    if (hits.length > 0) {
      return new OpResult(true, '数据已保存,检测到 ' + hits.length + ' 项异常并生成预警。');
    }
    return new OpResult(true, '数据已保存,各项指标正常。');
  }

  /**
   * 家属确认预警:待处理 → 家属已确认。
   */
  async confirmAlert(alertId: number): Promise<OpResult> {
    const alert = this.findAlert(alertId);
    if (alert === undefined) {
      return new OpResult(false, '预警不存在。');
    }
    if (!Validator.canTransitionAlert(alert.status, AlertStatus.FAMILY_CONFIRMED)) {
      return new OpResult(false, '当前状态不允许家属确认。');
    }
    alert.status = AlertStatus.FAMILY_CONFIRMED;
    alert.handler = '王小明（家属）';
    this.repo.log('family', '确认预警', 'alert');
    await this.repo.persist();
    return new OpResult(true, '家属已确认,已通知社区管理员处理。');
  }

  /**
   * 管理员处理预警:家属已确认/已升级 → 处理中 → 已关闭。
   */
  async handleAlert(alertId: number): Promise<OpResult> {
    const alert = this.findAlert(alertId);
    if (alert === undefined) {
      return new OpResult(false, '预警不存在。');
    }
    let next: string;
    if (alert.status === AlertStatus.FAMILY_CONFIRMED || alert.status === AlertStatus.ESCALATED) {
      next = AlertStatus.PROCESSING;
    } else if (alert.status === AlertStatus.PROCESSING) {
      next = AlertStatus.CLOSED;
    } else {
      return new OpResult(false, '需先由家属确认再处理。');
    }
    if (!Validator.canTransitionAlert(alert.status, next)) {
      return new OpResult(false, '当前状态不允许该操作。');
    }
    alert.status = next;
    alert.handler = '赵敏（社区管理员）';
    if (next === AlertStatus.CLOSED) {
      alert.handledAt = this.nowText();
    }
    this.repo.log('admin', '处理预警:' + next, 'alert');
    await this.repo.persist();
    return new OpResult(true, '预警状态已更新为' + next + '。');
  }

  /**
   * 超时升级:待处理超时 → 已升级(紧急)。
   */
  async escalateAlert(alertId: number): Promise<OpResult> {
    const alert = this.findAlert(alertId);
    if (alert === undefined) {
      return new OpResult(false, '预警不存在。');
    }
    if (!Validator.canTransitionAlert(alert.status, AlertStatus.ESCALATED)) {
      return new OpResult(false, '当前状态无需升级。');
    }
    alert.status = AlertStatus.ESCALATED;
    alert.level = AlertLevel.EMERGENCY;
    alert.escalated = true;
    this.repo.data.notifications.unshift({
      notificationId: Date.now(), elderId: alert.elderId, alertId: alert.alertId,
      title: '预警超时升级', content: '预警超时未处理,已升级为紧急并通知社区管理员。',
      read: false, createdAt: this.nowText()
    });
    this.repo.log('system', '预警超时升级', 'alert');
    await this.repo.persist();
    return new OpResult(true, '预警已超时升级为紧急。');
  }

  /**
   * 预约服务:生成订单,同时生成独立账单(实验14:执行状态与资金状态分离)。
   */
  async bookService(item: ServiceItem): Promise<OpResult> {
    if (!item.enabled) {
      return new OpResult(false, '该服务当前不可用。');
    }
    const orderId = Date.now();
    this.repo.data.orders.unshift({
      orderId: orderId, elderId: 1, itemId: item.itemId, itemName: item.name,
      staffName: '待社区排班', scheduledTime: '待确认时间', status: OrderStatus.PENDING_SCHEDULE,
      amount: item.price, createdAt: this.nowText()
    });
    this.repo.data.bills.unshift({
      billId: orderId + 1, orderId: orderId, title: item.name + '服务费',
      amount: item.price, payStatus: PayStatus.UNPAID, createdAt: this.nowText()
    });
    this.repo.log('family', '预约服务:' + item.name, 'service_order');
    await this.repo.persist();
    return new OpResult(true, '已提交预约,等待社区确认排班。');
  }

  /**
   * 订单状态流转:严格按状态机。
   */
  async changeOrderStatus(orderId: number, next: string): Promise<OpResult> {
    const order = this.repo.data.orders.find((o: ServiceOrder) => o.orderId === orderId);
    if (order === undefined) {
      return new OpResult(false, '订单不存在。');
    }
    if (!Validator.canTransitionOrder(order.status, next)) {
      return new OpResult(false, '当前状态不允许变更为' + next + '。');
    }
    order.status = next;
    if (next === OrderStatus.SCHEDULED && order.staffName === '待社区排班') {
      order.staffName = '张丽';
      order.scheduledTime = '明天 11:30';
    }
    this.repo.log('admin', '订单状态:' + next, 'service_order');
    await this.repo.persist();
    return new OpResult(true, '订单状态已更新为' + next + '。');
  }

  /**
   * 模拟支付:仅更新账单,不触碰订单执行状态。
   */
  async payBill(billId: number): Promise<OpResult> {
    const bill = this.repo.data.bills.find((b: CareBill) => b.billId === billId);
    if (bill === undefined) {
      return new OpResult(false, '账单不存在。');
    }
    if (!Validator.canPay(bill.payStatus)) {
      return new OpResult(false, '该账单已支付或状态异常。');
    }
    bill.payStatus = PayStatus.PAID;
    this.repo.log('family', '模拟支付账单', 'bill');
    await this.repo.persist();
    return new OpResult(true, '模拟支付成功。');
  }

  /**
   * 服药打卡:校验计划状态与当日打卡标记。
   */
  async takeMedicine(planId: number): Promise<OpResult> {
    const plan = this.repo.data.plans.find((p: MedicationPlan) => p.planId === planId);
    if (plan === undefined) {
      return new OpResult(false, '用药计划不存在。');
    }
    if (!Validator.canTakeMedicine(plan.status, plan.takenToday)) {
      return new OpResult(false, plan.takenToday ? '该计划今天已打卡。' : '该计划已停用。');
    }
    plan.takenToday = true;
    this.repo.log('elder', '服药打卡:' + plan.medicineName, 'medication_plan');
    await this.repo.persist();
    return new OpResult(true, '服药打卡成功。');
  }

  /**
   * 设备绑定/解绑:改变设备状态。
   */
  async toggleDevice(deviceId: number): Promise<OpResult> {
    const device = this.repo.data.devices.find((d: Device) => d.deviceId === deviceId);
    if (device === undefined) {
      return new OpResult(false, '设备不存在。');
    }
    if (device.status === DeviceStatus.ONLINE) {
      device.status = DeviceStatus.OFFLINE;
      device.lastSeen = '刚刚手动断开';
    } else {
      device.status = DeviceStatus.ONLINE;
      device.lastSeen = '刚刚';
    }
    await this.repo.persist();
    return new OpResult(true, '设备状态已更新为' + device.status + '。');
  }

  /**
   * 趋势数据:按时间正序返回最近 N 条某项指标,用于折线图。
   */
  getTrend(metric: string, limit: number): TrendPoint[] {
    const recent = this.repo.data.records.slice(0, limit).reverse();
    const points: TrendPoint[] = [];
    for (const record of recent) {
      let value = 0;
      if (metric === '心率') {
        value = record.heartRate;
      } else if (metric === '收缩压') {
        value = record.systolic;
      } else if (metric === '血氧') {
        value = record.oxygen;
      } else if (metric === '血糖') {
        value = record.glucose;
      } else if (metric === '体温') {
        value = record.temperature;
      } else {
        value = record.diastolic;
      }
      points.push({ label: record.measureTime, value: value });
    }
    return points;
  }

  // 标记通知已读。
  async markNotificationRead(id: number): Promise<void> {
    const n = this.repo.data.notifications.find((x: CareNotification) => x.notificationId === id);
    if (n !== undefined) {
      n.read = true;
      await this.repo.persist();
    }
  }

  private findAlert(alertId: number): CareAlert | undefined {
    return this.repo.data.alerts.find((a: CareAlert) => a.alertId === alertId);
  }

  private nowText(): string {
    const d = new Date();
    const pad = (n: number): string => n < 10 ? '0' + n : '' + n;
    return pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
  }
}
