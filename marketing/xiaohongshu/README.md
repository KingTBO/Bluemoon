# 轻伴 · 小红书图文模板

一套「模板 + 数据文件 + 一条命令」：以后只改文案，就能重渲全部封面、内页和视频字卡。
视觉方向：宣纸、墨、宋体、朱红印章。这里只放营销素材，不是 App 的一部分，不进 Flutter 构建。

**封面定为 A「大字提问」**（Tengbo，2026-12-15，从 A 大字提问、B 信息型对照、C 实拍压字三套里选的）：新内容的封面一律用模板 `cover-question`。`cover-table` 和 `cover-photo` 留在模板里备用，不再当封面的默认选择。

## 三行说明

1. **改哪**：`content/posts.json`，一篇内容一条记录（日期 `date`、栏目 `column`、标题 `title`、每张卡的字）。
2. **跑哪**：仓库根目录跑 `node marketing/xiaohongshu/render.mjs`。
3. **看哪**：成品在 `out/posts/`，文件名是 `YYYYMMDD-栏目-序号.png`；全部封面在 `out/covers-contact-sheet.png`。

## 重渲

```
node marketing/xiaohongshu/render.mjs
```

在仓库根目录跑。它会清空 `out/`，重画 `content/posts.json` 里的每一张卡，再画最长文字测试、全部封面的联系表和一张 review 联系表。

| 命令 | 做什么 |
| --- | --- |
| `node marketing/xiaohongshu/render.mjs` | 全部重渲（先清空 `out/`） |
| `node marketing/xiaohongshu/render.mjs --only 20261222-今天的天` | 只渲一篇（写「日期-栏目」或它的 `id`），改字时看得快；不重画联系表 |
| `node marketing/xiaohongshu/render.mjs --only 20261222-今天的天 --clean` | 只渲一篇，并先清空 `out/` |

需要：Node 18 以上、Playwright 带 Chromium（和 `mobile/tool/spring_tab_icons.mjs` 一样）、第一次要 `curl` 下载字体。
没有 Playwright 就装一次：`npm i -g playwright && npx playwright install chromium`。

## 改文案

只改 `content/posts.json`。一篇内容一条记录，一条记录里有一张或几张卡，第一张是封面：

```json
{
  "date": "2026-12-19",                     // 发布日期
  "column": "断食小抄",                      // 栏目
  "title": "这一篇的标题，原样",
  "cards": [
    { "template": "cover-question", "title": ["第一行", "第二行？"], "subtitle": "副题", "accent": ["？"] },
    { "template": "point", "head": "小标题", "lines": ["说明第一行", "说明第二行"] },
    { "template": "safety", "label": "安全提示", "lines": ["第一行", "第二行", "第三行"] },
    { "template": "ask", "lines": ["结尾的问题？"], "accent": ["？"] }
  ]
}
```

- **文件名自己生成**：`out/posts/20261219-断食小抄-01.png`、`-02.png` …… 序号就是这张卡在 `cards` 里排第几，`01` 是封面。同一天同一栏目只能有一条。
- **在哪里换行由你定**：`title` 和 `lines` 里一个元素就是一行。
- **内页以后再补**：先只写封面一张卡就行。想先占位，可以把内页卡写上、字留空（`"head": "", "lines": []`）：空卡会跳过，序号自动顺延，命令最后会列出哪些还空着。填上字再跑一次命令，内页就出来了。
- 没有 `date` 和 `column` 的记录（最早那批样张）要写 `id` 和每张卡的 `file`，产物在 `out/<id>/<file>.png`。

| 模板 | 用在哪 | 字段 |
| --- | --- | --- |
| `cover-question` | 封面 A 大字提问 | `title`（1–2 行）、`subtitle`、`accent` |
| `cover-table` | 封面 B 对照表 | `title`、`subtitle`、`columns`：每栏 `head`、`mark`（`yes` 画圈，`no` 画叉）、`items`；文案还没定的栏写 `"todo": 3`，画 3 条占位线 |
| `cover-photo` | 封面 C 实拍 + 左下角压字 | `title`、`subtitle`、`photo`（照片路径，如 `photos/cup.jpg`）、`photo_note`（占位块上写的字） |
| `cover-journal` | 手记封面 | `label`、`lead`（标题前的小字引子）、`title`、`strike`（这些字划一道朱红线） |
| `point` | 要点卡 | `head`（小标题）、`lines`；左上角自动写栏目名，大数字自动是第几条要点（`"no": 2` 可以自己指定） |
| `safety` | 安全提示卡 | `label`（如「安全提示」）、`lines`，可选 `head` |
| `ask` | 结尾提问卡 | `lines`（一个问题）、`accent` |
| `page` | 内页（大字栏名） | `mark`、`head`、`lines` |
| `calendar` | 「今天的天」日历卡 | `label`、`date`、`term`（节气，毛笔字）、`lines` |
| `statement` | 「不催你」单图 | `label`、`lines` |
| `video` | 1080×1920 视频字卡 | `lines`、`accent` |

实拍图放进 `photos/`，文件名和卡片里的 `photo` 对上。照片还没有时画的是一块写着「实拍占位」的色块，不会拿别的图顶替。

## 渲染时自动检查的规则

有一条不过，命令就停下来，用中文说是哪一张、哪一条：

- 封面标题 6–10 个汉字，最多两行；其余卡片最多 3 行，每行最多 12 字（英文和数字算半个字）。内页的小标题 `head` 也算一行。
- 不许孤字成行。
- 封面、日历卡、单图上的字，连起来必须和这一篇的 `title` 一字不差。
- 不出现：减肥、燃脂、瘦、代谢、排毒、自噬、卡路里、体重、体脂、大卡、千卡；不出现 emoji。
- 一行放不下时整块字一起缩小；封面标题缩到 200px 缩略图里不足 14px 就算不过。
- 每个字、短线、印章都在安全边距里：左右 ≥8%，上 ≥8%，下 ≥10%（模板实际用的是左右 96px、上 132px、下 164px）。
- 每个字都是我们自己的字体文件画的。有一个字被系统字体顶替（就是 Linux 上的方块字），就算不过。
- `tokens.json` 里的每个色值，都还在它写明的出处文件里。

`content/stress.json` 是最长文字测试（不是成品文案）：每个模板塞满规则允许的最长文字，每次全量渲染都跑，产物在 `out/_stress/`。

## 产物

| 路径 | 内容 |
| --- | --- |
| `out/posts/YYYYMMDD-栏目-序号.png` | 成品图。封面和内页 1080×1440（3:4），视频字卡 1080×1920（9:16），sRGB PNG |
| `out/covers-contact-sheet.png` | 全部封面的联系表：每一条的第一张图，按日期排，图下面是文件名 |
| `out/review-contact-sheet.png` | review 联系表：有内页的帖子一篇一行，再加没有日期的样张、最长文字测试和颜色出处 |
| `out/<id>/<file>.png` | 没有日期的样张（方向 A / B / C 等） |
| `out/<id>/cover-compare-200.png` | 一篇里有几张封面时，并排每张 200px 宽，模拟信息流里刷到的大小 |
| `out/report.json` | 每张卡的尺寸、标题字号、缩略图里的字号、备注，以及还空着的卡 |
| `out/_stress/` | 最长标题测试 |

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
  out/                  产物
```

## 不做的事

不用网图，不加水印；不用 AI 生成的天空或月亮冒充实拍；不伪造 App 界面截图（界面画面等真机截图）；不出现人体、体重秤、体脂、食物称重、卡路里数字、前后对比。
