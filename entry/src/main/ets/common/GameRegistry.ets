/**
 * 游戏注册表：首页根据这里的列表展示游戏。
 * 新增一个游戏 = 在 games/<id>/ 下写页面 + 在 main_pages.json 注册 + 在这里加一行。
 */
export class GameInfo {
  id: string;
  name: string;
  desc: string;
  emoji: string;
  color: string;
  /** 游戏入口页面路由；为空表示还没做好 */
  route: string;
  /** 训练的能力，展示为卡片角标 */
  skill: string;

  constructor(id: string, name: string, desc: string, emoji: string, color: string, route: string, skill: string) {
    this.id = id;
    this.name = name;
    this.desc = desc;
    this.emoji = emoji;
    this.color = color;
    this.route = route;
    this.skill = skill;
  }

  available(): boolean {
    return this.route.length > 0;
  }
}

export const GAMES: GameInfo[] = [
  new GameInfo('headcount', '小屋数人', '小人从 A、B 门进进出出，屋里还剩几个？', '🏠', '#FF8C42',
    'games/headcount/pages/HeadCountHome', '记忆 · 加减'),
  // 占位：后续游戏在这里继续添加
  new GameInfo('coming_soon', '更多游戏', '正在制作中，敬请期待', '🧩', '#B983FF', '', '')
];
