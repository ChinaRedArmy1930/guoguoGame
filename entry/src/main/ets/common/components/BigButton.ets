import { Colors, Sizes } from '../theme/Theme';

/** 大圆角按钮（所有游戏统一使用） */
@Component
export struct BigButton {
  @Prop text: string = '';
  @Prop color: string = Colors.primary;
  @Prop isEnabled: boolean = true;
  onTap: () => void = () => {
  };

  build() {
    Button(this.text)
      .fontSize(Sizes.fontButton)
      .fontWeight(FontWeight.Bold)
      .fontColor(Color.White)
      .height(Sizes.buttonHeight)
      .width('100%')
      .backgroundColor(this.color)
      .opacity(this.isEnabled ? 1 : 0.45)
      .borderRadius(Sizes.buttonHeight / 2)
      .onClick(() => {
        if (this.isEnabled) {
          this.onTap();
        }
      })
  }
}
