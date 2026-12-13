import { DigitRecognizer, Point, RecognitionResult, Stroke } from '../model/DigitRecognizer';
import { Colors, Sizes } from '../theme/Theme';

/**
 * 手写板：小朋友用手指写数字，停笔一会儿后自动识别。
 * 父组件通过改变 clearSignal 的值来清空画板。
 */
@Component
export struct HandwritingPad {
  recognizer: DigitRecognizer | null = null;
  /** 落笔开始写字时的回调（用于锁定提交按钮，防止交出上一笔的旧结果） */
  onWritingStart: () => void = () => {
  };
  /** 识别完成回调；result.digits 为空表示画板是空的 */
  onResult: (result: RecognitionResult) => void = () => {
  };
  @Prop @Watch('onClearSignal') clearSignal: number = 0;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private strokes: Stroke[] = [];
  private current: Stroke | null = null;
  private timerId: number = -1;
  private readonly idleMs: number = 260;

  aboutToDisappear(): void {
    this.cancelTimer();
  }

  onClearSignal(): void {
    this.cancelTimer();
    this.strokes = [];
    this.current = null;
    this.redraw();
  }

  private cancelTimer(): void {
    if (this.timerId !== -1) {
      clearTimeout(this.timerId);
      this.timerId = -1;
    }
  }

  private scheduleRecognize(): void {
    this.cancelTimer();
    this.timerId = setTimeout(() => {
      this.timerId = -1;
      if (this.recognizer !== null) {
        this.onResult(this.recognizer.recognize(this.strokes));
      }
    }, this.idleMs);
  }

  private redraw(): void {
    const w = this.ctx.width;
    const h = this.ctx.height;
    this.ctx.clearRect(0, 0, w, h);
    // 田字格风格的辅助线，帮助小朋友把字写大写居中
    this.ctx.strokeStyle = '#E3E8F0';
    this.ctx.lineWidth = 1;
    this.ctx.setLineDash([6, 6]);
    this.ctx.beginPath();
    this.ctx.moveTo(w / 2, 8);
    this.ctx.lineTo(w / 2, h - 8);
    this.ctx.moveTo(8, h / 2);
    this.ctx.lineTo(w - 8, h / 2);
    this.ctx.stroke();
    this.ctx.setLineDash([]);

    this.ctx.strokeStyle = Colors.textPrimary;
    this.ctx.lineWidth = 9;
    this.ctx.lineCap = 'round';
    this.ctx.lineJoin = 'round';
    for (const s of this.strokes) {
      this.drawStroke(s);
    }
  }

  private drawStroke(s: Stroke): void {
    if (s.points.length === 0) {
      return;
    }
    this.ctx.beginPath();
    this.ctx.moveTo(s.points[0].x, s.points[0].y);
    if (s.points.length === 1) {
      this.ctx.lineTo(s.points[0].x + 0.1, s.points[0].y + 0.1);
    }
    for (let i = 1; i < s.points.length; i++) {
      this.ctx.lineTo(s.points[i].x, s.points[i].y);
    }
    this.ctx.stroke();
  }

  private handleTouch(event: TouchEvent): void {
    if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      if (this.current !== null && event.changedTouches.length > 0) {
        const up = event.changedTouches[0];
        const pts = this.current.points;
        const last = pts[pts.length - 1];
        if (Math.abs(last.x - up.x) + Math.abs(last.y - up.y) >= 2) {
          pts.push(new Point(up.x, up.y));
        }
      }
      this.current = null;
      this.redraw();
      this.scheduleRecognize();
      return;
    }
    const touch: TouchObject | null = event.touches.length > 0 ? event.touches[0] :
      (event.changedTouches.length > 0 ? event.changedTouches[0] : null);
    if (touch === null) {
      return;
    }
    const x = touch.x;
    const y = touch.y;
    if (event.type === TouchType.Down) {
      this.cancelTimer();
      this.onWritingStart();
      const s = new Stroke();
      s.points.push(new Point(x, y));
      this.strokes.push(s);
      this.current = s;
      this.redraw();
    } else if (event.type === TouchType.Move && this.current !== null) {
      const pts = this.current.points;
      const last = pts[pts.length - 1];
      // 太近的点不记录，减少计算量
      if (Math.abs(last.x - x) + Math.abs(last.y - y) >= 2) {
        pts.push(new Point(x, y));
        // 只增量画最后一段，避免整屏重绘
        this.ctx.beginPath();
        this.ctx.moveTo(last.x, last.y);
        this.ctx.lineTo(x, y);
        this.ctx.stroke();
      }
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .backgroundColor(Colors.surface)
      .borderRadius(Sizes.radiusPanel)
      .border({ width: 2, color: Colors.border })
      .onReady(() => {
        this.redraw();
      })
      .onTouch((event: TouchEvent) => {
        this.handleTouch(event);
      })
  }
}
