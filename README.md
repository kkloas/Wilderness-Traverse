# 荒野穿越 / Wilderness Traverse

《荒野穿越》是一款以秦岭鳌太线为灵感的第一人称徒步生存游戏. 从山脚的林道出发, 穿过冷杉林和石海, 走上云雾中的山脊. 风雪将至, 你会继续翻越垭口, 找个背风处扎营, 还是趁天没黑下撤?

**[游戏官网 game.trpg.fun](https://game.trpg.fun/)** | 免费下载 Windows 版, 无需安装 Godot. 网页试玩需邀请码.

## 秦岭九景

**上图是实景参考, 下图是游戏实机.** 试着找找白起庙残墙前的红标小瓶, 再看看拔仙台石屋离崖边有多近.

[逐张看大图和出处](docs/qinling.md) · [启动工程](#第一次出发) · [查看按键](#路上怎么操作)

<p align="center">
  <a href="docs/images/qinling/01-dayehai.jpg"><img width="32%" src="docs/images/qinling/01-dayehai.jpg" alt="01 大爷海, 上为实景, 下为游戏实机, 环湖岩壁和深蓝湖水"></a>
  <a href="docs/images/qinling/02-baiqi.jpg"><img width="32%" src="docs/images/qinling/02-baiqi.jpg" alt="02 白起庙遗址, 上为实景, 下为游戏实机, 残墙上方的弧形铁丝和红布"></a>
  <a href="docs/images/qinling/03-aoshan.jpg"><img width="32%" src="docs/images/qinling/03-aoshan.jpg" alt="03 鳌山导航架, 上为实景, 下为游戏实机, 山顶草甸上的金属架与太阳能板"></a>
  <br>
  <a href="docs/images/qinling/04-xipaomaliang.jpg"><img width="32%" src="docs/images/qinling/04-xipaomaliang.jpg" alt="04 西跑马梁, 上为实景, 下为游戏实机, 云雾翻过草甸与碎石交界的山脊"></a>
  <a href="docs/images/qinling/05-yaowang.jpg"><img width="32%" src="docs/images/qinling/05-yaowang.jpg" alt="05 药王庙, 上为实景, 下为游戏实机, 层叠巨石下的低矮门洞"></a>
  <a href="docs/images/qinling/06-feijiliang.jpg"><img width="32%" src="docs/images/qinling/06-feijiliang.jpg" alt="06 飞机梁, 上为实景, 下为游戏实机, 斜穿草坡的灰白碎石带"></a>
  <br>
  <a href="docs/images/qinling/07-wanxianzhen.jpg"><img width="32%" src="docs/images/qinling/07-wanxianzhen.jpg" alt="07 万仙阵, 上为实景, 下为游戏实机, 山顶成群的石堆"></a>
  <a href="docs/images/qinling/08-jiuchong.jpg"><img width="32%" src="docs/images/qinling/08-jiuchong.jpg" alt="08 九重石海, 上为实景, 下为游戏实机, 碎石山脊伸入浓雾"></a>
  <a href="docs/images/qinling/09-baxiantai.jpg"><img width="32%" src="docs/images/qinling/09-baxiantai.jpg" alt="09 拔仙台, 上为实景, 下为游戏实机, 日光下的陡崖和山顶石屋"></a>
</p>

实景参考中的 01, 03, 06, 09 已去除人物. 游戏对地形, 距离和部分地名做了改编.

<details>
<summary>更多实机画面 · 云海, 秋林和雪后的秦岭</summary>

[![荒野穿越实机画面, 西跑马梁云海, 大爷海, 鳌山导航架, 鳌山大梁, 红桦坪和雪后的秦岭](docs/images/qinling.png)](https://game.trpg.fun/)

</details>

<p align="center">
  <img src="survival-gp05/art/ruck.png" alt="登山包" width="120">
  <img src="survival-gp05/art/paper_map.png" alt="纸质地图" width="120">
  <img src="survival-gp05/art/thermos.png" alt="保温杯" width="120">
  <img src="survival-gp05/art/headlamp.png" alt="头灯" width="120">
  <img src="survival-gp05/art/tent.png" alt="帐篷" width="120">
</p>

## 第一次出发

六章版源码对应 Windows `5.2026.1220.3`, 使用 Godot 4.8 stable 验证.

1. 下载仓库源码并解压, 或运行 `git clone https://github.com/kkloas/Wilderness-Traverse.git`.
2. 在 [Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/) 标准版中导入 [survival-gp05/project.godot](survival-gp05/project.godot). 首次打开请等资源导入完成.
3. 按 `F5` 运行. 在主菜单右下角选季节, 再选择 **生存模式** 或 **骑行畅游**.

工程包含模型, 贴图, 音频和烘焙地形. 直接运行无需 Blender, Python 或原始高程文件. 想直接玩, 可从[官网下载 Windows 免安装版或安装版](https://game.trpg.fun/).

## 从棠口林道到棠峪林口

**入山 → 林线 → 天脊 → 迷脊 → 冰斗 → 归谷**

穿过林窗和风口, 在天脊沿导向架向东走. 经过飞航梁时可以选高线或低线. 第五章到闻公旧站可以提前撤离. 想走完全程, 就继续登上拔云台, 从石屋右侧的缺口进入第六章, 沿板石坡或冷杉弯下到村道.

| 模式 | 怎么玩 |
| --- | --- |
| 生存模式 | 选角色, 在 1100 元预算内准备行装. 在路上管理体温, 饮水和伤势, 也可以带车进山. |
| 骑行畅游 | 骑车出发, 自带相机和头灯. 天气和昼夜照常变化, 可以随时下车看风景, 无需管理补给. |

本版改进了攀爬, 跨章衔接和高山草甸. 修复了骑行时前方草叶出现黑白闪点的问题.

## 路上怎么操作

| 操作 | 按键 |
| --- | --- |
| 移动, 环顾 | `WASD`, 鼠标 |
| 切换步速, 蹲行 | `Shift`, `Ctrl` |
| 徒步攀石 | 面向石坎, 按住 `W` + `空格` |
| 查看身体状态, 背包, 地图 | `I`, `Tab`, `M` |
| 喝水, 吃路餐, 换衣 | `1`, `2`, `3` |
| 打开头灯, 切换登山杖 | `F`, `G` |
| 搜索或撤离, 坐休, 扎营 | `E`, `C`, `T` |
| 骑车或下车, 生存模式切换推车或扛车 | `B`, `V` |
| 骑车前进, 加速, 刹车 | `W`, 长按 `Shift`, `S` |
| 喊话, 求救 | 轻按或长按 `R` |
| 播放音乐, 下一首, 暂停菜单 | `P`, `N`, `Esc` |

更多操作见[玩家指南](survival-gp05/dist/PLAY.txt). 生存模式下背包越重, 爬坡时体力消耗越大. 手机定位会耗电, 纸图能在没电时派上用场. 章节之间保留体况和行装, 退出游戏会结束本局.

游戏中的路线, 体况和救援机制均为模拟, 请勿用于真实导航或应急决策.

## 开发与验证

- [Scenario.gd](survival-gp05/Scenario.gd) 管理出发, 行进与结算. [Campaign.gd](survival-gp05/Campaign.gd) 负责章节衔接, 第四章和第五章共用 [Traverse.tscn](survival-gp05/ch04/Traverse.tscn), 第六章见 [ch06](survival-gp05/ch06).
- [survival](survival-gp05/survival) 存放体况, 装备, 自行车和救援规则. [ui](survival-gp05/ui) 实现菜单与途中界面.
- [source](survival-gp05/source) 中的离线制作脚本可能需要额外的原始文件. 例如, 第二章的 [pack.gd](survival-gp05/ch02/tools/pack.gd) 需要 `ch02/tools/meshes.raw`. 仓库已包含生成好的网格, 运行游戏无需重新制作.
- 下面两项测试可直接运行. 如需另跑 [TrailCheck](survival-gp05/tests/TrailCheck.gd) 的本地音乐导入测试, 请在仓库根目录下提供 `.work/gp03-local.mp3`.

先用编辑器导入资源. 如已将 Godot 可执行文件加入 PATH 并命名为 `godot`, 可在仓库根目录运行以下测试.

```sh
godot --headless --fixed-fps 60 --path survival-gp05 --script res://tests/Traverse.gd -- --seed=4817 --full
godot --headless --fixed-fps 60 --path survival-gp05 -- --survival-qa=through --five --seed=4817
```

第一条检查山脊路线, 跨章衔接与归谷结算. 第二条自动走完六章. `--five` 是沿用的全程测试参数, 省略它会在第三章结束. 请核对 `SURVIVAL RESULT` 同时包含 `"chapter":6` 和 `"outcome":"success"`.

## 授权

- 原创代码和项目文档采用 [MIT](LICENSE).
- kkloas 自有游戏素材采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). 署名示例和授权范围见 [素材授权](ASSETS.md).
- 第三方模型, 地表贴图, 高程数据和音频按各自条款使用. 具体来源和改动见 [CREDITS.txt](survival-gp05/dist/CREDITS.txt). 字体授权见 [SIL OFL 1.1](survival-gp05/mobile/TrailSerif-OFL.txt).
- [秦岭九景](docs/qinling.md) 中的实景照片和视频画面归原权利人所有, 不在上述代码和原创素材许可范围内.
