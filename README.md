# Arknights PV Design Guide（舟味 PV 设计参考手册）

[![macOS CI](https://github.com/JokesLin/arknights-pv-design-guide/actions/workflows/ci.yml/badge.svg)](https://github.com/JokesLin/arknights-pv-design-guide/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

面向《明日方舟》本家审美体系（2020–2026 七年全谱系）的**通用 PV / 动态平面设计参考手册**与开源辅助脚本。

本仓库在制作代码渲染同人 PV《循光入林》的过程中沉淀而来，刻意拆离了具体项目素材，做成一份**对人类设计师和 AI Agent 都低束缚、可按需跳读**的通用方法论参考。

## 为什么分为上下两半（面向 AI 协作设计）

把整份 200+ 行资料一股脑喂给 AI，模型往往会机械照搬旧活动名和固定色值。手册因此采用**两段式结构**：

- **上半部「核心指南（§1–§4）」**：默认必读。只讲审美法则、主创心法、通用段落地图与“伪舟味”翻车信号，不锁死字号、色值和模板，避免限制创意发挥。
- **下半部「按需参考库（R1–R6）」**：仅在需要查具体参数时跳读，包括：
  - `R1`：1080p 排版字号起点、8 类实测转场帧数光谱，以及 **AE / 前端（CSS·GSAP·Remotion）/ 剪映**三端参数对照表；
  - `R2`：12 组情绪色板与 5 种活动字标结构配方；
  - `R3`：外部透明 UI 资产入口、45 款推荐字体清单与档案馆查询接口；
  - `R4`：2020–2026 本家七年演进图鉴与母题回响索引；
  - `R5`：15+3 经典 PV 标杆的实测切镜速率、动态范围（DR）与声画瞬态对齐表；
  - `R6`：官方幕后杂谈、视频与拆解来源追溯。

## 仓库结构

```text
arknights-pv-design-guide/
├── docs/
│   └── arknights-pv-design-guide.md     # 《舟味 PV 设计参考手册》（通用版 v5）
├── tools/
│   └── extract_sourcehan_glyphs.swift   # macOS CoreText 矢量字形提取脚本（输出 SVG path JSON）
├── LICENSE                              # MIT（仅适用于本仓库原创文档与脚本）
└── README.md
```

## 附带工具：矢量字形提取脚本

做 Remotion / WebGL / SVG 逐字描边或字标动效时，不需要先把 `.otf/.ttf` 字体装进系统字体册，可直接用 macOS 原生 CoreText 提取归一化到 `0..100` 坐标系的 SVG 路径 JSON：

```bash
# 直接传入需要提取的字符
swift tools/extract_sourcehan_glyphs.swift \
  /path/to/SourceHanSansCN-Heavy.otf \
  ./glyph-paths.json \
  --text "循光入林部署就绪"

# 或从文本文件批量提取去重字符（加 --preserve-aspect 防窄字拉伸，加 --with-metrics 附带 em-box 字宽/步进信息）
swift tools/extract_sourcehan_glyphs.swift \
  /path/to/SourceHanSansCN-Heavy.otf \
  ./glyph-paths.json \
  --file ./titles.txt \
  --preserve-aspect --with-metrics
```

输出为按字符索引的归一化 `0..100` SVG `d` 路径 JSON，可直接喂给 `<svg viewBox="0 0 100 100"><path d="..." /></svg>` 做描边入场或粒子采样：

```json
{
  "0": "M50 0C78.1 0 100 22.3 100 50C100 77.7 78.1 100 50 100...",
  "A": "M43.2 0L56.8 0L100 100L81.4 100L71.2 74.6L28.8 74.6..."
}
```

## 版权与非商业免责声明

- 本仓库**不包含**任何《明日方舟》官方受版权保护的图片、立绘、UI 切图、音频/配乐或商业字体文件；仅收录原创整理的设计分析文档、公开外部参考链接以及原创脚本代码。
- 《明日方舟》及其相关商标、美术与音乐著作权均归 **鹰角网络（Hypergryph）** 及原权利人所有。文档内提及的第三方素材入口仅限学习与非商业同人二创参考，商用前请自行核验字体及资产授权。
- 本仓库内的原创文档与脚本代码基于 [MIT License](LICENSE) 开源。
