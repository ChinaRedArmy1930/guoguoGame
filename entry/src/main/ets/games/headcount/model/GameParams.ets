import { Round, RoundGenerator, Stage } from './RoundGenerator';
import { Speed, StageRenderer, Timeline } from './StageRenderer';

/** 首页 → 游戏页 的路由参数 */
export class GameParams {
  stage: Stage;
  speed: Speed;

  constructor(stage: Stage, speed: Speed) {
    this.stage = stage;
    this.speed = speed;
  }
}

/** 一道题需要的全部东西：题目、时间轴、绘制器 */
export class RoundBundle {
  round: Round;
  timeline: Timeline;
  renderer: StageRenderer;

  constructor(stage: Stage, roundIndex: number, speed: Speed) {
    this.round = RoundGenerator.generate(RoundGenerator.configFor(stage, roundIndex));
    this.timeline = new Timeline(this.round, speed);
    this.renderer = new StageRenderer(this.round, this.timeline);
  }
}
