import { router } from '@kit.ArkUI';
import { Colors, Sizes } from '../theme/Theme';

/** 统一的顶部栏：左边返回，中间标题，右边可选的小字（如得分） */
@Component
export struct AppTopBar {
  @Prop title: string = '';
  @Prop rightText: string = '';
  @Prop showBack: boolean = true;

  build() {
    Row() {
      Text(this.showBack ? '‹ 返回' : '')
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.textPrimary)
        .width(80)
        .onClick(() => {
          if (this.showBack) {
            router.back();
          }
        })
      Text(this.title)
        .fontSize(Sizes.fontBody)
        .fontWeight(FontWeight.Medium)
        .fontColor(Colors.textPrimary)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.rightText)
        .fontSize(Sizes.fontBody)
        .fontColor(Colors.primary)
        .width(80)
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .padding({ left: Sizes.pagePadding, right: Sizes.pagePadding, top: 12, bottom: 8 })
  }
}
