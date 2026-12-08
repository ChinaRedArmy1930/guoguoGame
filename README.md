# 顺时针摩擦前额叶（HarmonyOS / ArkTS）

给小学生的脑力小游戏合集。目前包含：
- **小屋数人**：
给小学生的“数小人”游戏：小人从 A、B 两扇门进进出出，最后用手指**手写**屋里还剩几个人。

## 规则
- 每个时刻，A 门、B 门各自处于 **进 / 出 / 不动** 之一，同一扇门不会同时进出（共 8 种组合）。
- 出去的人数不会超过屋里现有人数，屋里最多 15 人（答案 ≤ 2 位数）。
- 关卡：
  1. 一扇门：每次只动一扇门
  2. 两扇门一起：同时动，方向相同
  3. 随便进出：8 种组合都可能出现（一进一出权重更高）
- 每轮 5 题，越往后步数越多；速度分 慢 / 中 / 快。
- 答完可以**看回放**，回放时上方会一步一步显示算式。

## 运行
1. 用 DevEco Studio（5.0+，API 12）打开本目录。
2. File → Project Structure → Signing Configs 勾选 *Automatically generate signature*。
3. 连接真机或启动模拟器，点击 Run。

## 目录
```
entry/src/main/ets/
  pages/Index.ets                    App 首页：选择游戏
  common/                            所有游戏共用
    theme/Theme.ets                  统一颜色、字号、圆角（新游戏只从这里取样式）
    GameRegistry.ets                 游戏注册表（首页按它展示）
    components/AppTopBar.ets         顶部栏
    components/BigButton.ets         大圆角按钮
    components/ColorCard.ets         彩色入口卡片（游戏 / 关卡）
    components/HandwritingPad.ets    手写板（停笔 0.7 秒自动识别）
    model/DigitRecognizer.ets        端侧手写数字识别
  games/headcount/                   游戏一：小屋数人
    pages/HeadCountHome.ets          选速度、选关卡
    pages/HeadCountGame.ets          开始 → 动画 → 手写作答 → 结果/回放 → 成绩
    model/RoundGenerator.ets         出题（A/B 门规则、难度配置）
    model/StageRenderer.ets          动画时间轴 + Canvas 绘制
entry/src/main/resources/rawfile/digit_model.bin  识别模型权重（约 400KB）
tools/train_digit_model.py           模型训练脚本
```

## 新增一个游戏
1. 在 `entry/src/main/ets/games/<游戏id>/pages/` 下写页面，界面只用 `common/` 里的组件和 `Theme`；
2. 在 `resources/base/profile/main_pages.json` 注册页面路径；
3. 在 `common/GameRegistry.ets` 的 `GAMES` 里加一行，首页就会出现入口。

## 重新训练识别模型
```bash
pip install numpy pillow
# 下载 MNIST 四个 .gz 文件到 ./mnist
python3 tools/train_digit_model.py --mnist ./mnist --out entry/src/main/resources/rawfile/digit_model.bin
```
