import { GAMES, GameInfo } from '../common/GameRegistry';
import { ColorCard } from '../common/components/ColorCard';
import { Colors, Sizes } from '../common/theme/Theme';

/** App 首页：选择游戏 */
@Entry
@Component
struct Index {
  build() {
    Column() {
      Column({ space: 8 }) {
        Text('🧠 顺时针摩擦前额叶')
          .fontSize(Sizes.fontHero)
          .fontWeight(FontWeight.Bold)
          .fontColor(Colors.textPrimary)
        Text('每天玩几分钟，让脑袋转起来')
          .fontSize(Sizes.fontBody)
          .fontColor(Colors.textSecondary)
      }
      .margin({ top: 48, bottom: 24 })

      List({ space: 16 }) {
        ForEach(GAMES, (g: GameInfo) => {
          ListItem() {
            ColorCard({
              emoji: g.emoji,
              title: g.name,
              desc: g.desc,
              color: g.color,
              badge: g.skill,
              isEnabled: g.available(),
              onTap: () => {
                this.getUIContext().getRouter().pushUrl({ url: g.route });
              }
            })
          }
        }, (g: GameInfo) => g.id)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 24, right: 24, bottom: 24 })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.bg)
  }
}
