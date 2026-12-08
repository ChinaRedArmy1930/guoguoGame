/**
 * 全局视觉规范：所有小游戏共用同一套颜色、字号、圆角，保证风格一致。
 * 新游戏请只从这里取样式，不要在页面里写死颜色。
 */
export class Colors {
  /** 页面底色（暖米色） */
  static readonly bg: string = '#FFF6E5';
  /** 卡片/面板底色 */
  static readonly surface: string = '#FFFFFF';
  static readonly surfaceMuted: string = '#F1F4F9';
  static readonly border: string = '#D0D7E2';

  static readonly textPrimary: string = '#33415C';
  static readonly textSecondary: string = '#5C677D';
  static readonly textDisabled: string = '#C0C7D3';

  /** 主操作（开始、下一题） */
  static readonly primary: string = '#FF8C42';
  /** 正确 / 确认 */
  static readonly success: string = '#06D6A0';
  static readonly successSoft: string = '#B8E9DA';
  /** 错误 */
  static readonly danger: string = '#EF476F';
  /** 次要信息、回放 */
  static readonly info: string = '#4D96FF';
  /** 中性按钮（返回、擦掉） */
  static readonly neutral: string = '#8D99AE';

  /** 游戏卡片 / 关卡卡片可选的主题色，按顺序分配 */
  static readonly accents: string[] = ['#06D6A0', '#4D96FF', '#FF6B6B', '#FFB703', '#B983FF', '#00B4D8'];
}

export class Sizes {
  static readonly fontHero: number = 30;
  static readonly fontTitle: number = 24;
  static readonly fontBody: number = 18;
  static readonly fontCaption: number = 16;
  static readonly fontButton: number = 22;

  static readonly buttonHeight: number = 56;
  static readonly radiusCard: number = 24;
  static readonly radiusPanel: number = 20;
  static readonly radiusSmall: number = 12;

  static readonly pagePadding: number = 16;
}
