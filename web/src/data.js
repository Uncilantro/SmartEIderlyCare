export const seed = {
  elders: [
    { id: 'E001', name: '林玉兰', age: 72, sex: '女', area: '晨光社区', address: '晨光社区 3 栋', contact: '林悦', phone: '138****2086', history: '高血压', deviceId: 'D001', consent: true, relation: '母亲' },
    { id: 'E002', name: '周国平', age: 78, sex: '男', area: '晨光社区', address: '晨光社区 8 栋', contact: '周明', phone: '139****6172', history: '糖尿病', deviceId: 'D002', consent: true, relation: '父亲' },
    { id: 'E003', name: '许秀珍', age: 69, sex: '女', area: '松柏社区', address: '松柏社区 2 栋', contact: '许琳', phone: '137****4305', history: '无特殊病史', deviceId: 'D003', consent: true, relation: '祖母' },
    { id: 'E004', name: '陈建华', age: 81, sex: '男', area: '松柏社区', address: '松柏社区 6 栋', contact: '陈宁', phone: '136****9221', history: '冠心病', deviceId: 'D004', consent: true, relation: '父亲' },
  ],
  devices: [
    { id: 'D001', model: '健康手环 A1', elderId: 'E001', status: '在线', battery: 86 },
    { id: 'D002', model: '健康手表 W2', elderId: 'E002', status: '在线', battery: 62 },
    { id: 'D003', model: '健康手环 A1', elderId: 'E003', status: '在线', battery: 91 },
    { id: 'D004', model: '健康手表 W2', elderId: 'E004', status: '离线', battery: 18 },
  ],
  readings: [
    { id: 'R001', elderId: 'E001', time: '2026-10-20T08:30:00', heart: 73, systolic: 129, diastolic: 79, oxygen: 98, temp: 36.5 },
    { id: 'R002', elderId: 'E002', time: '2026-10-20T08:25:00', heart: 91, systolic: 151, diastolic: 92, oxygen: 97, temp: 36.7 },
    { id: 'R003', elderId: 'E003', time: '2026-10-20T08:20:00', heart: 68, systolic: 118, diastolic: 74, oxygen: 99, temp: 36.3 },
    { id: 'R004', elderId: 'E004', time: '2026-10-20T07:50:00', heart: 79, systolic: 138, diastolic: 84, oxygen: 96, temp: 36.6 },
    { id: 'R005', elderId: 'E001', time: '2026-10-19T18:30:00', heart: 78, systolic: 132, diastolic: 82, oxygen: 98, temp: 36.5 },
    { id: 'R006', elderId: 'E001', time: '2026-10-19T12:30:00', heart: 74, systolic: 126, diastolic: 80, oxygen: 97, temp: 36.4 },
    { id: 'R007', elderId: 'E001', time: '2026-10-19T07:30:00', heart: 71, systolic: 124, diastolic: 78, oxygen: 98, temp: 36.5 },
  ],
  alerts: [
    { id: 'A001', elderId: 'E002', time: '2026-10-20T08:25:00', level: '警告', title: '收缩压超过预警阈值', detail: '收缩压 151 mmHg', status: '待处理', note: '' },
    { id: 'A002', elderId: 'E004', time: '2026-10-20T07:50:00', level: '提示', title: '设备离线', detail: '健康手表 W2 暂无新数据', status: '跟进中', note: '联系家属确认设备状态' },
    { id: 'A003', elderId: 'E001', time: '2026-10-19T16:05:00', level: '提示', title: '心率轻微波动', detail: '心率 104 次/分', status: '已处理', note: '已电话核实，无不适' },
  ],
  notifications: [
    { id: 'N001', alertId: 'A001', elderId: 'E002', time: '2026-10-20T08:25:04', channel: '站内信', recipient: '周明', status: '模拟成功' },
    { id: 'N002', alertId: 'A002', elderId: 'E004', time: '2026-10-20T07:50:03', channel: '站内信', recipient: '陈宁', status: '模拟成功' },
  ],
  rules: { heartLow: 50, heartHigh: 100, systolicHigh: 140, oxygenLow: 94, tempHigh: 37.5, interval: 5 },
  channel: '站内信',
};

export const nav = [
  { id: 'overview', label: '总览' }, { id: 'health', label: '健康监测' }, { id: 'alerts', label: '预警处置' },
  { id: 'elders', label: '老人档案' }, { id: 'devices', label: '设备管理' }, { id: 'reports', label: '健康报告' }, { id: 'settings', label: '系统设置' },
];

export const fmt = value => new Date(value).toLocaleString('zh-CN', { month:'2-digit', day:'2-digit', hour:'2-digit', minute:'2-digit', hour12:false });
export const getName = (data, elderId) => data.elders.find(e => e.id === elderId)?.name || elderId;
export const latestFor = (data, elderId) => [...data.readings].filter(r => r.elderId === elderId).sort((a,b) => b.time.localeCompare(a.time))[0];
export function assess(reading, rules) {
  if (reading.fall) return { level:'紧急', title:'检测到跌倒事件', detail:'设备上报跌倒事件' };
  if (reading.oxygen < rules.oxygenLow) return { level:'紧急', title:'血氧低于预警阈值', detail:`血氧 ${reading.oxygen}%` };
  if (reading.systolic > rules.systolicHigh) return { level:'警告', title:'收缩压超过预警阈值', detail:`收缩压 ${reading.systolic} mmHg` };
  if (reading.heart > rules.heartHigh || reading.heart < rules.heartLow) return { level:'警告', title:'心率超出预警范围', detail:`心率 ${reading.heart} 次/分` };
  if (reading.temp > rules.tempHigh) return { level:'警告', title:'体温超过预警阈值', detail:`体温 ${reading.temp} °C` };
  return null;
}
