/**
 * 题目生成：小屋有 A、B 两扇门。
 * 每个时刻，每扇门各自处于「进人 / 出人 / 不动」三种状态之一，
 * 同一扇门同一时刻只能有一个方向（不会出现 A 进 A 出）。
 */

export enum DoorAction {
  None = 0,
  In = 1,
  Out = 2
}

export enum Stage {
  /** 第 1 阶段：每次只有一扇门在动 */
  SingleDoor = 1,
  /** 第 2 阶段：两扇门同时动，方向相同（都进或都出） */
  SameDirection = 2,
  /** 第 3 阶段：两扇门随意组合（8 种情况都可能出现） */
  Mixed = 3
}

export class DoorMove {
  action: DoorAction;
  count: number;

  constructor(action: DoorAction, count: number) {
    this.action = action;
    this.count = action === DoorAction.None ? 0 : count;
  }

  /** 这扇门对屋内人数的影响 */
  delta(): number {
    if (this.action === DoorAction.In) {
      return this.count;
    }
    if (this.action === DoorAction.Out) {
      return -this.count;
    }
    return 0;
  }

  outCount(): number {
    return this.action === DoorAction.Out ? this.count : 0;
  }
}

export class GameEvent {
  a: DoorMove;
  b: DoorMove;

  constructor(a: DoorMove, b: DoorMove) {
    this.a = a;
    this.b = b;
  }

  delta(): number {
    return this.a.delta() + this.b.delta();
  }

  /** 这一时刻走动的最多人数（决定动画时长） */
  maxCount(): number {
    return Math.max(this.a.count, this.b.count);
  }
}

export class RoundConfig {
  stage: Stage;
  /** 事件（时刻）数量 */
  steps: number;
  /** 每扇门每次最多进出几人 */
  maxPerDoor: number;
  initialMin: number;
  initialMax: number;
  /** 屋里最多容纳几人（保证答案不超纲） */
  maxPeople: number;

  constructor(stage: Stage, steps: number, maxPerDoor: number, initialMin: number, initialMax: number,
    maxPeople: number) {
    this.stage = stage;
    this.steps = steps;
    this.maxPerDoor = maxPerDoor;
    this.initialMin = initialMin;
    this.initialMax = initialMax;
    this.maxPeople = maxPeople;
  }
}

export class Round {
  initial: number;
  events: GameEvent[];
  /** countsAfter[i] = 第 i 个事件结束后屋里的人数 */
  countsAfter: number[];

  constructor(initial: number, events: GameEvent[]) {
    this.initial = initial;
    this.events = events;
    this.countsAfter = [];
    let c = initial;
    for (const e of events) {
      c += e.delta();
      this.countsAfter.push(c);
    }
  }

  answer(): number {
    return this.countsAfter.length > 0 ? this.countsAfter[this.countsAfter.length - 1] : this.initial;
  }

  countBefore(index: number): number {
    return index === 0 ? this.initial : this.countsAfter[index - 1];
  }

  /** 例如 "3  +2  −1  +1 = 5"，用于答完题后讲解 */
  formula(): string {
    let s = `${this.initial}`;
    for (const e of this.events) {
      s += ' ' + EventText.eventText(e);
    }
    return s + ` = ${this.answer()}`;
  }
}

export class EventText {
  static moveText(m: DoorMove): string {
    if (m.action === DoorAction.In) {
      return `+${m.count}`;
    }
    if (m.action === DoorAction.Out) {
      return `−${m.count}`;
    }
    return '';
  }

  static eventText(e: GameEvent): string {
    const a = EventText.moveText(e.a);
    const b = EventText.moveText(e.b);
    if (a.length > 0 && b.length > 0) {
      return `(${a} ${b})`;
    }
    return a.length > 0 ? a : b;
  }
}

class ActionPair {
  a: DoorAction;
  b: DoorAction;
  weight: number;

  constructor(a: DoorAction, b: DoorAction, weight: number) {
    this.a = a;
    this.b = b;
    this.weight = weight;
  }
}

export class RoundGenerator {
  static randInt(min: number, max: number): number {
    return min + Math.floor(Math.random() * (max - min + 1));
  }

  static candidates(stage: Stage): ActionPair[] {
    const I = DoorAction.In;
    const O = DoorAction.Out;
    const N = DoorAction.None;
    if (stage === Stage.SingleDoor) {
      return [new ActionPair(I, N, 1), new ActionPair(O, N, 1), new ActionPair(N, I, 1), new ActionPair(N, O, 1)];
    }
    if (stage === Stage.SameDirection) {
      return [new ActionPair(I, I, 1), new ActionPair(O, O, 1)];
    }
    // 混合阶段：一进一出最考验人，权重调高
    return [
      new ActionPair(I, O, 3), new ActionPair(O, I, 3),
      new ActionPair(I, I, 2), new ActionPair(O, O, 2),
      new ActionPair(I, N, 1), new ActionPair(O, N, 1), new ActionPair(N, I, 1), new ActionPair(N, O, 1)
    ];
  }

  static pick(list: ActionPair[]): ActionPair {
    let total = 0;
    for (const p of list) {
      total += p.weight;
    }
    let r = Math.random() * total;
    for (const p of list) {
      r -= p.weight;
      if (r < 0) {
        return p;
      }
    }
    return list[list.length - 1];
  }

  /** 合法性：出去的人不能比屋里现有的多，结果不能超过上限 */
  static isValid(current: number, e: GameEvent, maxPeople: number): boolean {
    const outs = e.a.outCount() + e.b.outCount();
    if (outs > current) {
      return false;
    }
    const next = current + e.delta();
    return next >= 0 && next <= maxPeople;
  }

  static generate(cfg: RoundConfig): Round {
    const list = RoundGenerator.candidates(cfg.stage);
    const initial = RoundGenerator.randInt(cfg.initialMin, cfg.initialMax);
    const events: GameEvent[] = [];
    let current = initial;
    for (let i = 0; i < cfg.steps; i++) {
      let chosen: GameEvent | null = null;
      for (let attempt = 0; attempt < 60 && chosen === null; attempt++) {
        const p = RoundGenerator.pick(list);
        const e = new GameEvent(
          new DoorMove(p.a, RoundGenerator.randInt(1, cfg.maxPerDoor)),
          new DoorMove(p.b, RoundGenerator.randInt(1, cfg.maxPerDoor)));
        if (RoundGenerator.isValid(current, e, cfg.maxPeople)) {
          chosen = e;
        }
      }
      if (chosen === null) {
        // 兜底：保证题目一定能生成
        chosen = current > 0 ?
          new GameEvent(new DoorMove(DoorAction.Out, 1), new DoorMove(DoorAction.None, 0)) :
          new GameEvent(new DoorMove(DoorAction.None, 0), new DoorMove(DoorAction.In, 1));
      }
      events.push(chosen);
      current += chosen.delta();
    }
    return new Round(initial, events);
  }

  /** 根据阶段和当前是第几题，给出难度配置（越往后步数越多） */
  static configFor(stage: Stage, roundIndex: number): RoundConfig {
    const extra = Math.floor(roundIndex / 2);
    if (stage === Stage.SingleDoor) {
      return new RoundConfig(stage, 3 + extra, 3, 1, 5, 15);
    }
    if (stage === Stage.SameDirection) {
      return new RoundConfig(stage, 3 + extra, 2, 2, 6, 15);
    }
    return new RoundConfig(stage, 4 + extra, 3, 2, 6, 15);
  }
}
