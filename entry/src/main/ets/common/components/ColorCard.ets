import { Colors, Sizes } from '../theme/Theme';

/** 彩色大卡片：首页的游戏入口、游戏内的关卡入口都用它 */
@Component
export struct ColorCard {
  @Prop emoji: string = '';
  @Prop title: string = '';
  @Prop desc: string = '';
  @Prop color: string = Colors.accents[0];
  @Prop badge: string = '';
  @Prop isEnabled: boolean = true;
  onTap: () => void = () => {
  };

  build() {
    Row({ space: 14 }) {
      if (this.emoji.length > 0) {
        Text(this.emoji)
          .fontSize(40)
          .width(64)
          .height(64)
          .textAlign(TextAlign.Center)
          .backgroundColor('#33FFFFFF')
          .borderRadius(32)
      }
      Column({ space: 6 }) {
        Row({ space: 8 }) {
          Text(this.title)
            .fontSize(Sizes.fontTitle)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          if (this.badge.length > 0) {
            Text(this.badge)
              .fontSize(12)
              .fontColor(this.color)
              .backgroundColor(Color.White)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .borderRadius(10)
          }
        }
        Text(this.desc)
          .fontSize(Sizes.fontCaption)
          .fontColor('#F8F9FA')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding(20)
    .backgroundColor(this.isEnabled ? this.color : '#BFC6D1')
    .borderRadius(Sizes.radiusCard)
    .shadow({ radius: 12, color: '#22000000', offsetY: 4 })
    .onClick(() => {
      if (this.isEnabled) {
        this.onTap();
      }
    })
  }
}
