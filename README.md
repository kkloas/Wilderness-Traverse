# 荒野穿越 / Wilderness Traverse

《荒野穿越》是一款以秦岭鳌太线为灵感的第一人称徒步生存游戏. 从山脚的林道出发, 穿过冷杉林和石海, 走上云雾中的山脊. 风雪将至, 你会继续翻越垭口, 找个背风处扎营, 还是趁天没黑下撤?

**[游戏官网 game.trpg.fun](https://game.trpg.fun/)** | 免费下载 Windows 版, 无需安装 Godot. 网页试玩需邀请码.

[![荒野穿越实机画面, 西跑马梁云海, 大爷海, 鳌山导航架, 鳌山大梁, 红桦坪和雪后的秦岭](docs/images/qinling.png)](https://game.trpg.fun/)

*图为开发版实机画面, 游戏路线经过改编. 本仓库提供五章试玩版源码, 可用 Godot 4.6.3 运行.*

<p align="center">
  <img src="survival-gp05/art/ruck.png" alt="登山包" width="120">
  <img src="survival-gp05/art/paper_map.png" alt="纸质地图" width="120">
  <img src="survival-gp05/art/thermos.png" alt="保温杯" width="120">
  <img src="survival-gp05/art/headlamp.png" alt="头灯" width="120">
  <img src="survival-gp05/art/tent.png" alt="帐篷" width="120">
</p>

## 第一次出发

1. 下载仓库源码并解压, 或运行 `git clone https://github.com/kkloas/Wilderness-Traverse.git`.
2. 在 [Godot 4.6.3](https://godotengine.org/download/archive/4.6.3-stable/) 标准版中导入 [survival-gp05/project.godot](survival-gp05/project.godot). 首次打开请等资源导入完成.
3. 按 `F5` 运行. 选择夏季和 **五章穿越**, 挑选角色与行装, 核对负重后出发.

这是 Windows 键鼠试玩版的源码. 工程已包含运行所需的模型, 贴图, 音频和烘焙地形. 直接运行无需 Blender, Python 或原始高程文件.

| 主菜单 | 路线 |
| --- | --- |
| 五章穿越 | 入山 / 林线 / 天脊 / 迷脊 / 冰斗. 后两章仍在开发中 |
| 开始穿越 | 从入山走到天脊的三章路线 |
| 天脊速览 | 从岩门进入第三章, 适合短时间体验山脊天气 |

## 路上怎么操作

| 操作 | 按键 |
| --- | --- |
| 移动, 环顾 | `WASD`, 鼠标 |
| 切换步速, 蹲行 | `Shift`, `Ctrl` |
| 查看身体状态, 背包, 地图 | `I`, `Tab`, `M` |
| 喝水, 吃路餐, 换衣 | `1`, `2`, `3` |
| 打开头灯, 切换登山杖 | `F`, `G` |
| 搜索或撤离, 坐休, 扎营 | `E`, `C`, `T` |
| 骑车或下车, 推车或扛车 | `B`, `V` |
| 喊话, 求救 | 轻按或长按 `R` |
| 播放音乐, 下一首, 暂停菜单 | `P`, `N`, `Esc` |

背包越重, 爬坡时体力消耗越大. 手机定位会耗电, 纸图能在没电时派上用场. 章节之间保留体况和行装, 退出游戏会结束本局.

游戏中的路线, 体况和救援机制均为模拟, 请勿用于真实导航或应急决策.

## 开发与验证

- [Scenario.gd](survival-gp05/Scenario.gd) 管理出发, 行进与结算. [Campaign.gd](survival-gp05/Campaign.gd) 负责章节衔接, 第四章和第五章共用 [Traverse.tscn](survival-gp05/ch04/Traverse.tscn).
- [survival](survival-gp05/survival) 存放体况, 装备, 自行车和救援规则. [ui](survival-gp05/ui) 实现菜单与途中界面.
- [source](survival-gp05/source) 中的离线制作脚本可能需要额外的原始文件. 例如, 第二章的 [pack.gd](survival-gp05/ch02/tools/pack.gd) 需要 `ch02/tools/meshes.raw`. 仓库已包含生成好的网格, 运行游戏无需重新制作.
- 下面两项测试可直接运行. 如需另跑 [TrailCheck](survival-gp05/tests/TrailCheck.gd) 的本地音乐导入测试, 请在仓库根目录下提供 `.work/gp03-local.mp3`.

先用编辑器导入资源. 如已将 Godot 可执行文件加入 PATH 并命名为 `godot`, 可在仓库根目录运行以下测试.

```sh
godot --headless --fixed-fps 60 --path survival-gp05 --script res://tests/Traverse.gd
godot --headless --fixed-fps 60 --path survival-gp05 -- --survival-qa=through --five --seed=4817
```

第一条检查后两章的路线与结算. 第二条自动走完五章, 成功时会输出包含 `"outcome":"success"` 的 `SURVIVAL RESULT`.

## 授权

- 原创代码和项目文档采用 [MIT](LICENSE).
- kkloas 自有游戏素材采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). 署名示例和授权范围见 [素材授权](ASSETS.md).
- 第三方模型, 地表贴图, 高程数据和音频按各自条款使用. 具体来源和改动见 [CREDITS.txt](survival-gp05/dist/CREDITS.txt).
