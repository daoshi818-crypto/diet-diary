# Diet Diary · 档位 A（悬浮磨砂玻璃 + UI 精修）工程交接规格书

> **致执行者（hygroden）**：本文档为已与产品方确认定稿的**可执行设计规格书（Implementation-Ready Handoff Spec）**。请严格按本文档的**架构边界、Token 数值、文件级改动清单与验收标准**分阶段实现，**严禁擅自改动既定页面骨架或引入本文档未约定的激进重构**。

---

## 0. 执行铁律（MUST / MUST NOT）

| 维度 | 必须做到（MUST） | 严禁触碰（MUST NOT） |
| :--- | :--- | :--- |
| **整体页面框架** | 保留首页、日记、趋势、个人、食物库的现有页面大框架与信息顺序，聚焦 UI 精修与档位 A 悬浮层磨砂玻璃质感 | 严禁重构页面路由结构、合并/删除既有核心卡片模块、改变用户肌肉记忆 |
| **食物库左侧分类栏** | `FoodCategoryRail` 在所有筛选态（全部/最近/收藏/自建）下**保持常驻** | 严禁在「最近」或其他标签下隐藏或收起左侧分类栏 |
| **食物库点击 `+` 交互** | 点击食物行或右侧 `+` **必须走克重/份量二次确认**（`showFoodQuantitySheet`），确认后才加入 `LogTray` | 严禁把点 `+` 改成静默按默认克重直接加入清单 |
| **「最近」筛选列表** | 保持 `RecentMealBloc` 现有逻辑不变，仅在 UI 层确保同名食物（如多款麦片）的**完整名称、品牌、包装/份量规格、基准热量与单位**在常驻侧边栏的窄列下完整显示、不截断 | 严禁改动 `RecentMealBloc` / Hive / DBO 数据结构，不要强行叠加历史克重字段 |
| **首页右下角快捷按钮** | **保留** `MainScreen` 的 `_homeQuickActions`（快捷记食物 / 快捷喝水），同步升级为**磨砂玻璃圆形按钮** | 严禁删除或合并 `_homeQuickActions` |
| **视觉克制** | 全程使用纯排版、线性矢量图标（Material Rounded Icons）与语义色标 | **严禁添加任何 Emoji**（食物 Emoji、状态 Emoji 均禁止） |
| **玻璃性能与降级** | 仅在悬浮层使用 `GlassSurface`，**单屏同时活跃的 `BackdropFilter` ≤ 2–3 个**；内容列表 100% 实底；高对比度自动降级为实底 | 严禁给滚动列表项或主内容卡片逐个加 `BackdropFilter`；严禁引入第三方液态折射 Shader 包 |
| **仓库规范 (`AGENTS.md`)** | 保留所有现有 `Semantics(identifier:)`；`Row` 标题用 `Expanded` + `AutoSizeText`/`maxLines: 1` + `ellipsis`；80 列 `just format`；不增新文案或仅改 `intl_en.arb` | 严禁删除/重命名现有 `Semantics(identifier:)`；严禁手改非英文 `intl_*.arb`；严禁编辑 `lib/generated/`；严禁把 AI 写入 commit `Co-authored-by` |

---

## 1. 视觉基建与核心组件规格（Phase 0）

### 1.1 扩展 `AppPalette`（`lib/core/styles/app_palette.dart`）

保留现有 `canvas`、`surface`、`surfaceMuted`、`border`、`shadow`、`accent`、`onAccent`、`carbsColor`、`fatColor`、`proteinColor`、`textStrong`、`textMuted` 以及 `withAccent()` / `readableOn()` 逻辑不变，**仅新增以下字段**（并在 `light` / `dark` / `withAccent()` 中透传）：

```dart
final Color surfaceSubtle; // 次级轻填充（弹窗内子块、分组浅底、常驻侧边栏底色）
final Color waterColor;    // 独立饮水语义色，与 proteinColor 彻底区分
```

精确色值（已校准 WCAG AA 对比度）：

| 字段 | `AppPalette.light` | `AppPalette.dark` |
| :--- | :--- | :--- |
| `surfaceSubtle` | `Color(0xFFF3EFE7)` | `Color(0xFF2B2925)` |
| `waterColor` | `Color(0xFF2B8CE6)` | `Color(0xFF64B5F6)` |

同时提供便捷 getter（供 `GlassSurface` 统一读取，跟随 `accent` 动态微着底）：
- `Color get water => waterColor;`
- `Color glassFill({double opacity = 0.78})`:
  - Light: `Color.lerp(surface, accent, 0.04)!.withValues(alpha: opacity)`
  - Dark: `Color.lerp(surface, accent, 0.06)!.withValues(alpha: opacity)`
- `Color get glassBorder`:
  - Light: `Color(0x18403A2E)`（柔和细外框，配合内部顶边高光）
  - Dark: `Color(0x22FFFFFF)`
- `Color get glassTopHighlight`:
  - Light: `Color(0xEBFFFFFF)`（92% 白，顶部 1px 微高光）
  - Dark: `Color(0x2EFFFFFF)`（18% 白，顶部 1px 微高光）

调整 `colorScheme` getter 内的 surface 阶梯（保持其余角色不变）：
- `surfaceContainerLowest: canvas`
- `surfaceContainerLow: surfaceSubtle`
- `surfaceContainer: surfaceSubtle`
- `surfaceContainerHigh: surfaceMuted`
- `surfaceContainerHighest: surfaceMuted`

> 提醒：`AppPalette` 在部分页面被直接写成 `isDark ? AppPalette.dark : AppPalette.light` 而未读 `Theme.of(context).colorScheme.primary`。在 `GlassSurface` 与新改动的组件里，**强调色必须读取 `Theme.of(context).colorScheme.primary`**，以保证自定义 Accent Color 与 Material You 生效。

---

### 1.2 排版与等宽数字（`lib/core/styles/app_theme.dart`）

1. 在 `appTextTheme(AppPalette p)` 的内部 helper `s(...)` 中：
   - 保留 `fontFamily: 'Nunito'`。
   - 增加 `height: 1.32`（用于 `bodyLarge` / `bodyMedium` / `bodySmall`）改善中英文混排呼吸感；标题类不强行加过高行高，避免破坏既有 `AutoSizeText` 计算。
2. 暴露一个全局常量供所有数据数字复用（不强行全局替换普通文字）：
   ```dart
   const List<FontFeature> kTabularFigures = [FontFeature.tabularFigures()];
   ```
   应用位置：首页热量环中心数字、已摄入/运动消耗数字、宏观营养素克数、食物库热量与克重、待记托盘总热量、趋势页均值数字。

---

### 1.3 `AppCard` 三级层级（`lib/core/presentation/widgets/app_card.dart`）

新增枚举与可选参数（默认 `AppCardVariant.elevated`，**100% 向后兼容所有既有调用方**）：

```dart
enum AppCardVariant {
  /// 主角卡片：细描边 + 克制柔影（blurRadius: 14, offset: Offset(0, 4)）
  elevated,
  /// 列表与分组卡片：仅 1px 细描边，无阴影，大幅减少多卡堆叠的视觉噪音
  outlined,
  /// 轻填充子块：surfaceSubtle 底色，无描边、无阴影
  filled,
}
```

- `elevated`：`color ?? palette.surface`，`border` 按 `bordered` 控制，`boxShadow: [BoxShadow(color: palette.shadow, blurRadius: 14, offset: const Offset(0, 4))]`（从原来的 `blurRadius: 18, offset: (0, 6)` 收敛得更轻盈）。
- `outlined`：`color ?? palette.surface`，`border: Border.all(color: palette.border, width: Dimens.hairline)`，`boxShadow: null`。
- `filled`：`color ?? palette.surfaceSubtle`，`border: null`，`boxShadow: null`。
- 保留原有的 `Material(color: Colors.transparent, borderRadius: radius, clipBehavior: Clip.antiAlias, child: Padding(...))` 内部裁剪结构（**切勿把 `padding` 移回 `Container`**，见原文件 L49–L61 注释）。

---

### 1.4 新建通用组件 `GlassSurface`（`lib/core/presentation/widgets/glass_surface.dart`）

档位 A 的核心基础设施，统一封装磨砂玻璃渲染、动态强调色微着底、顶部高光与无障碍自动降级：

```dart
enum GlassIntensity {
  /// 顶部栏吸顶：sigma 14, opacity 0.80
  subtle,
  /// 悬浮底栏 / 底部待记托盘 / 快捷圆钮：sigma 18, opacity 0.78
  regular,
  /// 底部弹窗与抽屉：sigma 24, opacity 0.86
  sheet,
}

class GlassSurface extends StatelessWidget {
  final Widget child;
  final GlassIntensity intensity;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool showShadow;
  final bool showTopHighlight;

  const GlassSurface({
    super.key,
    required this.child,
    this.intensity = GlassIntensity.regular,
    this.borderRadius = Dimens.borderRadiusL,
    this.padding,
    this.showShadow = true,
    this.showTopHighlight = true,
  });
}
```

实现要点：
1. **自动降级**：检测 `MediaQuery.highContrastOf(context)` 为 `true` 时，跳过 `BackdropFilter`，直接渲染实底 `palette.surface` + `1px` `palette.border`，保证高对比无障碍模式下文字 100% 清晰。
2. **标准渲染链路**：
   - 外层 `DecoratedBox` 负责悬浮柔和投影（`showShadow` 为 true 时：浅色 `0 10px 26px rgba(43,42,39,0.11)`，深色 `0 12px 28px rgba(0,0,0,0.42)`）。
   - 内层 `ClipRRect(borderRadius: borderRadius)` 包裹 `BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma))`。
   - 内部 `DecoratedBox` 绘制：
     - 柔和半透明填充（用当前 `Theme.of(context).colorScheme.primary` 做 4%–6% 微调色，遵循 `AppPalette.glassFill`）。
     - `1px` `palette.glassBorder` 外框。
     - 若 `showTopHighlight == true`，可用线性渐变或顶部 1px 柔和内高光条模拟 Android 17 / 液态玻璃的顶部反光边缘。
   - 内部嵌套 `Material(color: Colors.transparent, child: Padding(padding: padding ?? EdgeInsets.zero, child: child))`，保证子级 `InkWell`/`IconButton` 水波纹正确绘制在玻璃层上并被圆角裁剪。
3. **批量共享规则**：导航栏里的多个按钮、托盘里的多个控件**必须共享外层同一个 `GlassSurface`**，绝不能给每个子按钮各自套一个 `BackdropFilter`。

---

## 2. 重点模块：食物库录入界面精修与「最近」份量截断修复（Phase 1）

### 2.1 `FoodCategoryRail` —— 保持常驻，视觉升级（`lib/features/add_meal/presentation/widgets/food_category_browser.dart`）

- **位置**：`FoodCategoryRail`（L7–L82）。
- **必须保持**：
  - 在 `AddMealScreen` 中只要 `_catalog != null` 就**始终常驻显示**（无论当前选「全部」「最近」「收藏」还是「自建」）。
  - 保留 `Semantics(identifier: 'food-category-rail')` 与每个分类项的 `Semantics(selected: active)`。
- **视觉美化**：
  - 宽度由 `76` 微调为 `70`（给右侧食物区多出 `6dp` 宝贵宽度，且 2–4 字中文分类仍单行/舒适显示）。
  - 外底色由厚重的 `palette.surfaceMuted` 改为更清爽的 `palette.surfaceSubtle`，右侧加一条 `BorderDirectional(end: BorderSide(color: palette.border, width: Dimens.hairline))`。
  - 选中项改用**圆角胶囊高亮**：`Padding(horizontal: 6, vertical: 2)` + `Container` 圆角 `Dimens.radiusS`（14），选中时填充 `accent.withValues(alpha: 0.13)`，文字 `accent` + `FontWeight.w700`；未选中透明底 + `palette.textMuted` + `FontWeight.w500`；取消原来的硬白切块和直角左竖线。

---

### 2.2 `MealItemCard` —— 彻底修复「最近」筛选份量显示不全 + 去阴影减噪（`lib/features/add_meal/presentation/widgets/meal_item_card.dart`）

- **问题定位**：
  - 当前 `compact == true`（L57–L138，常驻侧边栏存在时启用）存在三个痛点：
    1. 热量/单位行使用 `Text.rich(..., maxLines: 1, overflow: TextOverflow.ellipsis)`，在 `70dp` 常驻侧边栏 + `48dp` 右侧 `+` 按钮挤压下极易被截断成 `...`。
    2. `compact == true` 分支**完全没有展示 `packageQuantity` / 包装份量规格**（而非紧凑模式 L180–L187 却展示了 `MealValueUnitText`），导致用户在「最近」里搜“麦片”等同名多规格食物时，无法区分不同品牌/包装/份量规格。
    3. 每张卡片都套了默认 `elevated` 重阴影，在窄列下显得非常拥挤杂乱。
- **具体修改规格（`compact == true` 分支，L57–L138）**：
  1. **卡片降噪与空间释放**：
     - `AppCard` 传入 `variant: AppCardVariant.outlined`、`borderRadius: Dimens.radiusM`（20）。
     - 卡片内边距调整为 `EdgeInsets.fromLTRB(12, 10, 4, 10)`，外边距 `EdgeInsets.symmetric(vertical: 4, horizontal: 6)`（确保与左侧分割线及屏幕右边缘有呼吸感）。
  2. **完整、防截断的身份与份量排版（专门解决同名食物辨识与「最近」份量截断）**：
     - **第 1 行（食物名）**：保留 `Text(mealEntity.name ?? '?', maxLines: 2, overflow: TextOverflow.ellipsis)`，`titleSmall` + `w700` + `palette.textStrong`。
     - **第 2 行（品牌 + 包装/份量规格，可自然换行）**：
       - 只要 `mealEntity.brands` 非空 或 `packageQuantity != null`（注意按既有规则处理 `local_` 来源或统一在有有效份量时展示），使用 **`Wrap(spacing: 6, runSpacing: 2)`** 展示：
         - 品牌名：`Text(mealEntity.brands!.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: bodySmall muted)`
         - 包装/规格份量（若存在 `packageQuantity != null`）：用轻量胶囊或清晰文本展示完整 `MealValueUnitText`（例如 `500 g`、`350 ml`、`1 袋`），**不得被强行压成单行截断**。
     - **第 3 行（热量 + 单位 + 生熟重说明，使用 `Wrap` 彻底禁止截断）**：
       - **移除 `maxLines: 1` 硬截断**，改为 `Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center)`：
         - 热量数值：`EnergyDisplay.formatWithUnit(context, energy)`（加粗 `w700`，`palette.textStrong`，启用 `kTabularFigures`）
         - 基准单位：`'/ 100 ${mealEntity.isLiquid ? s.milliliterUnit : s.gramUnit}'`（`bodySmall`，`palette.textMuted`）
         - 生熟重标签（若 `foodWeightBasisLabel(s, mealEntity.name)` 非空）：以极简浅底微标（`palette.surfaceSubtle`，圆角 6，`padding: symmetric(horizontal: 6, vertical: 1)`）显示，避免与热量挤在一起被截断。
         - 若食物是食谱（`mealEntity.source == MealSourceEntity.recipe`），同样作为微标放进 `Wrap`。
  3. **右侧 `+` 按钮保持强制克重确认**：
     - 保持 `Semantics(identifier: 'meal-item-add')` 与 `48x48` 最小触控区不变。
     - `onPressed` 保持 `onQuickAdd ?? () => _onItemPressed(context)`（在 `AddMealScreen` 中已绑定 `_onQuickAddToTray` → `showFoodQuantitySheet`，**严禁改为直接入托盘**）。
     - 视觉精修：改为柔和圆形浅底按钮（`IconButton.filledTonal` 风格，背景 `accent.withValues(alpha: 0.12)`，图标 `Icons.add_rounded`，前景色 `accent`，视觉尺寸 `36x36` 居中于 `48x48` 触控热区内）。
  4. **非紧凑分支（`compact == false`，L139–L273）**：同样将 `AppCard` 切为 `AppCardVariant.outlined`，热量数字应用 `kTabularFigures`。

---

### 2.3 顶部控件精修（保留全部功能与标识）

1. **`MealSearchBar`（`lib/features/add_meal/presentation/widgets/meal_search_bar.dart`）**：
   - 输入框 `fillColor`：浅色使用 `palette.surface`（配 `1px` `palette.border`），深色使用 `palette.surfaceSubtle`，比原先 `surfaceMuted` 更通透清晰。
   - 保留右侧搜索提交按钮（`Semantics(identifier: 'meal-search-submit')`），将其尺寸收得与 `compact` 输入框高度对齐，圆角统一为 `Dimens.borderRadiusL`（或圆形 `CircleBorder`），减少突兀的方正感。
2. **`AddFoodMethodTiles`（`lib/features/add_meal/presentation/widgets/add_food_methods.dart`）**：
   - 保留原有全部方法入口与全部 `Semantics(identifier:)`。
   - `_MethodTile` 背景由 `palette.surfaceMuted` 改为 `palette.surfaceSubtle`，边框保持极细 `palette.border`，图标着 `Theme.of(context).colorScheme.primary`，视觉更轻盈。
3. **来源筛选 Chips（`AddMealScreen._buildSourceChips`，L754–L799）**：
   - 选中态改为 `accent` 底 + `onPrimary` 字（或 `accent` 14% 浅底 + `accent` 粗字 + `1px` `accent` 边框），与未选中 `surfaceSubtle` 拉开一眼可辨的对比度。

---

### 2.4 底部待记托盘 `LogTray` 升级为档位 A 悬浮磨砂玻璃（`lib/features/add_meal/presentation/add_meal_screen.dart`）

- **改动位置**：`AddMealScreen._buildScaffold`（L301–L308）与 `_buildTrayFooter()`（L415–L570）。
- **实现方式**：
  - 将 `Scaffold` 的 `body` 改为 `Stack`（或保持 `bottomNavigationBar` 为 `null`、`extendBody: true` 并将悬浮托盘用 `Positioned(left: 12, right: 12, bottom: ...)` 叠放于列表上方），同时给食物列表和左侧分类栏的底部加上对应的动态 `bottomPadding`（约 `88dp`），使食物列表滚动时**真实穿过玻璃托盘背后**！
  - 注意键盘弹出适配：托盘底部偏移遵循 `MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom + 8`。
  - 使用单个 `GlassSurface(intensity: GlassIntensity.regular, borderRadius: Dimens.borderRadiusL)` 包裹整个 `_buildTrayFooter()`（包括展开时的 `_trayList` 清单区域与底部的「待记录清单 + 记录按钮」栏，整个托盘共享 **1 次** `BackdropFilter`）。
  - 保留所有既有 `Semantics(identifier:)`：`add-meal-review-tray`、`food-tray-collapse`、`food-tray-save-recipe`、`food-tray-view-all`、`add-meal-tray-clear`、`add-meal-tray-list` 等。
  - 在收起态的托盘副标题（热量下方或同行），用等宽数字展示总热量；若空间充足且 `_logTray` 非空，可保持简洁清晰，不溢出。

---

### 2.5 全局弹窗与份量输入面板玻璃化（一次改动惠及全 App）

1. **`AppModalSheet`（`lib/core/presentation/widgets/app_modal_sheet.dart`）**：
   - L46–L64：将内部 `Material(color: colors.surface, borderRadius: BorderRadius.circular(24), ...)` 替换为 `GlassSurface(intensity: GlassIntensity.sheet, borderRadius: BorderRadius.circular(26), padding: EdgeInsets.zero, child: ...)`（保留 `panelKey` 挂在 `GlassSurface` 或内层 `Material` 上，确保既有 Widget Test 通过）。
   - L70–L80：底部独立的关闭圆钮也改为轻磨砂圆形底（或半透明高对比底），保留 `closeIdentifier ?? '$identifier-close'`。
   - **自动覆盖**：`FoodQuantityDialog`（份量/克重二次输入面板）、`AddItemBottomSheet`（录入中心）、`AddFoodMethodTiles` AI 选择抽屉等全部自动升级为档位 A 磨砂玻璃弹窗。
2. **`FloatingCardPanel`（`lib/core/presentation/widgets/floating_card_panel.dart`）**：
   - 同样将 L28–L36 的实底 `Material` 替换为 `GlassSurface(intensity: GlassIntensity.sheet, borderRadius: Dimens.borderRadiusXL)`，保留 `closeIdentifier`。
3. **`FoodQuantityDialog`（`lib/core/presentation/widgets/food_quantity_dialog.dart`）**：
   - 保持全部克重输入、单位切换、快捷份量逻辑不变；确保克重输入框与实时热量/营养素数字启用 `kTabularFigures`，并在透明玻璃底板上拥有清晰实底输入区（`palette.surface`）以保证对比度。

---

## 3. 主导航与首页右下角玻璃圆钮升级（Phase 2）

### 3.1 `MainScreen` 底部悬浮磨砂胶囊导航栏（`lib/core/presentation/main_screen.dart`）

- **大框架保持不变**：依然是 **4 个导航项（`nav-home`、`nav-diary`、`nav-trends`、`nav-you`）+ 居中 `+` 按钮（`fab-add-item`）**，顺序、图标语义、全部 `Semantics(identifier:)` 完全保留。
- **档位 A 升级**：
  - `Scaffold` 启用 `extendBody: true`。
  - 底部导航不再用贴边实白 `BottomAppBar`，改为 `SafeArea(top: false, child: Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 8), child: GlassSurface(intensity: GlassIntensity.regular, borderRadius: BorderRadius.circular(28), ...)))`，整条导航栏共享 **1 次** `BackdropFilter`。
  - `_NavItem` 选中态：给图标区或整体增加柔和圆角胶囊底色 `Theme.of(context).colorScheme.primary.withValues(alpha: 0.13)`，选中色为主色，未选中为 `palette.textMuted`，大字体下高度自适应不溢出（保留原有 `textScaler` 高度补偿思路）。
  - 居中 `_addButton`：圆形或圆角 `22dp` 主色按钮，加顶部细微高光与柔和主色投影（`accent.withValues(alpha: 0.30)`），不叠额外 `BackdropFilter`。
  - 各主 Tab 页面（`HomePage`、`DiaryPage`、`TrendsPage`、`ProfilePage`）的 `ListView` 底部 `padding` 统一确保留出至少 `96dp`（首页需计入 `_homeQuickActions` 高度），防止最后一条内容被悬浮底栏遮挡。

### 3.2 保留并升级 `_homeQuickActions` 为磨砂玻璃圆钮（`lib/core/presentation/main_screen.dart` L242–L298）

- **产品方已明确拍板：必须保留这两个右下角快捷按钮**（`home-quick-food`、`home-quick-water`）。
- **升级规格**：
  - 保留 `Semantics(identifier: id)`、`_quickActionSize = 48.0` 触控区、点击回调 `_openFood` / `_openWater` 与位置不变。
  - 将内部 `Container`（L278–L294）升级为 `GlassSurface(intensity: GlassIntensity.regular, borderRadius: BorderRadius.circular(20), showTopHighlight: true)` 包裹 `40x40` 圆形玻璃钮，图标颜色：
    - `home-quick-food`：`Theme.of(context).colorScheme.primary`
    - `home-quick-water`：`palette.waterColor`（与饮水语义色统一）
  - **性能优化**：可将两个按钮垂直放进**同一个胶囊形 `GlassSurface` 容器**内（上下两个按钮用极细横线分隔，类似 Android 17 的音量条胶囊），既更精致又把 2 次 `BackdropFilter` 合并成 **1 次**。

### 3.3 `AddItemBottomSheet` 与顶部栏微调

- **`AddItemBottomSheet`（`lib/core/presentation/widgets/add_item_bottom_sheet.dart`）**：
  - 保持现有 6 宫格 + 底部运动/食谱按钮大结构不变，保留全部 `Semantics(identifier:)`。
  - `_entry` 卡片改用 `AppCardVariant.filled`（底色在玻璃弹窗内用 `palette.surface.withValues(alpha: 0.72)` + `1px` `palette.border`），图标放进 `36x36` 柔和主色浅底圆形容器中（饮水入口用 `palette.waterColor`），观感立显精致。
- **`HomeAppbar` & `MainAppbar`**：
  - 保持简洁，标题样式统一、行内标题防溢出不变；如需顶部滚动通透感，可在后续或 `AppBarTheme` 中微调 `scrolledUnderElevation: 0` 与轻底色，避免引入多余复杂度。

---

## 4. 首页 / 日记 / 趋势 / 个人页视觉精修（Phase 3）

在不改变任何模块布局骨架的前提下，完成全 App 的卡片降噪、饮水语义色统一与数字对齐：

1. **首页仪表盘（`lib/features/home/presentation/widgets/dashboard_widget.dart`）**
   - 主热量圆环卡保持 `AppCardVariant.elevated`（全场唯一视觉主角）。
   - 下方的目标/赤字条（`home-edit-goals`）与 3 个 `_MacroTile` 切为 `AppCardVariant.outlined`（去厚阴影）。
   - `AnimatedFlipCounter`、`_MiniStat` 数值、`_MacroTile` 克数全部加上 `fontFeatures: kTabularFigures`。
2. **首页饮水与体重胶囊（`quick_water_widget.dart`、`quick_weight_widget.dart`）**
   - `QuickWaterWidget`：
     - L60 图标颜色从 `palette.protein` 改为 **`palette.waterColor`**。
     - 在胶囊 `Container` 内增加 `ClipRRect` + `Stack`，底层绘制随 `(waterMlToday / waterGoalMl).clamp(0.0, 1.0)` 动态宽度的水蓝色柔和进度填充层（`palette.waterColor.withValues(alpha: isDark ? 0.22 : 0.14)`），数字启用 `kTabularFigures`。
   - `QuickWeightWidget`：保持结构与 `home-weight-chip` 不变，数字启用 `kTabularFigures`。
3. **餐次食物卡片（`lib/core/presentation/widgets/intake_card.dart`）**
   - L84 `AppCard` 切为 `AppCardVariant.outlined`（告别每条食物拖着厚重阴影）。
   - 热量与宏观数值启用 `kTabularFigures`。
   - 保持所有 `Semantics(identifier:)` 与现有操作菜单完全不变。
4. **日记页（`lib/features/diary/diary_page.dart`）**
   - `diary-jump-today` 图标按钮（L143–L151）视觉精修为柔和圆角浅底按钮（保留原 `Semantics(identifier: 'diary-jump-today')`），`ListView` 底部留白适配悬浮底栏。
5. **趋势页（`lib/features/trends/presentation/trends_page.dart`）**
   - `_WaterTrendCard`（L380）：颜色从 `palette.proteinColor` 改为 **`palette.waterColor`**，全 App 饮水色彻底统一。
   - `_StreakCard` 及辅助卡片切为 `AppCardVariant.outlined`，核心图表卡保持 `AppCardVariant.elevated`，底部留白适配悬浮底栏。
6. **个人与设置分组（`lib/core/presentation/widgets/section_group.dart`）**
   - L64 `AppCard` 切为 `AppCardVariant.outlined`，长列表设置页更清爽。

---

## 5. 不可破坏的 `Semantics(identifier:)` 保护清单

执行过程中以下高频测试标识**严禁修改或删除**（非完整清单，改动涉及的任意文件均须逐一核对保留）：

- 主导航与首页：`nav-home`、`nav-diary`、`nav-trends`、`nav-you`、`fab-add-item`、`home-quick-food`、`home-quick-water`、`home-kcal-gauge`、`home-edit-goals`、`home-water-chip`、`home-weight-chip`、`home-macro-carbs`、`home-macro-fat`、`home-macro-protein`、`intake-item-menu`、`intake-section-add`、`intake-section-menu`
- 录入弹窗：`logging-hub`、`logging-record-meal`、`logging-record-water`、`logging-nutrition-label`、`logging-food-library`、`logging-ai-photo`、`logging-ai-describe`、`add-item-activity`、`add-item-recipes`
- 食物库录入页：`food-category-rail`、`meal-search-field`、`meal-search-submit`、`add-meal-method-barcode`、`add-meal-method-local-batch`、`add-meal-method-ai`、`add-meal-source-favourites`、`add-meal-source-custom`、`meal-item-add`、`add-meal-review-tray`、`add-meal-tray-list`、`add-meal-tray-clear`、`food-tray-collapse`、`food-tray-save-recipe`、`food-tray-view-all`
- 日记与趋势：`diary-jump-today`、`trends-range-selector`

---

## 6. 交付与验收命令（每阶段必须全部通过）

每个 Phase 完成后，执行者必须按顺序运行以下检查并确保全绿：

```sh
# 1. 代码格式化检查（80 列，不触碰 lib/generated/）
just format

# 2. 静态分析（零 warning / 零 error）
flutter analyze

# 3. 如有改动 intl_en.arb（本方案预计无需改动文案），验证 l10n
just check_l10n

# 4. 全量测试
just test
```

### 必须补充的单元测试 / Widget 测试
1. **`test/widget_test/glass_surface_test.dart`**：
   - 默认模式渲染 `BackdropFilter`；
   - `MediaQuery(data: MediaQueryData(highContrast: true))` 下自动降级、不渲染 `BackdropFilter`。
2. **`test/widget_test/meal_item_card_compact_test.dart`**：
   - 在 `width: 260` + `TextScaler.linear(1.5)` 下渲染包含长名称、品牌、包装份量规格、热量/单位与生熟重标签的 `MealItemCard(compact: true)`，验证**无溢出异常**且全部份量/品牌/热量文本均完整渲染。
3. **回归确认（既有测试 + 补测）**：
   - 食物库在「最近」标签下 `food-category-rail` 依然存在且可见；
   - 点击 `meal-item-add` 仍弹出 `FoodQuantityDialog` 而非直接写入 `LogTray`；
   - 首页 `home-quick-food` 与 `home-quick-water` 仍存在且可正常点击触发。

---

## 7. Commit 建议

按 Phase 分 4 个独立 commit（遵循 Conventional Commits，**不附带任何 AI Co-authored-by trailer**）：
1. `feat(ui): add GlassSurface, AppCard variants, and water palette token`
2. `feat(add-meal): polish food library UI, glass tray, and fix compact portion truncation`
3. `feat(nav): upgrade bottom bar, quick actions, and modal sheets to frosted glass`
4. `style(ui): refine cards, hydration progress chip, and tabular numerals across tabs`
