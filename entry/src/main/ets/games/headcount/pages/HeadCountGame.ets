import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Stage } from '../model/RoundGenerator';
import { Speed } from '../model/StageRenderer';
import { GameParams, RoundBundle } from '../model/GameParams';
import { DigitRecognizer, RecognitionResult } from '../../../common/model/DigitRecognizer';
import { HandwritingPad } from '../../../common/components/HandwritingPad';
import { AppTopBar } from '../../../common/components/AppTopBar';
import { BigButton } from '../../../common/components/BigButton';
import { Colors, Sizes } from '../../../common/theme/Theme';

enum Phase {
  Ready = 0,
  Playing = 1,
  Answer = 2,
  Result = 3,
  Replay = 4,
  Summary = 5
}

const ROUNDS_PER_SESSION = 5;

@Entry
@Component
struct HeadCountGame {
  @State phase: Phase = Phase.Ready;
  @State roundIndex: number = 0;
  @State score: number = 0;
  @State recognizedText: string = '';
  @State hint: string = '用手指在下面写出答案';
  @State lastCorrect: boolean = false;
  @State lastAnswer: number = -1;
  @State clearSignal: number = 0;
  @State isWriting: boolean = false;

  private stage: Stage = Stage.SingleDoor;
  private speed: Speed = Speed.Normal;
  /** 当前这道题（题目 + 时间轴 + 绘制器） */
  private cur: RoundBundle = new RoundBundle(Stage.SingleDoor, 0, Speed.Normal);
  private recognizer: DigitRecognizer | null = null;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;
  private timerId: number = -1;
  private startTs: number = 0;

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as GameParams | undefined;
    if (params !== undefined) {
      this.stage = params.stage;
      this.speed = params.speed;
    }
    this.loadRecognizer();
    this.newRound();
  }

  aboutToDisappear(): void {
    this.stopLoop();
  }

  private loadRecognizer(): void {
    try {
      const hostCtx = this.getUIContext().getHostContext();
      if (hostCtx === undefined) {
        return;
      }
      const raw: Uint8Array = hostCtx.resourceManager.getRawFileContentSync('digit_model.bin');
      // 拷贝一份，保证 Float32Array 的字节对齐
      const buf: ArrayBuffer = raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.byteLength);
      this.recognizer = new DigitRecognizer(new Float32Array(buf));
    } catch (e) {
      hilog.error(0x0000, 'HeadCount', 'load model failed: %{public}s', (e as BusinessError).message);
    }
  }

  private newRound(): void {
    this.cur = new RoundBundle(this.stage, this.roundIndex, this.speed);
    this.recognizedText = '';
    this.isWriting = false;
    this.lastAnswer = -1;
    this.hint = '用手指在下面写出答案';
    this.phase = Phase.Ready;
    this.drawFrame(0, false, false);
  }

  private startAnimation(replay: boolean): void {
    this.stopLoop();
    this.phase = replay ? Phase.Replay : Phase.Playing;
    this.startTs = Date.now();
    this.timerId = setInterval(() => {
      const t = Date.now() - this.startTs;
      if (t >= this.cur.timeline.totalMs) {
        this.stopLoop();
        this.drawFrame(this.cur.timeline.totalMs, replay, !replay);
        if (replay) {
          this.phase = Phase.Result;
        } else {
          this.clearSignal++;
          this.isWriting = false;
          this.phase = Phase.Answer;
        }
        return;
      }
      this.drawFrame(t, replay, false);
    }, 16);
  }

  private stopLoop(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private drawFrame(t: number, showCounter: boolean, ask: boolean): void {
    if (!this.canvasReady) {
      return;
    }
    const w = this.ctx.width;
    const h = this.ctx.height;
    this.ctx.clearRect(0, 0, w, h);
    this.cur.renderer.draw(this.ctx, w, h, t, showCounter, ask);
  }

  private onRecognized(result: RecognitionResult): void {
    this.isWriting = false;
    if (result.tooMany) {
      this.recognizedText = '';
      this.hint = '最多写两位数哦，擦掉重写吧';
      return;
    }
    if (result.digits.length === 0) {
      this.recognizedText = '';
      this.hint = '用手指在下面写出答案';
      return;
    }
    this.recognizedText = result.text();
    this.hint = result.minConfidence() < 0.6 ? '我不太确定，是这个数吗？' : '是这个数吗？';
  }

  private submit(): void {
    if (this.isWriting || this.recognizedText.length === 0) {
      return;
    }
    this.lastAnswer = parseInt(this.recognizedText);
    this.lastCorrect = this.lastAnswer === this.cur.round.answer();
    if (this.lastCorrect) {
      this.score++;
    }
    this.phase = Phase.Result;
  }

  private next(): void {
    if (this.roundIndex + 1 >= ROUNDS_PER_SESSION) {
      this.phase = Phase.Summary;
      return;
    }
    this.roundIndex++;
    this.newRound();
  }

  private restart(): void {
    this.roundIndex = 0;
    this.score = 0;
    this.newRound();
  }

  @Builder
  ReadyPanel() {
    Column({ space: 16 }) {
      Text('看好两扇门，小人会进进出出')
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.textSecondary)
      Text('记住屋里还剩几个人！')
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.textSecondary)
      Row() {
        BigButton({ text: '开始', color: Colors.primary, onTap: () => this.startAnimation(false) })
          .layoutWeight(1)
      }
      .width('70%')
    }
    .justifyContent(FlexAlign.Center)
    .height('100%')
  }

  @Builder
  AnswerPanel() {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Text(this.hint)
          .fontSize(Sizes.fontBody)
          .fontColor(Colors.textSecondary)
          .layoutWeight(1)
        Text(this.recognizedText.length > 0 ? this.recognizedText : '?')
          .fontSize(40)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.recognizedText.length > 0 ? Colors.primary : Colors.textDisabled)
          .width(90)
          .textAlign(TextAlign.Center)
      }
      .width('100%')

      HandwritingPad({
        recognizer: this.recognizer,
        clearSignal: this.clearSignal,
        onWritingStart: () => {
          this.isWriting = true;
          this.hint = '正在看你写的字…';
        },
        onResult: (r: RecognitionResult) => this.onRecognized(r)
      })
        .layoutWeight(1)
        .width('100%')

      Row({ space: 16 }) {
        BigButton({
          text: '擦掉重写',
          color: Colors.neutral,
          onTap: () => {
            this.clearSignal++;
            this.isWriting = false;
            this.recognizedText = '';
            this.hint = '用手指在下面写出答案';
          }
        })
          .layoutWeight(1)
        BigButton({
          text: '就是它',
          color: Colors.success,
          isEnabled: !this.isWriting && this.recognizedText.length > 0,
          onTap: () => this.submit()
        })
          .layoutWeight(1)
      }
      .width('100%')
    }
    .height('100%')
  }

  @Builder
  ResultPanel() {
    Column({ space: 14 }) {
      Text(this.lastCorrect ? '答对啦！🎉' : '差一点点～')
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.lastCorrect ? Colors.success : Colors.danger)
      Text(`你写的是 ${this.lastAnswer}，屋里有 ${this.cur.round.answer()} 个人`)
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.textPrimary)
      Text(this.cur.round.formula())
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.textSecondary)
        .textAlign(TextAlign.Center)
        .padding(12)
        .backgroundColor(Colors.surfaceMuted)
        .borderRadius(12)
      Row({ space: 16 }) {
        BigButton({ text: '看回放', color: Colors.info, onTap: () => this.startAnimation(true) })
          .layoutWeight(1)
        BigButton({
          text: this.roundIndex + 1 >= ROUNDS_PER_SESSION ? '看成绩' : '下一题',
          color: Colors.primary,
          onTap: () => this.next()
        })
          .layoutWeight(1)
      }
      .width('100%')
    }
    .justifyContent(FlexAlign.Center)
    .height('100%')
  }

  @Builder
  SummaryPanel() {
    Column({ space: 18 }) {
      Text(`答对 ${this.score} / ${ROUNDS_PER_SESSION} 题`)
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor(Colors.textPrimary)
      Text(this.score === ROUNDS_PER_SESSION ? '太厉害了！⭐⭐⭐' : (this.score >= 3 ? '很棒！⭐⭐' : '继续加油！⭐'))
        .fontSize(24)
        .fontColor(Colors.primary)
      Row({ space: 16 }) {
        BigButton({ text: '再来一轮', color: Colors.primary, onTap: () => this.restart() })
          .layoutWeight(1)
        BigButton({ text: '返回', color: Colors.neutral, onTap: () => this.getUIContext().getRouter().back() })
          .layoutWeight(1)
      }
      .width('100%')
    }
    .justifyContent(FlexAlign.Center)
    .height('100%')
  }

  build() {
    Column() {
      AppTopBar({
        title: `小屋数人 · 第 ${Math.min(this.roundIndex + 1, ROUNDS_PER_SESSION)} / ${ROUNDS_PER_SESSION} 题`,
        rightText: `⭐ ${this.score}`
      })

      // 舞台
      Canvas(this.ctx)
        .width('100%')
        .height('42%')
        .onReady(() => {
          this.canvasReady = true;
          this.drawFrame(0, false, false);
        })

      // 下方面板
      Column() {
        if (this.phase === Phase.Ready) {
          this.ReadyPanel()
        } else if (this.phase === Phase.Playing) {
          Text('仔细看哦～ 👀')
            .fontSize(24)
            .fontColor(Colors.textSecondary)
        } else if (this.phase === Phase.Replay) {
          Text('回放：一步一步算一算')
            .fontSize(22)
            .fontColor(Colors.info)
        } else if (this.phase === Phase.Answer) {
          this.AnswerPanel()
        } else if (this.phase === Phase.Result) {
          this.ResultPanel()
        } else {
          this.SummaryPanel()
        }
      }
      .layoutWeight(1)
      .width('100%')
      .padding(16)
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.bg)
  }
}
