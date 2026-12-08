import { router } from '@kit.ArkUI';
import { Stage } from '../model/RoundGenerator';
import { Speed } from '../model/StageRenderer';
import { GameParams } from '../model/GameParams';
import { AppTopBar } from '../../../common/components/AppTopBar';
import { ColorCard } from '../../../common/components/ColorCard';
import { Colors, Sizes } from '../../../common/theme/Theme';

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
  new StageInfo(Stage.SingleDoor, '第 1 关  一扇门', '每次只有一扇门有人进出', Colors.accents[0]),
  new StageInfo(Stage.SameDirection, '第 2 关  两扇门一起', '两扇门同时动，一起进或一起出', Colors.accents[1]),
  new StageInfo(Stage.Mixed, '第 3 关  随便进出', 'A 进 B 出、A 出 B 进……都有可能！', Colors.accents[2])
];

/** 「小屋数人」游戏首页：选速度、选关卡 */
@Entry
@Component
struct HeadCountHome {
  @State speed: Speed = Speed.Slow;

  @Builder
  SpeedChip(label: string, value: Speed) {
    Text(label)
      .fontSize(Sizes.fontBody)
      .fontWeight(FontWeight.Medium)
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })
      .borderRadius(20)
      .fontColor(this.speed === value ? Color.White : Colors.textSecondary)
      .backgroundColor(this.speed === value ? Colors.primary : Colors.surface)
      .onClick(() => {
        this.speed = value;
      })
  }

  build() {
    Column({ space: 20 }) {
      AppTopBar({ title: '' })

      Text('🏠 小屋数人')
        .fontSize(Sizes.fontHero)
        .fontWeight(FontWeight.Bold)
        .fontColor(Colors.textPrimary)
      Text('看小人从 A、B 两扇门进进出出\n算一算屋里还剩几个人')
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.textSecondary)
        .textAlign(TextAlign.Center)
        .lineHeight(28)

      Row({ space: 12 }) {
        Text('速度')
          .fontSize(Sizes.fontBody)
          .fontColor(Colors.textPrimary)
        this.SpeedChip('慢', Speed.Slow)
        this.SpeedChip('中', Speed.Normal)
        this.SpeedChip('快', Speed.Fast)
      }

      Column({ space: 16 }) {
        ForEach(STAGES, (item: StageInfo) => {
          ColorCard({
            title: item.title,
            desc: item.desc,
            color: item.color,
            onTap: () => {
              router.pushUrl({
                url: 'games/headcount/pages/HeadCountGame',
                params: new GameParams(item.stage, this.speed)
              });
            }
          })
        }, (item: StageInfo) => `${item.stage}`)
      }
      .padding({ left: 24, right: 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.bg)
  }
}
