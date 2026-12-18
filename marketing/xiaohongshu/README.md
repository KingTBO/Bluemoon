# 轻伴 · 小红书图文模板

一套「模板 + 数据文件 + 一条命令」：以后只改文案，就能重渲全部封面、内页和视频字卡。
视觉方向：宣纸、墨、宋体、朱红印章。这里只放营销素材，不是 App 的一部分，不进 Flutter 构建。

**封面定为 A「大字提问」**（Tengbo，2026-12-15，从 A 大字提问、B 信息型对照、C 实拍压字三套里选的）：新内容的封面一律用模板 `cover-question`。`cover-table` 和 `cover-photo` 留在模板里备用，不再当封面的默认选择。

## 三行说明

1. **改哪**：`content/posts.json`，一篇内容一条记录（日期 `date`、栏目 `column`、标题 `title`、每张卡的字）。
2. **跑哪**：仓库根目录跑 `node marketing/xiaohongshu/render.mjs`。
3. **看哪**：成品在 `out/posts/`，封面的文件名是 `YYYYMMDD-栏目-序号.png`；全部封面在 `out/covers-contact-sheet.png`。

## 重渲

```
node marketing/xiaohongshu/render.mjs
```

在仓库根目录跑。它会清空 `out/`，重画 `content/posts.json` 里的每一张卡，再画最长文字测试、全部封面的联系表和一张 review 联系表。

| 命令 | 做什么 |
| --- | --- |
| `node marketing/xiaohongshu/render.mjs` | 全部重渲（先清空 `out/`） |
| `node marketing/xiaohongshu/render.mjs --only 20261222-今天的天-01` | 只渲一篇（写它封面的文件名，不带 `.png`），改字时看得快；不重画联系表 |
| `node marketing/xiaohongshu/render.mjs --only 20261222-今天的天-01 --clean` | 只渲一篇，并先清空 `out/` |
| `node marketing/xiaohongshu/render.mjs --scale 2 --only 20261217-断食小抄-01` | 同样的版式按两倍像素导出（2160×2880，更清楚），放在 `out-2x/`，不进仓库；可以和 `--only` 一起用 |

需要：Node 18 以上、Playwright 带 Chromium（和 `mobile/tool/spring_tab_icons.mjs` 一样）、第一次要 `curl` 下载字体。
没有 Playwright 就装一次：`npm i -g playwright && npx playwright install chromium`。

## 改文案

只改 `content/posts.json`。一篇内容一条记录，一条记录里有一张或几张卡，第一张是封面：

```json
{
  "date": "2026-12-19",                     // 发布日期
  "column": "断食小抄",                      // 栏目
  "no": 1,                                  // 栏目里的第几篇
  "title": "16+8 总在晚上破功？先改这一件事",  // 标题原文
  "draft": true,                            // 内页文案还是草稿（见下）；确认后删掉这一行
  "titleDraft": true,                       // 标题还没定（见下）；定了以后删掉这一行
  "cards": [
    { "template": "cover-question", "title": ["16+8 总在", "晚上破功？"], "subtitle": "先改这一件事", "accent": ["？"] },
    { "template": "point", "head": "只改一件事：往后挪", "lines": ["中午 12 点开吃，", "晚上 8 点前吃完晚饭"] },
    { "template": "safety", "label": "安全提示", "lines": ["第一行", "第二行", "第三行"] },
    { "template": "ask", "lines": ["你一般晚上几点", "最想吃东西？"], "accent": ["？"] }
  ]
}
```

- **文件名自己生成**：封面是 `out/posts/20261219-断食小抄-01.png`，`01` 是这一篇在栏目里的序号（`no`）；内页在后面加页码：`20261219-断食小抄-01-2.png`、`-3.png` ……
- **左上角的栏目名自己写**：每张图左上角是「断食小抄 · 01」，栏目名和序号来自 `column` 和 `no`。
- **在哪里换行由你定**：`title` 和 `lines` 里一个元素就是一行。
- **标题太长怎么放**：封面大字只放 6–10 个汉字，其余的放进 `lead`（大字上面的小字）或 `subtitle`（大字下面的小字）。三段连起来必须和 `title` 一字不差，不然命令会停下来告诉你。
- **内页以后再补**：只写封面一张卡就行。以后在 `cards` 里接着加内页卡，再跑一次命令，内页就出来了。想先占位，可以把内页卡写上、字留空（`"head": "", "lines": []`）：空卡会跳过，命令最后会列出哪些还空着。
- **草稿**：一篇带 `"draft": true` 时，它的内页右上角会写「草稿」，表示文案还没确认。确认后删掉这一行再跑一次，「草稿」就没了。
- **标题待定**：一篇带 `"titleDraft": true` 时，封面右上角会写「标题待定」，表示标题还在起（2026-12-16 起交给豆包）。定了以后同时改 `title` 和封面上的字，删掉这一行再跑一次。
- **不盖印**：图上默认不画「轻伴」朱印，也不放账号名、logo、页码（2026-12-16 定，小红书自己会显示账号）。一篇写 `"seal": true` 才盖。
- **不打空格**：汉字和数字、字母之间不打空格，写「别从16小时开始」。模板自动加 1/4 字宽的字距；全角标点后面紧跟数字时，标点只占半个字宽。每个字符都算 1 个字（汉字、数字、标点、空格）。
- **版式规范**：字号、边距、颜色以 [规范表.md](规范表.md) 为准，改模板就整套一起重出。
- 没有 `date` 和 `column` 的记录（比如视频字卡样张）要写 `id` 和每张卡的 `file`，产物在 `out/<id>/<file>.png`。

四个栏目各用一个模板（都是同一套纸、墨、宋体、印章）：断食小抄用 `cover-question`（方向 A 大字提问），不催你用 `statement`，今天的天用 `calendar`，轻伴手记用 `cover-journal`。

| 模板 | 用在哪 | 字段 |
| --- | --- | --- |
| `cover-question` | 封面 A 大字提问（断食小抄） | `title`（1–2 行）、`lead`、`subtitle`、`accent` |
| `cover-table` | 对照表（封面 B，现在当内页用） | `title`、`subtitle`、`columns`：每栏 `head`、`mark`（`yes` 画圈，`no` 画叉）、`items`；文案还没定的栏写 `"todo": 3`，画 3 条占位线 |
| `cover-photo` | 封面 C 实拍 + 左下角压字 | `title`、`subtitle`、`photo`（照片路径，如 `photos/cup.jpg`）、`photo_note`（占位块上写的字） |
| `cover-journal` | 轻伴手记封面 | `lead`（标题前的小字引子）、`title`、`subtitle`、`strike`（这些字划一道朱红线）、`accent` |
| `point` | 要点卡 | `head`（小标题）、`lines`；默认不画第几条的数字（`"no": true` 自动编号，`"no": 2` 自己指定） |
| `safety` | 安全提示卡 | `label`（如「安全提示」）、`lines`，可选 `head` |
| `ask` | 结尾提问卡 | `lines`（一个问题）、`accent` |
| `page` | 内页（大字栏名） | `mark`、`head`、`lines` |
| `calendar` | 「今天的天」日历卡 | `term`（节气，毛笔字）、`lines`；日期自动取 `date`。标题里「冬至：」的冒号不画，由毛笔大字代替 |
| `flip` | 反差卡：深底反白，每篇最多一张，放在提问卡前 | `lead`（上方小字）、`title`（一行大字，最多 6 个字符）、`subtitle`（下方小字）、`ground`（`ink` 深底，`red` 整块朱红底） |
| `statement` | 「不催你」单图 | `lines` |
| `video` | 1080×1920 视频字卡 | `lines`、`accent` |

实拍图放进 `photos/`，文件名和卡片里的 `photo` 对上。照片还没有时画的是一块写着「实拍占位」的色块，不会拿别的图顶替。

## 渲染时自动检查的规则

有一条不过，命令就停下来，用中文说是哪一张、哪一条：

- 封面标题 6–10 个汉字，最多两行；其余卡片最多 3 行，每行最多 12 字（英文和数字算半个字）。内页的小标题 `head` 也算一行。
- 不许孤字成行。
- 封面、日历卡、单图上的字，连起来必须和这一篇的 `title` 一字不差（日历卡是 节气 + 「：」 + 各行）。
- 不出现：减肥、燃脂、瘦、代谢、排毒、自噬、卡路里、体脂、大卡、千卡；不出现 emoji。（「体重」不在名单里：12/29 的标题《我们没做排行榜，也没做体重记录》要用它。）
- 一行放不下时整块字一起缩小；封面标题缩到 200px 缩略图里不足 14px 就算不过。
- 每个字、短线、印章都在安全边距里：左右 ≥8%，上 ≥8%，下 ≥10%（模板实际用的是左右 96px、上 132px、下 164px）。
- 每个字都是我们自己的字体文件画的。有一个字被系统字体顶替（就是 Linux 上的方块字），就算不过。
- `tokens.json` 里的每个色值，都还在它写明的出处文件里。

`content/stress.json` 是最长文字测试（不是成品文案）：每个模板塞满规则允许的最长文字，每次全量渲染都跑，产物在 `out/_stress/`。

## 产物

| 路径 | 内容 |
| --- | --- |
| `out/posts/YYYYMMDD-栏目-序号.png` | 封面。1080×1440（3:4），sRGB PNG |
| `out/posts/YYYYMMDD-栏目-序号-页码.png` | 这一篇的内页，页码从 2 开始 |
| `out/covers-contact-sheet.png` | 全部封面的联系表：每一条的第一张图，按日期排，图下面是文件名 |
| `out/review-contact-sheet.png` | review 联系表：有内页的帖子一篇一行，再加没有日期的样张、最长文字测试和颜色出处 |
| `out/<id>/<file>.png` | 没有日期的样张（视频字卡 1080×1920） |
| `out/report.json` | 每张卡的尺寸、标题字号、缩略图里的字号、备注，以及还空着的卡和还是草稿的卡 |
| `out/_stress/` | 最长标题测试 |

## 头像和主页背景

账号叫「日落停筷」（Tengbo，2026-12-16：不叫 App 的名字，轻伴写在简介里）。头像和背景图各从三个方向里挑了一个：头像「A 落日与筷」，背景「乙 一句话」。

```
node marketing/xiaohongshu/profile/profile.mjs
```

- `profile/avatar.png`：1080 × 1080，小红书会裁成圆形，画面都在圆里。
- `profile/background.png`：2000 × 1600（5:4）。字放在名字右边那一块空处，位置是照 2026-12-16 的主页截图量的（顶部按钮、名字、关注数和简介都不压到）。小红书改版或换了很不一样的手机后如果被挡，改 `profile.mjs` 里的坐标再跑一次，量法写在那里的注释里。

颜色读 `tokens.json`，字体是 `.fonts/` 里的思源宋体，和卡片是同一套。这两张图不在 `out/` 里，整套重渲不会删掉它们。

## 颜色

颜色不在这里定，全部抄自 App 里已有的色值，出处写在 `tokens.json` 的 `source`：

| 名字 | 色值 | 用途 | 出处 |
| --- | --- | --- | --- |
| `paper` | `#FBF6EC` | 宣纸底 | `mobile/lib/ui/spring_look.dart`，`SpringColors.paper` |
| `paper2` | `#F2F1EA` | 对照栏的浅底 | `mobile/design/brand.json`，`iconBackground` |
| `photoHold` | `#ECDFC8` | 实拍占位块（不进成品） | `mobile/lib/ui/sky.dart`，`SkyTheme.paperDay` |
| `ink` | `#2E2D2A` | 墨：标题和正文 | `mobile/lib/screens/friends_sky_cn.dart`，`CnInk.ink` |
| `ink2` | `#6D6658` | 淡墨：副题和栏目名 | 同上，`CnInk.soft` |
| `seal` | `#B7312C` | 朱红：印章、短线、关键字 | 同上，`CnInk.seal` |
| `sealText` | `#F6EBDD` | 印章里的字 | 同上，`CnInk.sealText` |

说明：`mobile/design/brand.json` 里只有两个色值（图标底 `#F2F1EA` 和启动底 `#0E1430`），宣纸、墨和朱红在 App 的 Dart 文件里，所以出处写的是那些文件。没有金色、渐变和发光。

## 字体和许可证

都是开源、可商用，SIL Open Font License 1.1（可以免费商用、可以嵌进图片，不能单独卖字体本身）。

| 字体 | 用在哪 | 从哪来 | 许可证 |
| --- | --- | --- | --- |
| 思源宋体 / Noto Serif SC（可变字重） | 所有标题和正文 | 第一次渲染时下载到 `.fonts/`，地址和 SHA-256 钉在 `fonts.json`（Google Fonts 仓库的一个固定版本） | SIL OFL 1.1，© Adobe；全文见 `mobile/assets/fonts/OFL-NotoSerifSC.txt` |
| 马善政毛笔楷书 / Ma Shan Zheng（子集） | 日历卡上的节气名 | 仓库里已有：`mobile/assets/fonts/QingbanBrush.ttf` | SIL OFL 1.1；全文见 `mobile/assets/fonts/OFL-MaShanZheng.txt` |

- 思源宋体整个文件 25 MB，不进仓库（`.gitignore` 里的 `.fonts/`），第一次渲染自动下载并核对 SHA-256。
- 毛笔字体是 App 用的子集，只有「轻伴」、二十四节气名和春夏秋冬。要写别的毛笔字，先按 `mobile/tool/cn_fonts.sh` 加字。
- 想加霞鹜文楷（LXGW WenKai，也是 SIL OFL 1.1）：在 `fonts.json` 里照样加一条下载记录，再在模板的 CSS 里用它的 `family`。

### Linux 上的方块字

方块字是因为机器上没有中文字体，浏览器找不到字就画方块（或者拿别的黑体顶替）。这套模板不用系统字体：每张卡都用 `@font-face` 直接读字体文件，所以一台什么字体都没装的 Linux 也画得出一样的图。万一还是有字缺了，渲染会停下来报「被系统字体顶替」，不会悄悄出一张错图。

别的工具（Pillow、Flutter 测试）要系统里有中文字体时：`sudo apt-get install fonts-noto-cjk`（思源黑体和思源宋体，同样是 SIL OFL 1.1），或者把 `.ttf` 放进 `~/.fonts/` 再跑 `fc-cache -f`。

## 文件

```
marketing/xiaohongshu/
  render.mjs            一条命令：检查 + 渲染 + 联系表
  content/posts.json    文案，一篇一条记录（平时只改这个）
  content/stress.json   最长标题测试
  templates/card.html   画卡片的页面
  templates/base.css    纸、墨、宋体、短线、印章
  templates/layouts.css 每个模板自己的版式
  templates/card.js     按数据拼出卡片，量尺寸，查边距
  tokens.json           颜色和出处
  fonts.json            字体、下载地址、SHA-256、许可证
  photos/               实拍图
  profile/              账号「日落停筷」的头像和主页背景图（profile.mjs 画，见下）
  out/                  产物
```

## 不做的事

不用网图，不加水印；不用 AI 生成的天空或月亮冒充实拍；不伪造 App 界面截图（界面画面等真机截图）；不出现人体、体重秤、体脂、食物称重、卡路里数字、前后对比。
