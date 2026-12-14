import { HealthRecord, RuleResult } from '../model/Models';
import { AlertLevel, MetricType } from '../model/Enums';

/**
 * 预警规则抽象 —— 开闭原则(OCP)的关键。
 * 新增一种预警规则(如血糖、体温、跌倒)时,只需新增一个 implements AlertRule 的类并注册,
 * 无需修改规则引擎与业务服务的任何代码:对扩展开放、对修改关闭。
 */
export interface AlertRule {
  ruleId: string;
  metric: string;
  evaluate(record: HealthRecord): RuleResult | undefined;
}

/**
 * 通用阈值规则:把阈值抽成配置,判定逻辑与具体指标解耦。
 * 同一套比较逻辑可服务于心率/血压/血氧/血糖/体温任意指标。
 */
export class ThresholdRule implements AlertRule {
  ruleId: string;
  metric: string;
  private unit: string;
  private warnLow: number;
  private warnHigh: number;
  private criticalLow: number;
  private criticalHigh: number;
  private extract: (record: HealthRecord) => number;

  constructor(ruleId: string, metric: string, unit: string,
    warnLow: number, warnHigh: number, criticalLow: number, criticalHigh: number,
    extract: (record: HealthRecord) => number) {
    this.ruleId = ruleId;
    this.metric = metric;
    this.unit = unit;
    this.warnLow = warnLow;
    this.warnHigh = warnHigh;
    this.criticalLow = criticalLow;
    this.criticalHigh = criticalHigh;
    this.extract = extract;
  }

  evaluate(record: HealthRecord): RuleResult | undefined {
    const value = this.extract(record);
    if (!Number.isFinite(value)) {
      return undefined;
    }
    let level: string = '';
    if (value <= this.criticalLow || value >= this.criticalHigh) {
      level = AlertLevel.EMERGENCY;
    } else if (value < this.warnLow || value > this.warnHigh) {
      level = AlertLevel.WARNING;
    } else {
      return undefined;
    }
    const prefix = level === AlertLevel.EMERGENCY ? '紧急' : '警告';
    return {
      level: level,
      metric: this.metric,
      title: `${this.metric}${prefix}`,
      detail: `${this.metric}测量值 ${value}${this.unit},超出${level}阈值,请及时处置。`,
    };
  }
}

/**
 * 跌倒检测规则(演示):模拟可穿戴设备的跌倒事件标记。
 * 体现"扩展用例":异常预警扩展健康监测(实验8的 extend 关系)。
 */
export class FallDetectionRule implements AlertRule {
  ruleId: string = 'rule_fall';
  metric: string = '跌倒检测';

  evaluate(record: HealthRecord): RuleResult | undefined {
    // 演示约定:来源标记为"跌倒设备"即视为一次跌倒事件上报。
    if (record.source === '跌倒设备') {
      return {
        level: AlertLevel.EMERGENCY,
        metric: this.metric,
        title: '检测到跌倒事件',
        detail: '可穿戴设备上报跌倒事件,请立即联系老人并安排救助。',
      };
    }
    return undefined;
  }
}

/**
 * 预警规则引擎:只遍历注册的抽象规则,完全不认识具体规则类型。
 * register() 提供扩展点,evaluateAll() 返回全部命中结果。
 */
export class AlertEngine {
  private rules: AlertRule[] = [];

  register(rule: AlertRule): void {
    this.rules.push(rule);
  }

  unregister(ruleId: string): void {
    this.rules = this.rules.filter((r: AlertRule) => r.ruleId !== ruleId);
  }

  evaluateAll(record: HealthRecord): RuleResult[] {
    const results: RuleResult[] = [];
    for (const rule of this.rules) {
      const result = rule.evaluate(record);
      if (result !== undefined) {
        results.push(result);
      }
    }
    return results;
  }
}

/**
 * 规则工厂:集中注册默认规则。阈值参考需求说明书与医学常识(仅演示)。
 * 调整阈值只需改这里,不动判定逻辑,符合开闭原则。
 */
export function createDefaultEngine(): AlertEngine {
  const engine = new AlertEngine();
  engine.register(new ThresholdRule('rule_heart', MetricType.HEART_RATE, '次/分',
    60, 100, 50, 120, (r: HealthRecord) => r.heartRate));
  engine.register(new ThresholdRule('rule_bp_sys', MetricType.SYSTOLIC, 'mmHg',
    90, 140, 85, 160, (r: HealthRecord) => r.systolic));
  engine.register(new ThresholdRule('rule_bp_dia', MetricType.DIASTOLIC, 'mmHg',
    60, 90, 55, 100, (r: HealthRecord) => r.diastolic));
  engine.register(new ThresholdRule('rule_oxygen', MetricType.OXYGEN, '%',
    95, 100, 90, 100, (r: HealthRecord) => r.oxygen));
  engine.register(new ThresholdRule('rule_glucose', MetricType.GLUCOSE, 'mmol/L',
    3.9, 7.0, 3.0, 11.0, (r: HealthRecord) => r.glucose));
  engine.register(new ThresholdRule('rule_temp', MetricType.TEMPERATURE, '℃',
    36.0, 37.3, 35.0, 38.5, (r: HealthRecord) => r.temperature));
  engine.register(new FallDetectionRule());
  return engine;
}
