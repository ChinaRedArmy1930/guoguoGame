import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Stage } from '../model/RoundGenerator';
import { Speed } from '../model/StageRenderer';
import { DigitRecognizer, RecognitionResult } from '../model/DigitRecognizer';
import { GameParams, RoundBundle } from '../model/GameParams';
import { HandwritingPad } from '../components/HandwritingPad';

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
struct GamePage {
  @State phase: Phase = Phase.Ready;
  @State roundIndex: number = 0;
  @State score: number = 0;
  @State recognizedText: string = '';
  @State hint: string = '用手指在下面写出答案';
  @State lastCorrect: boolean = false;
  @State lastAnswer: number = -1;
  @State clearSignal: number = 0;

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
    const params = router.getParams() as GameParams | undefined;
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
      const raw: Uint8Array = getContext(this).resourceManager.getRawFileContentSync('digit_model.bin');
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
    if (this.recognizedText.length === 0) {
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
  BigButton(text: string, color: string, action: () => void) {
    Button(text)
      .fontSize(22)
      .fontWeight(FontWeight.Bold)
      .height(56)
      .layoutWeight(1)
      .backgroundColor(color)
      .borderRadius(28)
      .onClick(action)
  }

  @Builder
  ReadyPanel() {
    Column({ space: 16 }) {
      Text('看好两扇门，小人会进进出出')
        .fontSize(20)
        .fontColor('#5C677D')
      Text('记住屋里还剩几个人！')
        .fontSize(20)
        .fontColor('#5C677D')
      Row() {
        this.BigButton('开始', '#FF8C42', () => this.startAnimation(false))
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
          .fontSize(18)
          .fontColor('#5C677D')
          .layoutWeight(1)
        Text(this.recognizedText.length > 0 ? this.recognizedText : '?')
          .fontSize(40)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.recognizedText.length > 0 ? '#FF8C42' : '#C0C7D3')
          .width(90)
          .textAlign(TextAlign.Center)
      }
      .width('100%')

      HandwritingPad({
        recognizer: this.recognizer,
        clearSignal: this.clearSignal,
        onResult: (r: RecognitionResult) => this.onRecognized(r)
      })
        .layoutWeight(1)
        .width('100%')

      Row({ space: 16 }) {
        this.BigButton('擦掉重写', '#8D99AE', () => {
          this.clearSignal++;
          this.recognizedText = '';
          this.hint = '用手指在下面写出答案';
        })
        // 颜色随识别结果变化，所以不用按值传参的 BigButton
        Button('就是它')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .height(56)
          .layoutWeight(1)
          .backgroundColor(this.recognizedText.length > 0 ? '#06D6A0' : '#B8E9DA')
          .borderRadius(28)
          .onClick(() => this.submit())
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
        .fontColor(this.lastCorrect ? '#06D6A0' : '#EF476F')
      Text(`你写的是 ${this.lastAnswer}，屋里有 ${this.cur.round.answer()} 个人`)
        .fontSize(20)
        .fontColor('#33415C')
      Text(this.cur.round.formula())
        .fontSize(20)
        .fontColor('#5C677D')
        .textAlign(TextAlign.Center)
        .padding(12)
        .backgroundColor('#F1F4F9')
        .borderRadius(12)
      Row({ space: 16 }) {
        this.BigButton('看回放', '#4D96FF', () => this.startAnimation(true))
        this.BigButton(this.roundIndex + 1 >= ROUNDS_PER_SESSION ? '看成绩' : '下一题', '#FF8C42',
          () => this.next())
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
        .fontColor('#33415C')
      Text(this.score === ROUNDS_PER_SESSION ? '太厉害了！⭐⭐⭐' : (this.score >= 3 ? '很棒！⭐⭐' : '继续加油！⭐'))
        .fontSize(24)
        .fontColor('#FF8C42')
      Row({ space: 16 }) {
        this.BigButton('再来一轮', '#FF8C42', () => this.restart())
        this.BigButton('返回', '#8D99AE', () => router.back())
      }
      .width('100%')
    }
    .justifyContent(FlexAlign.Center)
    .height('100%')
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Text('‹ 返回')
          .fontSize(18)
          .fontColor('#33415C')
          .onClick(() => router.back())
        Blank()
        Text(`第 ${Math.min(this.roundIndex + 1, ROUNDS_PER_SESSION)} / ${ROUNDS_PER_SESSION} 题`)
          .fontSize(18)
          .fontColor('#33415C')
        Blank()
        Text(`⭐ ${this.score}`)
          .fontSize(18)
          .fontColor('#FF8C42')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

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
            .fontColor('#5C677D')
        } else if (this.phase === Phase.Replay) {
          Text('回放：一步一步算一算')
            .fontSize(22)
            .fontColor('#4D96FF')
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
    .backgroundColor('#FFF6E5')
  }
}
