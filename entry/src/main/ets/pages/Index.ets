import { router } from '@kit.ArkUI';
import { Stage } from '../model/RoundGenerator';
import { Speed } from '../model/StageRenderer';
import { GameParams } from '../model/GameParams';

class StageInfo {
  stage: Stage;
  title: string;
  desc: string;
  color: string;

  constructor(stage: Stage, title: string, desc: string, color: string) {
    this.stage = stage;
    this.title = title;
    this.desc = desc;
    this.color = color;
  }
}

const STAGES: StageInfo[] = [
  new StageInfo(Stage.SingleDoor, '第 1 关  一扇门', '每次只有一扇门有人进出', '#06D6A0'),
  new StageInfo(Stage.SameDirection, '第 2 关  两扇门一起', '两扇门同时动，一起进或一起出', '#4D96FF'),
  new StageInfo(Stage.Mixed, '第 3 关  随便进出', 'A 进 B 出、A 出 B 进……都有可能！', '#FF6B6B')
];

@Entry
@Component
struct Index {
  @State speed: Speed = Speed.Slow;

  @Builder
  SpeedChip(label: string, value: Speed) {
    Text(label)
      .fontSize(18)
      .fontWeight(FontWeight.Medium)
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })
      .borderRadius(20)
      .fontColor(this.speed === value ? Color.White : '#5C677D')
      .backgroundColor(this.speed === value ? '#FF8C42' : '#FFFFFF')
      .onClick(() => {
        this.speed = value;
      })
  }

  build() {
    Column({ space: 20 }) {
      Text('🧠 顺时针摩擦前额叶')
        .fontSize(30)
        .fontWeight(FontWeight.Bold)
        .fontColor('#33415C')
        .margin({ top: 48 })
      Text('看小人从 A、B 两扇门进进出出\n算一算屋里还剩几个人')
        .fontSize(18)
        .fontColor('#5C677D')
        .textAlign(TextAlign.Center)
        .lineHeight(28)

      Row({ space: 12 }) {
        Text('速度')
          .fontSize(18)
          .fontColor('#33415C')
        this.SpeedChip('慢', Speed.Slow)
        this.SpeedChip('中', Speed.Normal)
        this.SpeedChip('快', Speed.Fast)
      }
      .margin({ top: 8 })

      ForEach(STAGES, (item: StageInfo) => {
        Column({ space: 6 }) {
          Text(item.title)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text(item.desc)
            .fontSize(16)
            .fontColor('#F8F9FA')
        }
        .width('86%')
        .padding(20)
        .alignItems(HorizontalAlign.Start)
        .backgroundColor(item.color)
        .borderRadius(24)
        .shadow({ radius: 12, color: '#22000000', offsetY: 4 })
        .onClick(() => {
          router.pushUrl({ url: 'pages/GamePage', params: new GameParams(item.stage, this.speed) });
        })
      }, (item: StageInfo) => `${item.stage}`)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF6E5')
  }
}
