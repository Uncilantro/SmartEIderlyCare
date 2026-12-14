import { Elder, FamilyMember, Staff, Device, HealthRecord, CareAlert, ServiceItem,
  ServiceOrder, Medicine, MedicationPlan, CareBill, CareNotification, OperationLog } from '../model/Models';
import { IStorage } from './IStorage';

/**
 * 数据访问层 —— 仓储负责管理内存集合与持久化。
 * 依赖倒置:构造时注入 IStorage 抽象,不直接依赖 Preferences。
 * 单一职责:只负责数据的增删改查与持久化,不含业务规则判断。
 */
export class AppData {
  elders: Elder[] = [];
  familyMembers: FamilyMember[] = [];
  staff: Staff[] = [];
  devices: Device[] = [];
  records: HealthRecord[] = [];
  alerts: CareAlert[] = [];
  services: ServiceItem[] = [];
  orders: ServiceOrder[] = [];
  medicines: Medicine[] = [];
  plans: MedicationPlan[] = [];
  bills: CareBill[] = [];
  notifications: CareNotification[] = [];
  logs: OperationLog[] = [];
}

export class CareRepository {
  private storage: IStorage;
  data: AppData;

  // 通过构造函数注入存储抽象(DIP)。
  constructor(storage: IStorage) {
    this.storage = storage;
    this.data = new AppData();
  }

  // 首次使用时写入内置演示数据。
  seedIfEmpty(): void {
    if (this.data.elders.length > 0) {
      return;
    }
    this.data.elders = [
      { elderId: 1, name: '王慧芳', age: 78, gender: '女', phone: '13800001001',
        idCard: '140102194803120028', address: '盐湖区姚孟街道涑水街电信北100米',
        medicalHistory: '高血压、2型糖尿病', emergencyContact: '王小明（儿子）',
        emergencyPhone: '13900001001', status: '在住' },
      { elderId: 2, name: '李秀兰', age: 81, gender: '女', phone: '13800001002',
        idCard: '140102194405060026', address: '盐湖区人民路社区 5 栋 201',
        medicalHistory: '骨关节不适', emergencyContact: '李红（女儿）',
        emergencyPhone: '13900001002', status: '在住' }
    ];
    this.data.familyMembers = [
      { memberId: 1, elderId: 1, name: '王小明', relationship: '儿子', phone: '13900001001', account: 'family' },
      { memberId: 2, elderId: 2, name: '李红', relationship: '女儿', phone: '13900001002', account: 'family2' }
    ];
    this.data.staff = [
      { staffId: 1, name: '张丽', role: '护理员', phone: '13700000001', status: '在岗' },
      { staffId: 2, name: '陈强', role: '康复师', phone: '13700000002', status: '在岗' },
      { staffId: 3, name: '赵敏', role: '社区管理员', phone: '13700000003', status: '在岗' }
    ];
    this.data.devices = [
      { deviceId: 1, elderId: 1, deviceCode: 'BAND-2026-001', deviceType: '智能手环', status: '在线', lastSeen: '刚刚' },
      { deviceId: 2, elderId: 1, deviceCode: 'RADAR-2026-002', deviceType: '睡眠雷达', status: '在线', lastSeen: '刚刚' },
      { deviceId: 3, elderId: 2, deviceCode: 'BAND-2026-003', deviceType: '智能手环', status: '离线', lastSeen: '2 小时前' }
    ];
    this.data.records = [
      { recordId: 1003, elderId: 1, heartRate: 92, systolic: 122, diastolic: 74, oxygen: 98,
        glucose: 5.8, temperature: 36.5, measureTime: '今天 09:20', source: '模拟设备' },
      { recordId: 1002, elderId: 1, heartRate: 75, systolic: 132, diastolic: 82, oxygen: 98,
        glucose: 5.8, temperature: 36.4, measureTime: '昨天 09:10', source: '手动录入' },
      { recordId: 1001, elderId: 1, heartRate: 80, systolic: 145, diastolic: 91, oxygen: 96,
        glucose: 6.4, temperature: 36.6, measureTime: '前天 08:50', source: '模拟设备' }
    ];
    this.data.alerts = [
      { alertId: 501, elderId: 1, sourceRecordId: 1001, level: '警告', metric: '收缩压',
        title: '血压指标偏高', detail: '测量值 145/91 mmHg,建议复测并联系社区工作人员。',
        status: '待处理', occurTime: '前天 08:50', handler: '未分配', handledAt: '', escalated: false },
      { alertId: 502, elderId: 1, sourceRecordId: 0, level: '紧急', metric: '跌倒检测',
        title: '检测到跌倒事件', detail: '睡眠雷达上报跌倒事件,请立即联系老人并安排救助。',
        status: '家属已确认', occurTime: '2025-03-12 17:07:07', handler: '王小明', handledAt: '', escalated: false }
    ];
    this.data.services = [
      { itemId: 1, name: '助餐送餐', category: '家政服务', description: '社区营养餐配送服务,荤素搭配两菜一汤', price: 18, duration: '约 30 分钟', enabled: true },
      { itemId: 2, name: '上门助浴', category: '家政服务', description: '工作人员上门协助安全洗浴', price: 60, duration: '约 60 分钟', enabled: true },
      { itemId: 3, name: '陪诊服务', category: '陪诊服务', description: '就医陪同、取号及流程协助', price: 80, duration: '约 120 分钟', enabled: true },
      { itemId: 4, name: '康复训练', category: '康复训练', description: '按计划进行基础康复活动', price: 50, duration: '约 45 分钟', enabled: true },
      { itemId: 5, name: '居家保洁', category: '家政服务', description: '日常居家清洁与整理', price: 40, duration: '约 60 分钟', enabled: true }
    ];
    this.data.orders = [
      { orderId: 2001, elderId: 1, itemId: 1, itemName: '助餐送餐', staffName: '张丽',
        scheduledTime: '明天 11:30', status: '已排班', amount: 18, createdAt: '昨天 16:30' }
    ];
    this.data.medicines = [
      { medId: 1, name: '苯磺酸氨氯地平片', specification: '5mg×28片', unit: '片', stock: 56 },
      { medId: 2, name: '二甲双胍缓释片', specification: '0.5g×30片', unit: '片', stock: 30 },
      { medId: 3, name: '阿托伐他汀钙片', specification: '20mg×14片', unit: '片', stock: 14 }
    ];
    this.data.plans = [
      { planId: 3001, elderId: 1, medId: 1, medicineName: '苯磺酸氨氯地平片',
        dosage: '1 片', frequency: '每日一次', reminder: '08:00', status: '启用', takenToday: false },
      { planId: 3002, elderId: 1, medId: 2, medicineName: '二甲双胍缓释片',
        dosage: '1 片', frequency: '每日两次', reminder: '20:00', status: '启用', takenToday: true }
    ];
    this.data.bills = [
      { billId: 4001, orderId: 2001, title: '助餐送餐服务费', amount: 18,
        payStatus: '待支付', createdAt: '昨天 16:30' }
    ];
    this.data.notifications = [
      { notificationId: 1, elderId: 1, alertId: 502, title: '报警动态',
        content: '客厅雷达:卧室检测出心率异常,2025-03-12 17:07:07', read: false, createdAt: '17:07' },
      { notificationId: 2, elderId: 1, alertId: 0, title: '服务预约',
        content: '助餐送餐服务已安排工作人员张丽。', read: true, createdAt: '昨天 16:30' }
    ];
    this.data.logs = [
      { logId: 1, operator: 'admin', action: '系统初始化', targetType: 'system', createdAt: '今天 08:00' }
    ];
  }

  // 从本地存储恢复。
  async restore(): Promise<void> {
    const saved = await this.storage.read('repository_v2', '');
    if (saved.length === 0) {
      this.seedIfEmpty();
      await this.persist();
      return;
    }
    try {
      const parsed: Object = JSON.parse(saved) as Object;
      const obj: AppData = parsed as AppData;
      this.data = obj;
    } catch (err) {
      // 数据损坏时回退到内置演示数据,避免首页崩溃。
      console.warn('restore failed, fallback to seed: ' + String(err));
      this.data = new AppData();
      this.seedIfEmpty();
    }
  }

  // 持久化所有集合。
  async persist(): Promise<void> {
    await this.storage.write('repository_v2', JSON.stringify(this.data));
  }

  // 记录操作日志(审计)。
  log(operator: string, action: string, targetType: string): void {
    this.data.logs.unshift({
      logId: Date.now(), operator: operator, action: action,
      targetType: targetType, createdAt: '刚刚'
    });
  }
}
