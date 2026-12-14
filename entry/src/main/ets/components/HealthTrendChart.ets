/**
 * 健康趋势折线图。
 * 写法完全对齐可运行参考项目(LightDiet)中的图表组件:
 * 成员初始化 CanvasRenderingContext2D + onReady 绘制 + @Prop @Watch 触发重绘。
 * 父页面传入数值数组,数组变化即自动重绘,解决切换指标/录入新数据后不刷新的问题。
 */
@Component
export struct HealthTrendChart {
  @Prop @Watch('onChange') values: number[] = [];
  @Prop chartHeight: number = 120;
  @Prop lineColor: string = '#2BB3A3';
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  onChange(): void {
    this.draw();
  }

  private draw(): void {
    const ctx: CanvasRenderingContext2D = this.ctx;
    const w: number = 300;
    const h: number = this.chartHeight;
    ctx.clearRect(0, 0, w, h);
    const count: number = this.values.length;
    if (count === 0) {
      return;
    }
    let min: number = this.values[0];
    let max: number = this.values[0];
    for (let i: number = 0; i < count; i++) {
      if (this.values[i] < min) {
        min = this.values[i];
      }
      if (this.values[i] > max) {
        max = this.values[i];
      }
    }
    if (max - min < 1) {
      min -= 1;
      max += 1;
    }
    const padLeft: number = 20;
    const padRight: number = 10;
    const padTop: number = 20;
    const padBottom: number = 20;
    const slot: number = count > 1 ? (w - padLeft - padRight) / (count - 1) : 0;
    const pointY = (v: number): number => {
      return h - padBottom - ((v - min) / (max - min)) * (h - padTop - padBottom);
    };

    // 网格线
    ctx.strokeStyle = '#E8EEF5';
    ctx.lineWidth = 1;
    for (let g: number = 1; g <= 3; g++) {
      const gy: number = padTop + (h - padTop - padBottom) * (g / 4);
      ctx.beginPath();
      ctx.moveTo(padLeft, gy);
      ctx.lineTo(w - padRight, gy);
      ctx.stroke();
    }

    // 折线
    ctx.strokeStyle = this.lineColor;
    ctx.lineWidth = 2.5;
    ctx.lineJoin = 'round';
    ctx.beginPath();
    for (let i: number = 0; i < count; i++) {
      const px: number = padLeft + slot * i;
      const py: number = pointY(this.values[i]);
      if (i === 0) {
        ctx.moveTo(px, py);
      } else {
        ctx.lineTo(px, py);
      }
    }
    ctx.stroke();

    // 数据点
    ctx.fillStyle = '#FFFFFF';
    ctx.strokeStyle = this.lineColor;
    ctx.lineWidth = 2;
    for (let i: number = 0; i < count; i++) {
      const px: number = padLeft + slot * i;
      const py: number = pointY(this.values[i]);
      ctx.beginPath();
      ctx.arc(px, py, 3, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(this.chartHeight)
      .onReady(() => {
        this.draw();
      })
  }
}
