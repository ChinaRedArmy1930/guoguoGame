import { DoorAction, DoorMove, GameEvent, Round, EventText } from './RoundGenerator';

/** 速度档位 */
export enum Speed {
  Slow = 0,
  Normal = 1,
  Fast = 2
}

/**
 * 时间轴：把一道题展开成动画时间表（单位毫秒）。
 * 开场：先展示屋里原有的人 → 房子从天上落下盖住他们 → 依次播放每个时刻的进出。
 */
export class Timeline {
  readonly showMs: number = 1600;
  readonly dropMs: number = 700;
  readonly settleMs: number = 500;
  walkMs: number;
  staggerMs: number;
  gapMs: number;
  eventStarts: number[] = [];
  eventEnds: number[] = [];
  totalMs: number = 0;

  constructor(round: Round, speed: Speed) {
    if (speed === Speed.Slow) {
      this.walkMs = 2300;
      this.staggerMs = 520;
      this.gapMs = 700;
    } else if (speed === Speed.Normal) {
      this.walkMs = 1750;
      this.staggerMs = 400;
      this.gapMs = 450;
    } else {
      this.walkMs = 1250;
      this.staggerMs = 280;
      this.gapMs = 250;
    }
    let t = this.introMs();
    for (const e of round.events) {
      this.eventStarts.push(t);
      const end = t + this.walkMs + (e.maxCount() - 1) * this.staggerMs;
      this.eventEnds.push(end);
      t = end + this.gapMs;
    }
    this.totalMs = t + 400;
  }

  introMs(): number {
    return this.showMs + this.dropMs + this.settleMs;
  }
}

const PALETTE: string[] = ['#FF6B6B', '#4D96FF', '#6BCB77', '#FFB703', '#B983FF', '#FF8FAB', '#00B4D8', '#F77F00'];

class Layout {
  w: number;
  h: number;
  groundY: number;
  houseW: number;
  houseH: number;
  houseLeft: number;
  houseRight: number;
  person: number;
  doorW: number;
  doorH: number;

  constructor(w: number, h: number) {
    this.w = w;
    this.h = h;
    this.groundY = h * 0.82;
    this.houseW = w * 0.46;
    this.houseH = h * 0.40;
    this.houseLeft = (w - this.houseW) / 2;
    this.houseRight = this.houseLeft + this.houseW;
    this.person = Math.min(h * 0.22, w * 0.13);
    this.doorW = this.person * 0.75;
    this.doorH = this.person * 1.15;
  }
}

/**
 * 场景绘制：完全由时间 t 决定画面（无内部状态），所以「回放」只需要从 0 再画一遍。
 * 小人先画、房子后画，进了门的小人自然被房子挡住。
 */
export class StageRenderer {
  private round: Round;
  private timeline: Timeline;

  constructor(round: Round, timeline: Timeline) {
    this.round = round;
    this.timeline = timeline;
  }

  /**
   * @param showCounter 回放讲解模式：在上方显示每一步的算式
   * @param askQuestion 动画结束后在房子上方显示问号
   */
  draw(ctx: CanvasRenderingContext2D, w: number, h: number, t: number, showCounter: boolean,
    askQuestion: boolean): void {
    const L = new Layout(w, h);
    this.drawBackground(ctx, L);

    const tl = this.timeline;
    // 开场：原有的人站成一排
    const dropStart = tl.showMs;
    const dropEnd = tl.showMs + tl.dropMs;
    if (t < dropEnd + 50) {
      this.drawInitialPeople(ctx, L, t);
    }

    // 每个时刻的进出
    const activeA: boolean[] = [false];
    const activeB: boolean[] = [false];
    for (let i = 0; i < this.round.events.length; i++) {
      const start = tl.eventStarts[i];
      const end = tl.eventEnds[i];
      if (t < start || t > end) {
        continue;
      }
      const e = this.round.events[i];
      if (this.drawDoorWalkers(ctx, L, e.a, true, t - start, i)) {
        activeA[0] = true;
      }
      if (this.drawDoorWalkers(ctx, L, e.b, false, t - start, i)) {
        activeB[0] = true;
      }
    }

    // 房子（开场时从天上落下）
    let houseOffset = 0;
    if (t < dropStart) {
      houseOffset = -(L.groundY + 20);
    } else if (t < dropEnd) {
      const p = (t - dropStart) / tl.dropMs;
      const eased = p * p; // 加速下落
      houseOffset = -(L.groundY + 20) * (1 - eased);
    }
    this.drawHouse(ctx, L, houseOffset, activeA[0], activeB[0]);

    if (t >= dropEnd && t < dropEnd + 260) {
      // 落地的灰尘
      const p = (t - dropEnd) / 260;
      ctx.globalAlpha = 1 - p;
      ctx.fillStyle = '#C8B89A';
      for (let k = 0; k < 6; k++) {
        const side = k < 3 ? -1 : 1;
        const x = (side < 0 ? L.houseLeft : L.houseRight) + side * (8 + p * 30 + (k % 3) * 10);
        ctx.beginPath();
        ctx.arc(x, L.groundY - 6 - (k % 3) * 6, 6 * (1 - p) + 2, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.globalAlpha = 1;
    }

    if (t < dropStart) {
      this.drawBubble(ctx, L, `屋里有 ${this.round.initial} 个人`);
    } else if (showCounter) {
      this.drawBubble(ctx, L, this.counterText(t));
    } else if (askQuestion && t >= tl.totalMs - 400) {
      this.drawBubble(ctx, L, '屋里现在有几个人？');
    }
  }

  private counterText(t: number): string {
    const tl = this.timeline;
    const r = this.round;
    if (t < tl.introMs()) {
      return `开始有 ${r.initial} 人`;
    }
    for (let i = r.events.length - 1; i >= 0; i--) {
      if (t >= tl.eventStarts[i]) {
        const before = r.countBefore(i);
        const ev: GameEvent = r.events[i];
        if (t <= tl.eventEnds[i]) {
          return `${before}  ${EventText.eventText(ev)}`;
        }
        return `${before}  ${EventText.eventText(ev)}  =  ${r.countsAfter[i]}`;
      }
    }
    return `开始有 ${r.initial} 人`;
  }

  private drawBackground(ctx: CanvasRenderingContext2D, L: Layout): void {
    const sky = ctx.createLinearGradient(0, 0, 0, L.groundY);
    sky.addColorStop(0, '#9ED8FF');
    sky.addColorStop(1, '#E8F7FF');
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, L.w, L.groundY);
    // 太阳
    ctx.fillStyle = '#FFD166';
    ctx.beginPath();
    ctx.arc(L.w * 0.88, L.h * 0.12, L.h * 0.06, 0, Math.PI * 2);
    ctx.fill();
    // 云
    ctx.fillStyle = '#FFFFFF';
    this.cloud(ctx, L.w * 0.15, L.h * 0.14, L.h * 0.035);
    this.cloud(ctx, L.w * 0.62, L.h * 0.08, L.h * 0.028);
    // 草地
    ctx.fillStyle = '#8BD17C';
    ctx.fillRect(0, L.groundY, L.w, L.h - L.groundY);
    ctx.fillStyle = '#76BE67';
    ctx.fillRect(0, L.groundY, L.w, 4);
  }

  private cloud(ctx: CanvasRenderingContext2D, x: number, y: number, r: number): void {
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.arc(x + r * 1.1, y - r * 0.4, r * 1.2, 0, Math.PI * 2);
    ctx.arc(x + r * 2.2, y, r, 0, Math.PI * 2);
    ctx.fill();
  }

  private drawInitialPeople(ctx: CanvasRenderingContext2D, L: Layout, t: number): void {
    const n = this.round.initial;
    if (n <= 0) {
      return;
    }
    const spacing = Math.min(L.person * 0.7, L.houseW * 0.92 / n);
    const startX = L.w / 2 - spacing * (n - 1) / 2;
    for (let i = 0; i < n; i++) {
      const bob = Math.sin(t / 180 + i) * 1.5;
      this.drawPerson(ctx, startX + i * spacing, L.groundY + bob, L.person * 0.92, PALETTE[(i * 3) % PALETTE.length],
        0, 0);
    }
  }

  /**
   * 画某扇门正在进出的小人。
   * A 门在左边：进 = 从屏幕左边走向门；出 = 从门里走向屏幕左边。B 门镜像。
   * @returns 这扇门当前是否有人在走
   */
  private drawDoorWalkers(ctx: CanvasRenderingContext2D, L: Layout, m: DoorMove, isA: boolean, dt: number,
    eventIndex: number): boolean {
    if (m.action === DoorAction.None) {
      return false;
    }
    const tl = this.timeline;
    const outside = isA ? -L.person : L.w + L.person;
    // 门内一点点（被房子挡住的位置）
    const inside = isA ? L.houseLeft + L.doorW * 1.2 : L.houseRight - L.doorW * 1.2;
    let any = false;
    for (let j = 0; j < m.count; j++) {
      const p = (dt - j * tl.staggerMs) / tl.walkMs;
      if (p < 0 || p > 1) {
        continue;
      }
      any = true;
      const from = m.action === DoorAction.In ? outside : inside;
      const to = m.action === DoorAction.In ? inside : outside;
      const x = from + (to - from) * p;
      const facing = to > from ? 1 : -1;
      const color = PALETTE[(eventIndex * 5 + j * 3 + (isA ? 0 : 1)) % PALETTE.length];
      this.drawPerson(ctx, x, L.groundY, L.person, color, dt / 90 + j, facing);
    }
    return any;
  }

  /** 一个圆滚滚的小人：脚踩在 (x, groundY) */
  private drawPerson(ctx: CanvasRenderingContext2D, x: number, groundY: number, size: number, color: string,
    walkPhase: number, facing: number): void {
    const legLen = size * 0.22;
    const bodyW = size * 0.46;
    const bodyH = size * 0.42;
    const headR = size * 0.2;
    const hip = groundY - legLen;
    const swing = facing === 0 ? 0 : Math.sin(walkPhase) * size * 0.1;
    const bounce = facing === 0 ? 0 : Math.abs(Math.cos(walkPhase)) * size * 0.03;

    // 腿
    ctx.strokeStyle = '#3D3D3D';
    ctx.lineWidth = Math.max(2, size * 0.07);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(x - bodyW * 0.2, hip - bounce);
    ctx.lineTo(x - bodyW * 0.2 + swing, groundY);
    ctx.moveTo(x + bodyW * 0.2, hip - bounce);
    ctx.lineTo(x + bodyW * 0.2 - swing, groundY);
    ctx.stroke();

    // 身体
    const top = hip - bodyH - bounce;
    ctx.fillStyle = color;
    this.roundRect(ctx, x - bodyW / 2, top, bodyW, bodyH, bodyW * 0.35);
    ctx.fill();

    // 头
    const hy = top - headR * 0.85;
    ctx.fillStyle = '#FFE0BD';
    ctx.beginPath();
    ctx.arc(x, hy, headR, 0, Math.PI * 2);
    ctx.fill();
    // 头发
    ctx.fillStyle = '#5A3E2B';
    ctx.beginPath();
    ctx.arc(x, hy, headR, Math.PI * 1.05, Math.PI * 1.95);
    ctx.fill();
    // 眼睛（朝走路方向看）
    ctx.fillStyle = '#222222';
    const ex = facing * headR * 0.25;
    ctx.beginPath();
    ctx.arc(x - headR * 0.35 + ex, hy + headR * 0.1, headR * 0.12, 0, Math.PI * 2);
    ctx.arc(x + headR * 0.35 + ex, hy + headR * 0.1, headR * 0.12, 0, Math.PI * 2);
    ctx.fill();
  }

  private drawHouse(ctx: CanvasRenderingContext2D, L: Layout, offsetY: number, activeA: boolean,
    activeB: boolean): void {
    const bottom = L.groundY + offsetY;
    const top = bottom - L.houseH;
    // 烟囱
    ctx.fillStyle = '#9C6644';
    ctx.fillRect(L.houseRight - L.houseW * 0.24, top - L.houseH * 0.42, L.houseW * 0.11, L.houseH * 0.3);
    // 墙
    ctx.fillStyle = '#FFE8C2';
    ctx.fillRect(L.houseLeft, top, L.houseW, L.houseH);
    ctx.strokeStyle = '#D9A86C';
    ctx.lineWidth = 3;
    ctx.strokeRect(L.houseLeft, top, L.houseW, L.houseH);
    // 屋顶
    ctx.fillStyle = '#E76F51';
    ctx.beginPath();
    ctx.moveTo(L.houseLeft - L.houseW * 0.08, top + 2);
    ctx.lineTo(L.w / 2, top - L.houseH * 0.45);
    ctx.lineTo(L.houseRight + L.houseW * 0.08, top + 2);
    ctx.closePath();
    ctx.fill();
    // 窗户
    const winS = L.houseW * 0.2;
    ctx.fillStyle = '#BDE0FE';
    ctx.fillRect(L.w / 2 - winS / 2, top + L.houseH * 0.2, winS, winS);
    ctx.strokeStyle = '#D9A86C';
    ctx.lineWidth = 3;
    ctx.strokeRect(L.w / 2 - winS / 2, top + L.houseH * 0.2, winS, winS);
    ctx.beginPath();
    ctx.moveTo(L.w / 2, top + L.houseH * 0.2);
    ctx.lineTo(L.w / 2, top + L.houseH * 0.2 + winS);
    ctx.moveTo(L.w / 2 - winS / 2, top + L.houseH * 0.2 + winS / 2);
    ctx.lineTo(L.w / 2 + winS / 2, top + L.houseH * 0.2 + winS / 2);
    ctx.stroke();
    // 两扇门：A 在左，B 在右
    this.drawDoor(ctx, L, L.houseLeft + 4, bottom, 'A', '#EF476F', activeA);
    this.drawDoor(ctx, L, L.houseRight - 4 - L.doorW, bottom, 'B', '#118AB2', activeB);
  }

  private drawDoor(ctx: CanvasRenderingContext2D, L: Layout, x: number, bottom: number, label: string, color: string,
    active: boolean): void {
    const top = bottom - L.doorH;
    ctx.fillStyle = active ? '#FFE066' : '#7F5539';
    this.roundRect(ctx, x, top, L.doorW, L.doorH, L.doorW * 0.45);
    ctx.fill();
    ctx.strokeStyle = color;
    ctx.lineWidth = 3;
    this.roundRect(ctx, x, top, L.doorW, L.doorH, L.doorW * 0.45);
    ctx.stroke();
    // 门牌
    const r = L.doorW * 0.28;
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.arc(x + L.doorW / 2, top - r - 4, r, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#FFFFFF';
    ctx.font = `bold ${Math.round(r * 1.3)}px sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(label, x + L.doorW / 2, top - r - 4);
  }

  private drawBubble(ctx: CanvasRenderingContext2D, L: Layout, text: string): void {
    const fontSize = Math.round(Math.min(L.h * 0.075, L.w * 0.06));
    ctx.font = `bold ${fontSize}px sans-serif`;
    const tw = ctx.measureText(text).width;
    const bw = tw + fontSize * 1.4;
    const bh = fontSize * 1.8;
    const bx = (L.w - bw) / 2;
    const by = L.h * 0.04;
    ctx.fillStyle = 'rgba(255,255,255,0.92)';
    this.roundRect(ctx, bx, by, bw, bh, bh / 2);
    ctx.fill();
    ctx.fillStyle = '#33415C';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(text, L.w / 2, by + bh / 2);
  }

  private roundRect(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, r: number): void {
    const rr = Math.min(r, w / 2, h / 2);
    ctx.beginPath();
    ctx.moveTo(x + rr, y);
    ctx.lineTo(x + w - rr, y);
    ctx.arcTo(x + w, y, x + w, y + rr, rr);
    ctx.lineTo(x + w, y + h - rr);
    ctx.arcTo(x + w, y + h, x + w - rr, y + h, rr);
    ctx.lineTo(x + rr, y + h);
    ctx.arcTo(x, y + h, x, y + h - rr, rr);
    ctx.lineTo(x, y + rr);
    ctx.arcTo(x, y, x + rr, y, rr);
    ctx.closePath();
  }
}
