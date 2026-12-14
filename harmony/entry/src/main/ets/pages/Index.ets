import { common } from '@kit.AbilityKit';
import { CareRepository } from '../service/CareRepository';
import { CareService, OpResult } from '../service/CareService';
import { StorageService } from '../service/StorageService';
import { HealthRecord, CareAlert, ServiceItem, ServiceOrder, MedicationPlan,
  CareBill, CareNotification, Device, Elder, Staff, OperationLog, TrendPoint, Medicine } from '../model/Models';
import { AccountConfig, UserRole, AlertLevel, OrderStatus, PlanStatus } from '../model/Enums';
import { HealthTrendChart } from '../components/HealthTrendChart';

/**
 * 主页面:底部导航组织六大业务模块。
 * 单一职责:UI 只负责展示与事件分发,所有业务判断交给 CareService。
 */
@Entry
@Component
struct Index {
  @State selectedTab: number = 0;
  @State role: string = '家属';
  @State loggedIn: boolean = false;
  @State username: string = '';
  @State password: string = '';
  @State toastText: string = '';
  @State refreshKey: number = 0;

  // 健康录入输入
  @State heartRateInput: string = '76';
  @State systolicInput: string = '122';
  @State diastolicInput: string = '74';
  @State oxygenInput: string = '98';
  @State glucoseInput: string = '5.8';
  @State temperatureInput: string = '36.5';
  @State trendMetric: string = '心率';

  // 业务服务(依赖注入具体仓储,仓储内部依赖 IStorage 抽象)
  private service: CareService = new CareService(new CareRepository(StorageService.getInstance()));

  aboutToAppear(): void {
    const context = getContext(this) as common.UIAbilityContext;
    StorageService.getInstance().init(context).then(() => {
      this.service.getRepository().restore().then(() => {
        this.refreshKey += 1;
      });
    });
  }

  private notify(result: OpResult): void {
    this.toastText = result.message;
    this.refreshKey += 1;
  }

  private toast(message: string): void {
    this.toastText = message;
    this.refreshKey += 1;
  }

  // 账号权限:不同角色看到不同功能(家属/老人/管理员)。
  private isAdmin(): boolean {
    return this.role === UserRole.ADMIN;
  }

  private login(): void {
    const valid = (this.username === AccountConfig.ELDER ||
      this.username === AccountConfig.FAMILY || this.username === AccountConfig.ADMIN) &&
      this.password === AccountConfig.PASSWORD;
    if (!valid) {
      this.toast('账号或密码不正确,请使用演示账号。');
      return;
    }
    this.role = this.username === AccountConfig.ELDER ? UserRole.ELDER :
      (this.username === AccountConfig.ADMIN ? UserRole.ADMIN : UserRole.FAMILY);
    this.loggedIn = true;
    this.toast('已进入' + this.role + '模式');
  }

  private async recordHealth(): Promise<void> {
    const record: HealthRecord = {
      recordId: Date.now(),
      elderId: 1,
      heartRate: Number(this.heartRateInput),
      systolic: Number(this.systolicInput),
      diastolic: Number(this.diastolicInput),
      oxygen: Number(this.oxygenInput),
      glucose: Number(this.glucoseInput),
      temperature: Number(this.temperatureInput),
      measureTime: '刚刚',
      source: '手动录入'
    };
    this.notify(await this.service.submitHealth(record));
  }

  private async confirmAlert(a: CareAlert): Promise<void> {
    this.notify(await this.service.confirmAlert(a.alertId));
  }

  private async handleAlert(a: CareAlert): Promise<void> {
    this.notify(await this.service.handleAlert(a.alertId));
  }

  private async escalateAlert(a: CareAlert): Promise<void> {
    this.notify(await this.service.escalateAlert(a.alertId));
  }

  private async book(item: ServiceItem): Promise<void> {
    this.notify(await this.service.bookService(item));
  }

  private async updateOrder(o: ServiceOrder, status: string): Promise<void> {
    this.notify(await this.service.changeOrderStatus(o.orderId, status));
  }

  private async take(p: MedicationPlan): Promise<void> {
    this.notify(await this.service.takeMedicine(p.planId));
  }

  private async pay(b: CareBill): Promise<void> {
    this.notify(await this.service.payBill(b.billId));
  }

  private async toggleDevice(d: Device): Promise<void> {
    this.notify(await this.service.toggleDevice(d.deviceId));
  }

  private activeAlertCount(): number {
    return this.service.getRepository().data.alerts.filter(
      (a: CareAlert) => a.status !== '已关闭').length;
  }

  build() {
    Column() {
      if (!this.loggedIn) {
        this.loginView();
      } else {
        this.headerView();
        Stack() {
          Scroll() {
            Column() {
              if (this.selectedTab === 0) {
                this.dashboardView();
              } else if (this.selectedTab === 1) {
                this.healthView();
              } else if (this.selectedTab === 2) {
                this.serviceView();
              } else if (this.selectedTab === 3) {
                this.medicineView();
              } else {
                this.manageView();
              }
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 10, bottom: 16 })
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          if (this.toastText.length > 0) {
            Column() {
              Text(this.toastText)
                .fontSize(13).fontColor(Color.White)
                .backgroundColor('#26364A')
                .padding({ left: 16, right: 16, top: 10, bottom: 10 })
                .borderRadius(18)
            }
            .width('92%')
            .margin({ bottom: 18 })
          }
        }
        .layoutWeight(1)
        .alignContent(Alignment.Bottom)
        this.bottomNav();
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F6FA')
  }

  // ============ 登录页 ============
  @Builder
  private loginView() {
    Column({ space: 16 }) {
      Column({ space: 8 }) {
        Text('♥').fontSize(52).fontColor('#2BB3A3')
        Text('社区智慧养老服务平台').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#173B63')
        Text('健康监测 · 异常预警 · 贴心服务').fontSize(13).fontColor('#64748B')
      }
      .margin({ top: 90, bottom: 30 })

      Column({ space: 12 }) {
        TextInput({ placeholder: '请输入账号' })
          .fontSize(16).height(46).backgroundColor('#FFFFFF')
          .onChange((v: string) => this.username = v)
        TextInput({ placeholder: '请输入密码' })
          .type(InputType.Password)
          .fontSize(16).height(46).backgroundColor('#FFFFFF')
          .onChange((v: string) => this.password = v)
        Button('登录').width('100%').height(46).fontSize(17)
          .backgroundColor('#2BB3A3').onClick(() => this.login())
      }
      .width('82%')
      .padding(20)
      .backgroundColor('#FFFFFF')
      .borderRadius(16)

      Column({ space: 6 }) {
        Text('演示账号:elder(老人) / family(家属) / admin(管理员)').fontSize(11).fontColor('#94A3B8')
        Text('统一密码:123456').fontSize(11).fontColor('#94A3B8')
        Text('课程演示系统,健康数据均为模拟数据').fontSize(11).fontColor('#94A3B8')
      }
      .margin({ top: 10 })
    }
    .width('100%').height('100%')
    .linearGradient({ angle: 160, colors: [['#E8F7F4', 0], ['#DCEBF7', 1]] })
  }

  // ============ 顶部标题栏 ============
  @Builder
  private headerView() {
    Row() {
      Column({ space: 2 }) {
        Text('社区智慧养老').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
        Text(this.role + '端 · 幸福社区').fontSize(11).fontColor('#E0F2EF')
      }
      .alignItems(HorizontalAlign.Start)
      Blank()
      Text(this.activeAlertCount() + ' 条待办').fontSize(12).fontColor('#FFFFFF')
        .backgroundColor('#E5484D').padding({ left: 10, right: 10, top: 4, bottom: 4 })
        .borderRadius(12)
    }
    .width('100%').padding({ left: 18, right: 18, top: 16, bottom: 16 })
    .linearGradient({ angle: 90, colors: [['#2FB49F', 0], ['#3BA7C4', 1]] })
  }

  // ============ 底部导航 ============
  @Builder
  private bottomNav() {
    Row() {
      this.navItem(0, '⌂', '首页')
      this.navItem(1, '♥', '监测')
      this.navItem(2, '✚', '服务')
      this.navItem(3, '✿', '用药')
      this.navItem(4, '⚙', '管理')
    }
    .width('100%').height(58)
    .backgroundColor('#FFFFFF')
    .justifyContent(FlexAlign.SpaceAround)
    .shadow({ radius: 8, color: '#1A000000', offsetY: -2 })
  }

  @Builder
  private navItem(index: number, icon: string, label: string) {
    Column({ space: 2 }) {
      Text(icon).fontSize(20).fontColor(this.selectedTab === index ? '#2BB3A3' : '#94A3B8')
      Text(label).fontSize(11).fontColor(this.selectedTab === index ? '#2BB3A3' : '#94A3B8')
    }
    .onClick(() => this.selectedTab = index)
    .width(56)
  }

  // ============ 首页 ============
  @Builder
  private dashboardView() {
    Column({ space: 12 }) {
      // 欢迎卡片(参考截图:适老化大字号、渐变卡片)
      Column({ space: 6 }) {
        Row() {
          Column({ space: 4 }) {
            Text('早上好,欢迎回来').fontSize(13).fontColor('#E0F2EF')
            Text('王慧芳').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
            Text('今天也要关注健康与生活').fontSize(12).fontColor('#E0F2EF')
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text('👵').fontSize(56)
        }
        .width('100%')
      }
      .padding(18)
      .borderRadius(16)
      .linearGradient({ angle: 135, colors: [['#38B8A6', 0], ['#48A8C8', 1]] })

      // 今日健康概览:四大指标卡片
      Row({ space: 8 }) {
        this.metricCard('血氧', '98', '%', '#E8F7F4', '#2BB3A3')
        this.metricCard('心率', '92', '次/分', '#F0F4FF', '#3B6EC4')
      }.width('100%')
      Row({ space: 8 }) {
        this.metricCard('血压', '122/74', 'mmHg', '#FFF5EC', '#E08B3C')
        this.metricCard('体温', '36.5', '℃', '#F5F0FF', '#8B6EC4')
      }.width('100%')

      // 待处理预警
      Row({ space: 10 }) {
        Text('🔔').fontSize(24)
        Column({ space: 2 }) {
          Text('待处理预警').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63')
          Text('异常事件实时提醒,点击查看').fontSize(11).fontColor('#94A3B8')
        }.alignItems(HorizontalAlign.Start)
        Blank()
        Text(this.activeAlertCount() + ' 条').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#E5484D')
      }
      .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
      .onClick(() => {
        this.selectedTab = 1;
        this.trendMetric = '心率';
      })

      // 快捷服务
      Text('快捷服务').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63')
        .width('100%').margin({ top: 4 })
      Row({ space: 8 }) {
        ForEach(this.service.getRepository().data.services.slice(0, 3), (item: ServiceItem) => {
          Column({ space: 6 }) {
            Text(this.serviceIcon(item.category)).fontSize(24)
            Text(item.name).fontSize(13).fontColor('#334155')
            Text('¥' + item.price).fontSize(12).fontWeight(FontWeight.Bold).fontColor('#2674C8')
          }
          .width('33%').padding(12).backgroundColor('#FFFFFF').borderRadius(12)
          .onClick(() => this.selectedTab = 2)
        }, (item: ServiceItem) => '' + item.itemId)
      }.width('100%')

      // 消息通知
      Text('消息通知').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63')
        .width('100%').margin({ top: 4 })
      ForEach(this.service.getRepository().data.notifications.slice(0, 2), (n: CareNotification) => {
        Row({ space: 10 }) {
          Circle({ width: 8, height: 8 }).fill(n.read ? '#CBD5E1' : '#E5484D')
          Column({ space: 2 }) {
            Text(n.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#334155')
            Text(n.content).fontSize(11).fontColor('#94A3B8').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text(n.createdAt).fontSize(10).fontColor('#94A3B8')
        }
        .width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(12)
      }, (n: CareNotification) => '' + n.notificationId)

      Text('系统说明:健康数据、设备与预警均为本地模拟数据,仅供课程演示。')
        .fontSize(10).fontColor('#94A3B8').margin({ top: 6 })
    }
    .width('100%')
  }

  @Builder
  private metricCard(name: string, value: string, unit: string, bg: string, color: string) {
    Column({ space: 4 }) {
      Text(name).fontSize(12).fontColor('#64748B')
      Row({ space: 4 }) {
        Text(value).fontSize(20).fontWeight(FontWeight.Bold).fontColor(color)
        Text(unit).fontSize(10).fontColor('#94A3B8')
      }
    }
    .width('50%').padding(14).backgroundColor(bg).borderRadius(14)
    .alignItems(HorizontalAlign.Start)
  }

  private serviceIcon(category: string): string {
    if (category === '陪诊服务') {
      return '🏥';
    } else if (category === '康复训练') {
      return '🏃';
    }
    return '🧹';
  }

  // ============ 健康监测页 ============
  @Builder
  private healthView() {
    Column({ space: 12 }) {
      Text('健康监测').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#173B63')
        .width('100%')
      Text('录入测量数据,系统自动执行阈值判断并生成分级预警。')
        .fontSize(12).fontColor('#64748B').width('100%')

      // 数据录入卡片
      Column({ space: 10 }) {
        Text('手动录入测量数据').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63')
        Grid() {
          GridItem() { this.inputField('心率(次/分)', this.heartRateInput, (v: string) => this.heartRateInput = v) }
          GridItem() { this.inputField('收缩压(mmHg)', this.systolicInput, (v: string) => this.systolicInput = v) }
          GridItem() { this.inputField('舒张压(mmHg)', this.diastolicInput, (v: string) => this.diastolicInput = v) }
          GridItem() { this.inputField('血氧(%)', this.oxygenInput, (v: string) => this.oxygenInput = v) }
          GridItem() { this.inputField('血糖(mmol/L)', this.glucoseInput, (v: string) => this.glucoseInput = v) }
          GridItem() { this.inputField('体温(℃)', this.temperatureInput, (v: string) => this.temperatureInput = v) }
        }
        .columnsTemplate('1fr 1fr').rowsGap(8).columnsGap(8).width('100%')
        Button('保存并检测').width('100%').height(42).fontSize(15)
          .backgroundColor('#2BB3A3').onClick(() => this.recordHealth())
      }
      .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)

      // 趋势分析折线图
      Column({ space: 8 }) {
        Row() {
          Text('趋势分析').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63')
          Blank()
          Select([{ value: '心率' }, { value: '收缩压' }, { value: '血氧' }, { value: '血糖' }, { value: '体温' }])
            .selected(0)
            .onSelect((index: number, value?: string) => {
              if (value !== undefined && value.length > 0) {
                this.trendMetric = value;
              }
              this.refreshKey += 1;
            })
            .width(100).height(30).font({ size: 12 })
        }.width('100%')
        this.trendChart()
      }
      .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)

      // 历史记录
      Text('历史测量记录').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.records.slice(0, 8), (r: HealthRecord) => {
        Column({ space: 6 }) {
          Row() {
            Text(r.measureTime).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#173B63')
            Blank()
            Text(r.source).fontSize(11).fontColor('#94A3B8')
          }.width('100%')
          Text('心率 ' + r.heartRate + ' · 血压 ' + r.systolic + '/' + r.diastolic + ' mmHg')
            .fontSize(12).fontColor('#334155').width('100%')
          Text('血氧 ' + r.oxygen + '% · 血糖 ' + r.glucose + ' mmol/L · 体温 ' + r.temperature + '℃')
            .fontSize(11).fontColor('#64748B').width('100%')
        }
        .width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(12)
      }, (r: HealthRecord) => '' + r.recordId)

      // 预警记录与处理流转
      Text('异常预警记录').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.alerts, (a: CareAlert) => {
        this.alertCard(a)
      }, (a: CareAlert) => '' + a.alertId)
    }
    .width('100%')
  }

  @Builder
  private inputField(label: string, value: string, change: (v: string) => void) {
    Column({ space: 4 }) {
      Text(label).fontSize(11).fontColor('#64748B')
      TextInput({ text: value })
        .fontSize(14).height(38).backgroundColor('#F2F6FA')
        .onChange((v: string) => change(v))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private trendChart() {
    Column({ space: 4 }) {
      HealthTrendChart({
        values: this.trendValues(),
        chartHeight: 120,
        lineColor: '#2BB3A3'
      })
      Row({ space: 12 }) {
        Text('最近 ' + this.trendValues().length + ' 次测量')
          .fontSize(10).fontColor('#94A3B8')
        Blank()
        Text('指标:' + this.trendMetric).fontSize(10).fontColor('#94A3B8')
      }.width('100%')
    }.width('100%')
  }

  private trendValues(): number[] {
    const points: TrendPoint[] = this.service.getTrend(this.trendMetric, 5);
    const arr: number[] = [];
    for (const p of points) {
      arr.push(p.value);
    }
    return arr;
  }

  @Builder
  private alertCard(a: CareAlert) {
    Column({ space: 8 }) {
      Row() {
        Text(a.title).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#173B63')
        Blank()
        Text(a.level).fontSize(11).fontColor(Color.White)
          .backgroundColor(a.level === AlertLevel.EMERGENCY ? '#E5484D' :
            (a.level === AlertLevel.WARNING ? '#F59E0B' : '#3B82F6'))
          .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(10)
      }.width('100%')
      Text(a.detail).fontSize(12).fontColor('#64748B').width('100%')
      Text('来源记录:' + a.sourceRecordId + ' · 状态:' + a.status + ' · 处理人:' + a.handler)
        .fontSize(11).fontColor('#94A3B8').width('100%')
      if (a.status !== '已关闭') {
        Row({ space: 8 }) {
          if (a.status === '待处理') {
            Button('家属确认').fontSize(12).height(32).backgroundColor('#3B82F6')
              .onClick(() => this.confirmAlert(a))
            Button('超时升级').fontSize(12).height(32).backgroundColor('#F59E0B')
              .onClick(() => this.escalateAlert(a))
          } else if (a.status === '家属已确认' || a.status === '已升级') {
            Button('开始处理').fontSize(12).height(32).backgroundColor('#2BB3A3')
              .onClick(() => this.handleAlert(a))
          } else if (a.status === '处理中') {
            Button('关闭预警').fontSize(12).height(32).backgroundColor('#2BB3A3')
              .onClick(() => this.handleAlert(a))
          }
        }.width('100%')
      }
    }
    .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
    .border({ width: 1, color: a.level === AlertLevel.EMERGENCY ? '#FDE2E2' : '#E8EEF5' })
  }

  // ============ 养老服务页 ============
  @Builder
  private serviceView() {
    Column({ space: 12 }) {
      Text('养老服务').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#173B63').width('100%')
      Text('助浴、送餐、陪诊、康复训练等服务预约,订单与账单分别管理。')
        .fontSize(12).fontColor('#64748B').width('100%')

      Text('服务目录').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.services, (item: ServiceItem) => {
        Column({ space: 8 }) {
          Row() {
            Text(item.name).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#173B63')
            Blank()
            Text('¥' + item.price).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#2674C8')
          }.width('100%')
          Text(item.description).fontSize(12).fontColor('#64748B').width('100%')
          Row() {
            Text(item.category).fontSize(11).fontColor('#2BB3A3')
              .backgroundColor('#E8F7F4').padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
            Text(item.duration).fontSize(11).fontColor('#94A3B8')
            Blank()
            Button('预约服务').fontSize(13).height(34).backgroundColor('#2BB3A3')
              .onClick(() => this.book(item))
          }.width('100%')
        }
        .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
      }, (item: ServiceItem) => '' + item.itemId)

      Text('我的服务订单').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.orders, (o: ServiceOrder) => {
        Column({ space: 6 }) {
          Row() {
            Text(o.itemName).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#173B63')
            Blank()
            Text(o.status).fontSize(12).fontColor('#2BB3A3')
          }.width('100%')
          Text('订单号:' + o.orderId + ' · 金额:¥' + o.amount).fontSize(11).fontColor('#64748B').width('100%')
          Text('服务人员:' + o.staffName + ' · 时间:' + o.scheduledTime).fontSize(11).fontColor('#64748B').width('100%')
          if (this.isAdmin() && o.status !== '已完成' && o.status !== '已取消') {
            Row({ space: 8 }) {
              if (o.status === OrderStatus.PENDING_SCHEDULE) {
                Button('确认排班').fontSize(12).height(32).backgroundColor('#2BB3A3')
                  .onClick(() => this.updateOrder(o, OrderStatus.SCHEDULED))
              } else if (o.status === OrderStatus.SCHEDULED) {
                Button('开始服务').fontSize(12).height(32).backgroundColor('#2BB3A3')
                  .onClick(() => this.updateOrder(o, OrderStatus.IN_SERVICE))
              } else if (o.status === OrderStatus.IN_SERVICE) {
                Button('完成服务').fontSize(12).height(32).backgroundColor('#2BB3A3')
                  .onClick(() => this.updateOrder(o, OrderStatus.COMPLETED))
              }
            }.width('100%')
          }
        }
        .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
      }, (o: ServiceOrder) => '' + o.orderId)

      Text('账单').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.bills, (b: CareBill) => {
        Row({ space: 10 }) {
          Column({ space: 3 }) {
            Text(b.title).fontSize(13).fontColor('#334155')
            Text('¥' + b.amount + ' · ' + b.createdAt).fontSize(11).fontColor('#94A3B8')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text(b.payStatus).fontSize(12).fontColor('#E08B3C')
          if (b.payStatus === '待支付') {
            Button('模拟支付').fontSize(12).height(32).backgroundColor('#2674C8')
              .onClick(() => this.pay(b))
          }
        }
        .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
      }, (b: CareBill) => '' + b.billId)
    }
    .width('100%')
  }

  // ============ 用药管理页 ============
  @Builder
  private medicineView() {
    Column({ space: 12 }) {
      Text('用药管理').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#173B63').width('100%')
      Text('药品信息、用药计划与服药打卡提醒。')
        .fontSize(12).fontColor('#64748B').width('100%')

      Text('用药计划').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.plans, (p: MedicationPlan) => {
        Row({ space: 10 }) {
          Column({ space: 5 }) {
            Text(p.medicineName).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#173B63')
            Text('剂量:' + p.dosage + ' · ' + p.frequency + ' · 提醒:' + p.reminder)
              .fontSize(11).fontColor('#64748B')
            Text('状态:' + p.status + (p.takenToday ? ' · 今日已打卡' : ' · 今日待服药'))
              .fontSize(11).fontColor(p.takenToday ? '#2BB3A3' : '#E08B3C')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          if (!p.takenToday && p.status === PlanStatus.ACTIVE) {
            Button('服药打卡').fontSize(12).height(32).backgroundColor('#2BB3A3')
              .onClick(() => this.take(p))
          } else {
            Text('✓').fontSize(22).fontColor('#2BB3A3')
          }
        }
        .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
      }, (p: MedicationPlan) => '' + p.planId)

      Text('药品字典').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.medicines, (m: Medicine) => {
        Row() {
          Column({ space: 3 }) {
            Text(m.name).fontSize(13).fontColor('#334155')
            Text(m.specification + ' · 库存:' + m.stock + m.unit).fontSize(11).fontColor('#94A3B8')
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text(m.stock < 20 ? '库存偏低' : '库存充足').fontSize(11)
            .fontColor(m.stock < 20 ? '#E5484D' : '#2BB3A3')
        }
        .width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(12)
      }, (m: Medicine) => '' + m.medId)
    }
    .width('100%')
  }

  // ============ 管理中心页 ============
  @Builder
  private manageView() {
    Column({ space: 12 }) {
      Text('管理中心').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#173B63').width('100%')
      if (!this.isAdmin()) {
        Text('当前为' + this.role + '模式,部分管理功能仅管理员可用(请使用 admin 账号登录)。')
          .fontSize(12).fontColor('#E08B3C').width('100%')
          .padding(10).backgroundColor('#FFF5EC').borderRadius(10)
      }

      // 统计分析概览
      Row({ space: 8 }) {
        this.statCard('老人档案', '' + this.service.getRepository().data.elders.length)
        this.statCard('预警记录', '' + this.service.getRepository().data.alerts.length)
        this.statCard('设备', '' + this.service.getRepository().data.devices.length)
      }.width('100%')
      Row({ space: 8 }) {
        this.statCard('服务订单', '' + this.service.getRepository().data.orders.length)
        this.statCard('账单', '' + this.service.getRepository().data.bills.length)
        this.statCard('操作日志', '' + this.service.getRepository().data.logs.length)
      }.width('100%')

      // 老人档案(个人资料、病史、家属绑定、紧急联系人)
      Text('老人档案').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.elders, (e: Elder) => {
        Column({ space: 6 }) {
          Row() {
            Text(e.name + ' · ' + e.gender + ' · ' + e.age + '岁').fontSize(14)
              .fontWeight(FontWeight.Medium).fontColor('#173B63')
            Blank()
            Text(e.status).fontSize(11).fontColor('#2BB3A3')
          }.width('100%')
          Text('病史:' + e.medicalHistory).fontSize(11).fontColor('#64748B').width('100%')
          Text('住址:' + e.address).fontSize(11).fontColor('#64748B').width('100%')
          Text('紧急联系人:' + e.emergencyContact + ' ' + e.emergencyPhone)
            .fontSize(11).fontColor('#64748B').width('100%')
          Text('身份证:' + this.maskId(e.idCard) + ' · 电话:' + this.maskPhone(e.phone))
            .fontSize(11).fontColor('#94A3B8').width('100%')
        }
        .width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(14)
      }, (e: Elder) => '' + e.elderId)

      // 设备管理(设备绑定)
      Text('设备管理').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.devices, (d: Device) => {
        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text(d.deviceType + ' · ' + d.deviceCode).fontSize(13).fontColor('#334155')
            Text('状态:' + d.status + ' · 最后在线:' + d.lastSeen).fontSize(11).fontColor('#94A3B8')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Button(d.status === '在线' ? '断开' : '连接').fontSize(12).height(32)
            .backgroundColor(d.status === '在线' ? '#94A3B8' : '#2BB3A3')
            .onClick(() => this.toggleDevice(d))
        }
        .width('100%').padding(12).backgroundColor('#FFFFFF').borderRadius(12)
      }, (d: Device) => '' + d.deviceId)

      // 员工管理
      Text('员工管理').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.staff, (s: Staff) => {
        Row() {
          Text(s.name).fontSize(13).fontColor('#334155')
          Blank()
          Text(s.role + ' · ' + s.status).fontSize(11).fontColor('#94A3B8')
        }
        .width('100%').padding(10).backgroundColor('#FFFFFF').borderRadius(10)
      }, (s: Staff) => '' + s.staffId)

      // 操作日志
      Text('操作日志').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#173B63').width('100%')
      ForEach(this.service.getRepository().data.logs.slice(0, 6), (l: OperationLog) => {
        Row() {
          Text(l.action).fontSize(12).fontColor('#334155')
          Blank()
          Text(l.operator + ' · ' + l.createdAt).fontSize(10).fontColor('#94A3B8')
        }
        .width('100%').padding(10).backgroundColor('#FFFFFF').borderRadius(10)
      }, (l: OperationLog) => '' + l.logId)
    }
    .width('100%')
  }

  @Builder
  private statCard(label: string, value: string) {
    Column({ space: 4 }) {
      Text(value).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#2BB3A3')
      Text(label).fontSize(11).fontColor('#64748B')
    }
    .width('33%').padding(12).backgroundColor('#FFFFFF').borderRadius(12)
    .alignItems(HorizontalAlign.Center)
  }

  // 敏感信息脱敏(需求说明书:手机号中间4位隐藏)。
  private maskPhone(phone: string): string {
    if (phone.length === 11) {
      return phone.substring(0, 3) + '****' + phone.substring(7);
    }
    return phone;
  }

  private maskId(id: string): string {
    if (id.length >= 18) {
      return id.substring(0, 6) + '********' + id.substring(14);
    }
    return id;
  }
}
