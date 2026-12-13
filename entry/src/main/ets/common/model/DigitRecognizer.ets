/**
 * 端侧手写数字识别（不联网）。
 *
 * 流程：笔画 → 按横向位置切分成单个数字 → 每个数字栅格化成 28x28（MNIST 风格）
 *       → 小型全连接网络（784-128-10）分类 → 拼成最多两位数。
 *
 * 模型权重由 tools/train_digit_model.py 训练导出，放在 rawfile/digit_model.bin。
 */

export class Point {
  x: number;
  y: number;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

export class Stroke {
  points: Point[] = [];
}

class Box {
  minX: number = Number.MAX_VALUE;
  minY: number = Number.MAX_VALUE;
  maxX: number = -Number.MAX_VALUE;
  maxY: number = -Number.MAX_VALUE;

  addStroke(s: Stroke): void {
    for (const p of s.points) {
      this.minX = Math.min(this.minX, p.x);
      this.minY = Math.min(this.minY, p.y);
      this.maxX = Math.max(this.maxX, p.x);
      this.maxY = Math.max(this.maxY, p.y);
    }
  }

  width(): number {
    return this.maxX - this.minX;
  }

  height(): number {
    return this.maxY - this.minY;
  }

  centerX(): number {
    return (this.minX + this.maxX) / 2;
  }
}

export class DigitResult {
  digit: number;
  confidence: number;

  constructor(digit: number, confidence: number) {
    this.digit = digit;
    this.confidence = confidence;
  }
}

export class RecognitionResult {
  /** 识别出的每一位数字（从左到右） */
  digits: DigitResult[] = [];
  /** 写了超过两位数等无效情况 */
  tooMany: boolean = false;

  text(): string {
    let s = '';
    for (const d of this.digits) {
      s += `${d.digit}`;
    }
    return s;
  }

  value(): number {
    return this.digits.length === 0 ? -1 : parseInt(this.text());
  }

  minConfidence(): number {
    let m = 1;
    for (const d of this.digits) {
      m = Math.min(m, d.confidence);
    }
    return m;
  }
}

const INPUT = 784;
const HIDDEN = 128;
const OUTPUT = 10;
const SIZE = 28;
/** MNIST：数字缩放到 20x20 的框内，再按质心放到 28x28 中心 */
const BOX = 20;
const STROKE_RADIUS = 1.0;
const STROKE_FALLOFF = 1.0;
const MAX_DIGITS = 2;

const MIN_DIGIT_SPAN = 12;

export class DigitRecognizer {
  private w1: Float32Array;
  private b1: Float32Array;
  private w2: Float32Array;
  private b2: Float32Array;

  constructor(weights: Float32Array) {
    let o = 0;
    this.w1 = weights.subarray(o, o + INPUT * HIDDEN);
    o += INPUT * HIDDEN;
    this.b1 = weights.subarray(o, o + HIDDEN);
    o += HIDDEN;
    this.w2 = weights.subarray(o, o + HIDDEN * OUTPUT);
    o += HIDDEN * OUTPUT;
    this.b2 = weights.subarray(o, o + OUTPUT);
  }

  recognize(strokes: Stroke[]): RecognitionResult {
    const result = new RecognitionResult();
    const nonEmpty: Stroke[] = strokes.filter((s: Stroke) => s.points.length > 0);
    if (nonEmpty.length === 0) {
      return result;
    }
    const groups = DigitRecognizer.segment(nonEmpty).filter((g: Stroke[]) => {
      const b = new Box();
      for (const s of g) {
        b.addStroke(s);
      }
      return Math.max(b.width(), b.height()) >= MIN_DIGIT_SPAN;
    });
    if (groups.length === 0) {
      return result;
    }
    if (groups.length > MAX_DIGITS) {
      result.tooMany = true;
      return result;
    }
    for (const g of groups) {
      const probs = this.classify(DigitRecognizer.rasterize(g));
      let best = 0;
      for (let i = 1; i < OUTPUT; i++) {
        if (probs[i] > probs[best]) {
          best = i;
        }
      }
      result.digits.push(new DigitResult(best, probs[best]));
    }
    return result;
  }

  /** 前向推理，返回 10 个类别的概率 */
  classify(img: Float32Array): number[] {
    const h = new Float32Array(HIDDEN);
    for (let j = 0; j < HIDDEN; j++) {
      h[j] = this.b1[j];
    }
    for (let i = 0; i < INPUT; i++) {
      const v = img[i];
      if (v === 0) {
        continue;
      }
      const row = i * HIDDEN;
      for (let j = 0; j < HIDDEN; j++) {
        h[j] += v * this.w1[row + j];
      }
    }
    const z: number[] = [];
    for (let k = 0; k < OUTPUT; k++) {
      z.push(this.b2[k]);
    }
    for (let j = 0; j < HIDDEN; j++) {
      const hv = h[j] > 0 ? h[j] : 0;
      if (hv === 0) {
        continue;
      }
      const row = j * OUTPUT;
      for (let k = 0; k < OUTPUT; k++) {
        z[k] += hv * this.w2[row + k];
      }
    }
    let max = z[0];
    for (const v of z) {
      max = Math.max(max, v);
    }
    let sum = 0;
    const p: number[] = [];
    for (const v of z) {
      const e = Math.exp(v - max);
      p.push(e);
      sum += e;
    }
    return p.map((v: number) => v / sum);
  }

  /**
   * 按横向位置把笔画分组，每组是一个数字。
   * 两笔横向重叠明显（比如 4、5、7 的多笔写法）就归为同一个数字。
   */
  static segment(strokes: Stroke[]): Stroke[][] {
    const items: Stroke[] = strokes.slice();
    const boxOf = (s: Stroke): Box => {
      const b = new Box();
      b.addStroke(s);
      return b;
    };
    items.sort((a: Stroke, b: Stroke) => boxOf(a).minX - boxOf(b).minX);

    const groups: Stroke[][] = [];
    const boxes: Box[] = [];
    for (const s of items) {
      const sb = boxOf(s);
      let merged = false;
      for (let gi = 0; gi < groups.length && !merged; gi++) {
        const gb = boxes[gi];
        const overlap = Math.min(gb.maxX, sb.maxX) - Math.max(gb.minX, sb.minX);
        const narrow = Math.min(gb.width(), sb.width());
        const centerInside = (sb.centerX() >= gb.minX && sb.centerX() <= gb.maxX) ||
          (gb.centerX() >= sb.minX && gb.centerX() <= sb.maxX);
        if (centerInside || overlap > Math.max(narrow * 0.4, 0)) {
          groups[gi].push(s);
          gb.addStroke(s);
          merged = true;
        }
      }
      if (!merged) {
        groups.push([s]);
        boxes.push(sb);
      }
    }
    // 按从左到右排序
    const order: number[] = [];
    for (let i = 0; i < groups.length; i++) {
      order.push(i);
    }
    order.sort((a: number, b: number) => boxes[a].minX - boxes[b].minX);
    return order.map((i: number) => groups[i]);
  }

  /** 把一个数字的笔画画成 28x28 灰度图（0~1），尽量模仿 MNIST 的样子 */
  static rasterize(strokes: Stroke[]): Float32Array {
    const box = new Box();
    for (const s of strokes) {
      box.addStroke(s);
    }
    const w = box.width();
    const h = box.height();
    const longest = Math.max(w, h);
    const scale = longest > 1e-3 ? BOX / longest : 1;
    // 先放到 28x28 的几何中心
    const ox = (SIZE - w * scale) / 2;
    const oy = (SIZE - h * scale) / 2;
    const img1 = DigitRecognizer.draw(strokes, box, scale, ox, oy);
    // 再按质心微调到中心（MNIST 的做法）
    let sum = 0;
    let sx = 0;
    let sy = 0;
    for (let y = 0; y < SIZE; y++) {
      for (let x = 0; x < SIZE; x++) {
        const v = img1[y * SIZE + x];
        sum += v;
        sx += v * x;
        sy += v * y;
      }
    }
    if (sum <= 0) {
      return img1;
    }
    const dx = 13.5 - sx / sum;
    const dy = 13.5 - sy / sum;
    return DigitRecognizer.draw(strokes, box, scale, ox + dx, oy + dy);
  }

  private static draw(strokes: Stroke[], box: Box, scale: number, ox: number, oy: number): Float32Array {
    const img = new Float32Array(INPUT);
    const reach = STROKE_RADIUS + STROKE_FALLOFF;
    for (const s of strokes) {
      const pts: Point[] = s.points.map((p: Point) =>
        new Point((p.x - box.minX) * scale + ox, (p.y - box.minY) * scale + oy));
      const segCount = Math.max(1, pts.length - 1);
      for (let k = 0; k < segCount; k++) {
        const p0 = pts[k];
        const p1 = pts.length > 1 ? pts[k + 1] : pts[k];
        const x0 = Math.max(0, Math.floor(Math.min(p0.x, p1.x) - reach));
        const x1 = Math.min(SIZE - 1, Math.ceil(Math.max(p0.x, p1.x) + reach));
        const y0 = Math.max(0, Math.floor(Math.min(p0.y, p1.y) - reach));
        const y1 = Math.min(SIZE - 1, Math.ceil(Math.max(p0.y, p1.y) + reach));
        for (let y = y0; y <= y1; y++) {
          for (let x = x0; x <= x1; x++) {
            // 像素中心到线段的距离
            const d = DigitRecognizer.distToSegment(x + 0.5, y + 0.5, p0, p1);
            const v = d <= STROKE_RADIUS ? 1 : Math.max(0, 1 - (d - STROKE_RADIUS) / STROKE_FALLOFF);
            const idx = y * SIZE + x;
            if (v > img[idx]) {
              img[idx] = v;
            }
          }
        }
      }
    }
    return img;
  }

  private static distToSegment(px: number, py: number, a: Point, b: Point): number {
    const vx = b.x - a.x;
    const vy = b.y - a.y;
    const len2 = vx * vx + vy * vy;
    let t = len2 > 0 ? ((px - a.x) * vx + (py - a.y) * vy) / len2 : 0;
    t = Math.max(0, Math.min(1, t));
    const cx = a.x + t * vx - px;
    const cy = a.y + t * vy - py;
    return Math.sqrt(cx * cx + cy * cy);
  }
}
