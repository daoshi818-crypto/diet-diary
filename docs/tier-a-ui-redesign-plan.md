# Diet Diary · 全链路 UI 精修与多单位/营养归百工程执行规格书（Codex 交接 & Antigravity 审查基准）

> **致执行者（Codex）**：本文档与同目录可交互基准预览 [`docs/tier-a-ui-preview.html`](./tier-a-ui-preview.html) 共同构成**唯一真值源（Single Source of Truth）**。请基于当前 `main` 分支最新提交（`176770e`）分阶段精确落地。完成后将由 **Antigravity** 对照本文档末尾的 `AC-*` 验收矩阵与自动化测试逐条审查。

---

## 0. 全局硬约束（MUST / MUST NOT）

1. **零可爱 Emoji**：全仓 UI（首页、食物库、弹窗、AI 识别、营养成分表、日记、趋势）**严禁使用任何 Emoji**，统一使用克制的线性矢量图标（Material Rounded Icons）与语义色圆点。
2. **食物库左侧分类栏常驻**：`FoodCategoryRail` 在所有来源筛选（`最近 / 收藏 / 自建 / 全部`）下**全程常驻在左侧**，严禁隐藏或折叠。
3. **食物库双交互严格分流**：
   - **点击右侧 `+`（`meal-item-add`）**：弹出磨砂玻璃快速份量弹窗（`showFoodQuantitySheet` -> `FoodQuantityDialog`），确认后加入 `LogTray`。
   - **点击食物卡片主体**：`Navigator.pushNamed(NavigationOptions.mealDetailRoute)` 进入独立食物登记详情页（`MealDetailScreen`）。
4. **计量单位三态全覆盖（`份量 | g | ml`）+ 多规格与自建单位**：
   - 快速登记弹窗（`FoodQuantityDialog`）与独立食物详情页（`MealDetailScreen`）均须支持 **`份量`、`g`、`ml` 三种计量模式自由切换**（不得只支持 `g`；固态与液态食物均允许在 `份量 / g / ml` 三者间切换，固态与液态互切按 `1 g ≈ 1 ml` 密度兜底折算，选 `份量` 时按所选规格 `gramWeight` × 数量折算）。
   - 在 `份量` 模式下支持选择食物库多规格（如鸡蛋的 `小个 / 中个 / 大个`，饮品的 `中杯 / 大杯`）并填入**几个**（支持小数如 `0.5`、`1.5` 及步进按钮），同时允许点击 **`+ 增加单位`** 新增自定义份量单位（持久化至 `FoodEntryPreferences`）以及删除自建单位。
5. **【核心业务铁律】极简模式与复杂模式统一默认 `100g`（液态 `100ml`）+ 支持手动填写计算基准自动归百**：
   - 在增加/修改食物页面（`EditMealScreen`），**无论处于极简模式（`CustomMealFormMode.simple`）还是复杂模式（`CustomMealFormMode.advanced`）**，营养成分默认计算基准**一律为 `100`（`100 g` 或 `100 ml`）**！
   - **两种模式均开放手动修改「营养成分表计算基准」**（默认预填 `"100"`，提供 `100 / 30 / 50` 快捷胶囊并支持手动输入任意正数，如包装营养成分表按 **`30 g`** 标注，用户直接将基准填为 `30` 并照抄 `30 g` 对应的热量与营养素）。
   - **实时预览 + 入库强制自动折算为 `100 g / 100 ml`**：当计算基准 `baseQty != 100` 时，界面实时展示折算后的每 `100 g/ml` 预览值；点击保存时，极简模式与复杂模式**统一通过 `factorTo100gFromBase(baseQty) = 100 / baseQty` 归一化后写入 `MealNutrimentsEntity` 的 `*100` 字段**（严禁再把极简模式当作不缩放的单份直接硬塞 `"100"` 跳过基准计算）。若用户填写了非 `100` 的计算基准（如 `30 g`）且未填单份克重，自动将 `servingQuantity` 设为该基准值（`30`），方便后续按 `1 份 (30 g)` 登记。
6. **保留首页右下角快捷胶囊**：保留 `MainScreen._homeQuickActions`（`home-quick-food`、`home-quick-water`），合并进单个垂直磨砂玻璃胶囊容器。
7. **遵守仓库规范（`AGENTS.md`）**：
   - 保留全部既有 `Semantics(identifier:)`；位于 `Expanded` 等贪婪父级下的按钮语义节点必须加 `container: true`。
   - `Row` 内标题使用 `Expanded` + `AutoSizeText`/`Text(maxLines: 1, overflow: TextOverflow.ellipsis)`，严禁与 `Spacer()` 抢宽度。
   - 新增文案**仅改 `lib/l10n/intl_en.arb`** 并运行 `just gen_l10n`（先检索复用既有 key，严禁手改其他 `intl_*.arb`，严禁手改 `lib/generated/`）。
   - 代码格式化遵循默认 80 列（`just format`）；Git 提交使用 Conventional Commits，**严禁包含任何 AI `Co-authored-by` trailer**。

---

## 1. 阶段一：真实透光磨砂玻璃与环境光基建（解决“像实心灰白块”的根因）

当前 `main`（`176770e`）已存在初版 `GlassSurface`，但因不透明度偏高（`0.78–0.86`）且背后是纯平 `#F7F4EF` 画布、顶栏未透底，视觉上缺乏通透感。按以下参数精确升级：

### 1.1 新建 `AmbientCanvas`（`lib/core/presentation/widgets/ambient_canvas.dart`）
- 包裹主屏幕与核心二级页的画布背景，在顶部绘制柔和径向主色微光晕，使顶部/底部磨砂栏滚过内容时具备微妙光影层次；`MediaQuery.highContrastOf(context) == true` 时直接返回纯色 `palette.canvas`。
  - Light：中心 `Alignment(0, -1.08)`，`radius: 1.15`，`[accent.withValues(alpha: 0.13), accent.withValues(alpha: 0.03), Colors.transparent]` 叠在 `palette.canvas` 上。
  - Dark：`alpha: 0.19` -> `0.05` -> `Colors.transparent` 叠在 `palette.canvas` 上。

### 1.2 升级 `GlassSurface`（`lib/core/presentation/widgets/glass_surface.dart`）
- 保持构造函数签名与 `GlassIntensity { subtle, regular, sheet }` 兼容：
  - `subtle`（吸顶 AppBar）：`sigma = 16`, 纵向线性渐变 `topAlpha = 0.58 (Light) / 0.56 (Dark)` -> `bottomAlpha = 0.72 (Light) / 0.70 (Dark)`。
  - `regular`（悬浮底栏 / 待记托盘 / 右下角快捷胶囊）：`sigma = 22`, `topAlpha = 0.60 / 0.56` -> `bottomAlpha = 0.76 / 0.74`。
  - `sheet`（底部模态弹窗）：`sigma = 28`, `topAlpha = 0.78 / 0.74` -> `bottomAlpha = 0.90 / 0.88`。
- `BackdropFilter` 指定 `ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp)` 防止边缘采样黑边。
- 保留顶部 `1.25px` 镜面高光弧线（`_GlassTopHighlightPainter`），高对比度模式下自动跳过 `BackdropFilter` 渲染实底 `palette.surface` + `1px palette.border`。
- **注意同步更新单测**：`test/widget_test/glass_surface_test.dart` 中原本断言内层 `BoxDecoration.color == expectedFill`，改用 `LinearGradient` 后请同步更新测试断言校验 `decoration.gradient is LinearGradient` 及高对比度实底降级。

### 1.3 顶栏磨砂化（`HomeAppbar` & `MainAppbar`）与主壳层（`MainScreen`）
- `lib/core/presentation/widgets/home_appbar.dart`：
  - `backgroundColor: Colors.transparent`、`elevation: 0`、`scrolledUnderElevation: 0`。
  - `flexibleSpace` 使用 `GlassSurface(intensity: GlassIntensity.subtle, borderRadius: BorderRadius.zero, showShadow: false)`。
  - 左侧展示品牌圆标/Logo + 两行标题（主行「今天」（或对应日期语义）`titleMedium w800`，副行格式化月日星期 `labelSmall textMuted`）；右侧保留/提供圆形扫码快捷入口按钮（`36x36` 实底细框圆钮）与原有调试菜单（debug 模式下）。
- `lib/core/presentation/widgets/main_appbar.dart`：同样使用 `GlassSurface(intensity: GlassIntensity.subtle, borderRadius: BorderRadius.zero, showShadow: false)`，标题左侧图标包裹 `34x34` 圆角 `10dp` 浅主色徽章（`accent.withValues(alpha: 0.12)`）。
- `lib/core/presentation/main_screen.dart`：
  - 外层包裹 `AmbientCanvas`；非 Demo 横幅态下 `extendBodyBehindAppBar: true`、`extendBody: true`，各主 Tab `ListView` 顶部 `padding` 补齐 `MediaQuery.paddingOf(context).top + kToolbarHeight + 12`。
  - 居中 `+` 按钮（`fab-add-item`）使用 `50x50` 圆形主色微渐变 + `1.2px` 白色半透明内圈描边 + 柔和主色投影。
  - `_homeQuickActions`（`home-quick-food`、`home-quick-water`）合并进同一个垂直 `GlassSurface(intensity: GlassIntensity.regular, borderRadius: BorderRadius.circular(26))` 胶囊内，中间以 `24x1px` `palette.border` 分隔，减少一次 `BackdropFilter`。
- `lib/core/presentation/widgets/app_modal_sheet.dart`：顶部内嵌 `36x4dp` 圆角拖拽指示条（`textMuted.withValues(alpha: 0.30)`）。

---

## 2. 阶段二：首页格局重构（对齐确认版预览 Screen 1）

对照 `docs/tier-a-ui-preview.html` 的 **「1. 首页」**：

### 2.1 页面模块顺序（`lib/features/home/home_page.dart`）
1. **第 1 块：单卡合一 Hero 卡片（`DashboardWidget`）**
2. **第 2 块：双捷并排卡片（`QuickWaterWidget` 在左 / `QuickWeightWidget` 在右，或响应式两列 `Row` 在超窄屏/超大字号下自动退化为纵向堆叠）**
3. **第 3 块：低热量安全提示卡（条件渲染，保持原逻辑）+ 四餐分组卡片（`IntakeVerticalList`）**

> **测试同步提醒**：`test/features/home/presentation/home_page_layout_test.dart`（约 L458–463）原先断言饮水卡片位于 `DashboardWidget` 上方；调整为「Hero 在上、饮水/体重双卡在下」后，请将该测试断言更新为验证 `DashboardWidget.bottom <= QuickWaterWidget.top`，保持布局防溢出测试有效。

### 2.2 合一 Hero 卡片（`lib/features/home/presentation/widgets/dashboard_widget.dart`）
- 整张卡片采用单个 `AppCard(variant: AppCardVariant.elevated, borderRadius: 26)`：
  - **顶栏行**：左侧标题（如今日能量预算，`labelMedium w700 textMuted`），右侧目标调节胶囊按钮（`Semantics(identifier: 'home-edit-goals')`，浅主色底 `accent.withValues(alpha: 0.12)`，展示赤字/盈余文案 + `Icons.tune_rounded`）。
  - **中部核心行**：左侧「已摄入 + 目标值」、中央 `CircularPercentIndicator` 热量圆环（中心等宽大字展示剩余 kcal）、右侧「运动消耗 + 总消耗」，数字全部启用 `kTabularFigures`。
  - **底部分割与三列宏量条**：上方 `1px palette.border` 分割线，下方三等分列展示**碳水 / 脂肪 / 蛋白质**（每列顶部名称 + 剩余克数着色文字、`6dp` 圆角进度条、底部 `已摄入 / 目标 g` 等宽小字）。

### 2.3 双捷卡片精修（`quick_water_widget.dart` & `quick_weight_widget.dart`）
- **饮水卡**：`AppCard(variant: AppCardVariant.outlined, borderRadius: 20)`，内部底层用 `FractionallySizedBox(widthFactor: progress)` 绘制 `waterColor` 柔和横向渐变液位背景（浅色 `0.16 -> 0.08`，深色 `0.24 -> 0.14`），左侧水滴图标 + 今日饮水 `ml / 目标 ml`，右侧 `32x32` 实心 `waterColor` 圆形 `+` 快捷加一杯按钮。
- **体重卡**：同高 `AppCard(variant: AppCardVariant.outlined, borderRadius: 20)`，展示线性体重计图标、当前体重数值与近期变化量，点击保持原有记录体重交互。

### 2.4 餐次分组卡片与去 Emoji（`intake_vertical_list.dart` & `intake_card.dart`）
- 将每个餐次（早/午/晚/加餐）外层包裹为一张圆角 `24dp` 的 `AppCard(variant: AppCardVariant.outlined, padding: EdgeInsets.zero)`：
  - **卡片顶栏（`palette.surfaceSubtle` 底 + 下方 `1px palette.border`）**：左侧 `32x32` 浅主色圆形线性餐次图标（如早餐日出、午晚餐餐具、加餐咖啡/碗，**严禁 Emoji**）+ `Expanded` 餐次标题与已摄入/目标 kcal 小字；右侧保留排序按钮（日记页）、`+ 记一笔` 胶囊按钮（`Semantics(identifier: 'intake-section-add')`）与更多菜单（`Semantics(identifier: 'intake-section-menu', container: true)`）。
  - **组内食物条目（`IntakeCard`）**：取消单条独立外阴影卡片，改为组内平铺行并以 `1px palette.border` 细线分隔；左侧 `40x40` 圆角 `14dp` 实拍缩略图或中性线性图标占位（`palette.surfaceSubtle`），中部展示食物名、**真实份量描述 + 折合 g/ml**（如 `2 × 中个 · 100 g`）以及 `3.5px` 高的碳/脂/蛋彩色比例细条（`_MacroRatioStrip`），右侧等宽粗体显示 `kcal`。

---

## 3. 阶段三：食物库、多规格份量/g/ml 快速弹窗与独立详情页（对照预览 Screen 2 & 3）

### 3.1 食物库界面（`AddMealScreen` / `FoodCategoryRail` / `MealItemCard` / `LogTray`）
1. **常驻 `FoodCategoryRail`（`food_category_browser.dart`）**：宽度 `68–70dp`，底色 `palette.surfaceSubtle`，右侧 `1px` 分割线；选中项为圆角 `14dp` 浅主色胶囊并在左侧内嵌 `3x16dp` 圆角主色竖条。
2. **紧凑顶部方法条（`add_food_methods.dart`）**：单行紧凑胶囊高度 `36–38dp`（扫标签 / 批量描述 / AI 识别），`palette.surfaceSubtle` 底 + `1px` 细框。
3. **食物卡片（`meal_item_card.dart`）**：
   - `AppCardVariant.outlined`，**点击卡片主体走 `_onItemPressed` 进入 `MealDetailScreen`；点击右侧 `36x36` 浅主色圆形 `+`（`meal-item-add`，外层保留 `48x48` 触控区）走 `onQuickAdd` 调起 `showFoodQuantitySheet`**。
   - 在 `compact == true`（常驻侧边栏模式）下，使用 `Wrap` 完整展示：**食物全名（最多 2 行）**、**品牌 + 包装规格微标**、**每 `100 g/ml` 热量**、**可用份量规格摘要微标（若 `portions` 非空，如 `小个42g · 中个50g · 大个60g`）** 以及 **碳/脂/蛋彩色圆点数值微标**，彻底杜绝「最近」列表同名食物无法区分或份量被截断。
4. **悬浮玻璃待记清单（`LogTray` + `add_meal_screen.dart`）**：
   - 在 `LogTray`（`lib/features/add_meal/presentation/log_tray.dart`）补充 `totalCarbsGram`、`totalFatGram`、`totalProteinGram` 计算属性；底部悬浮玻璃栏收起态副标题展示 `总 kcal · 碳X 脂Y 蛋Z`，展开态顶部展示三营养素汇总条与每项的份量明细。

### 3.2 多单位（`份量 | g | ml`）+ 多规格与自建单位编辑器（`FoodQuantityDialog` & `MealDetailBottomSheet`）
这是用户重点指出的核心交互，**快速登记玻璃弹窗（`FoodQuantityDialog`）与独立食物详情页（`MealDetailScreen` 内的 `MealDetailBottomSheet`）共用同一套能力**：

1. **快速弹窗顶部实时营养看板（`food_quantity_dialog.dart`）**：
   - 顶中 `36x4dp` 拖拽条；食物标题 + 品牌规格副标题 + 右上角关闭圆钮（`food-quantity-close`）。
   - 热量行：左侧主色大字实时显示当前所选份量折算后的 `kcal`（`kTabularFigures`）+ 份量摘要（如 `2 × 中个 (100 g)`），右侧浅主色胶囊实时显示折算基准量（如 `折合 100 g` 或 `折合 380 ml`）。
   - 三列宏量卡片行：碳水 / 脂肪 / 蛋白质三张圆角 `15dp` 浅透实底小卡，实时随输入联动变化。
   - 底部双按钮：左侧次级按钮 **「完整详情」**（携带当前已选的单位模式、规格与数量跳转 `MealDetailScreen`），右侧主色胶囊按钮 **「确认份量 · 加入清单」**（`meal-detail-add`）。
2. **三态单位自由切换（`meal_detail_bottom_sheet.dart` — `Semantics(identifier: 'meal-detail-unit')`）**：
   - 分段控制器提供 **`份量`（`serving`）| `克 (g)`（`g`）| `毫升 (ml)`（`ml`）** 三个选项，**三个选项始终可点击启用**（移除原先固态禁用 `ml`、液态禁用 `g`、无内置份量时禁用 `serving` 的锁死限制）：
     - 当食物尚无预设 `portions` 而用户切到 `份量` 模式时，直接引导/展开新增自定义份量单位（或提供默认 `1 份 = 100 g/ml` 并支持立即添加新规格）。
     - 在 `g` 与 `ml` 间切换时，保持折算基础量平滑过渡（默认按 `1 g = 1 ml` 折算至 `MealEntity` 的基准单位计算营养素，并在 `LogTrayItem` 的 `amountLabel` 中保留用户所选显示单位 `g` 或 `ml`）。
3. **多规格份量选择 + 填几个 + 新增/删除自建单位**：
   - 在 `份量` 模式下：
     - 展示该食物的所有可用规格胶囊/选择器（`Semantics(identifier: 'meal-detail-portion', container: true)`），清晰显示规格名与单份对应量（如鸡蛋：`小个 42g`、`中个 50g`、`大个 60g`；拿铁：`中杯 300ml`、`大杯 380ml`）。
     - 紧随规格区提供 **`+ 增加单位`** 按钮（`Semantics(identifier: 'food-add-custom-portion')`）：允许填写**单位名称**（如 `土鸡蛋` / `自家马克杯` / `1 平勺`）+ **单份对应数值** + **单位（`g` 或 `ml`）**，通过 `FoodEntryPreferences.savePortion` 持久化，保存后立即选中该规格；选中自建规格时显示删除入口（`Semantics(identifier: 'food-delete-custom-portion')`）。
     - 数量输入区（`Semantics(identifier: 'meal-detail-quantity')`）：支持两侧 `- / +` 步进微调（`份量` 模式步长 `0.5` 或 `1`，`g` 步长 `10`，`ml` 步长 `50`）、中间直接键盘输入数字（如几个鸡蛋），下方提供上下文快捷预设胶囊（`份量` 模式：`0.5 / 1 / 1.5 / 2 / 3 / 4`；`g` 模式：`30g / 50g / 100g / 150g / 200g`；`ml` 模式：`150ml / 250ml / 300ml / 380ml / 500ml`）。

### 3.3 单独食物登记页（`lib/features/meal_detail/meal_detail_screen.dart`）
- 顶部磨砂栏带收藏星标与 **「改营养/单位」** 胶囊按钮（跳转 `EditMealScreen`）。
- 页面主体按三张 `AppCardVariant.outlined` 卡片清晰分层：
  1. 三态份量/规格/数量编辑卡片（复用上述升级后的份量控件）。
  2. 当日热量预算影响卡片（`DailyKcalOverview` 计入后占今日总预算进度条 + 三列宏量克数卡）。
  3. 按当前折算量实时计算的完整营养成分明细表（`MealDetailNutrimentsTable`）。
- 底部固定操作栏升级为悬浮 `GlassSurface(intensity: GlassIntensity.regular)`。

---

## 4. 阶段四：AI 食物识别、营养成分表识别、增加/修改食物营养（对照预览 Screen 4, 5, 6）

### 4.1 AI 食物识别页（`lib/features/add_meal/presentation/screens/bulk_add_screen.dart`）
- 顶部磨砂栏右侧支持切换目标餐次；主体顶部提供「拍照识餐 | 描述 / 语音」双态分段胶囊，移除一切装饰性 Emoji。
- 保留透明 AI 提示横幅（说明结果为 AI 估算，请核对份量）。
- 识别结果列表包裹于 `AppCardVariant.outlined` 分组卡片内，行间 `1px` 分割线：每行支持勾选框、直接编辑数量、切换 `份量 / g / ml`（或点击细调调起 `showFoodQuantitySheet` 选小/中/大个及替换匹配食物）。
- 底部采用悬浮 `GlassSurface(intensity: GlassIntensity.regular)` 实时汇总已勾选项数与总 `kcal`。

### 4.2 营养成分表识别页（`lib/features/add_meal/presentation/screens/nutrition_label_screen.dart`）
- 上方展示成分表缩略图与识别状态卡片；下方拆分为两张清晰的 `AppCardVariant.outlined` 卡片：
  1. **识别信息与参考基准**：食物名称、品牌、包装标签基准量（支持 `100 g`、`100 ml` 或手动输入单份基准克/毫升数）及可选常用份量名（如 `1 平勺 = 30 g`）。
  2. **营养成分核对**：右上角支持 `kcal / kJ` 单位切换，双列圆角子块核对能量、蛋白质、脂肪、碳水、膳食纤维、钠；保存时统一折算为每 `100 g / 100 ml` 入库。

### 4.3 增加食物与修改营养成分页（`lib/features/edit_meal/presentation/edit_meal_screen.dart` & `edit_meal_bloc.dart`）

> **重点改造项（严格落实用户最新指令）**：当前代码中 `CustomMealFormMode.simple` 隐藏了计算基准与单位，提示“按 1 份填写”并在保存时写死 `"100"`（见 `edit_meal_screen.dart` L358–363、L480、L817–857）。**必须将其彻底统一为「极简与复杂模式均默认以 100g（液态 100ml）为准，且均支持手动填写计算基准（如 30g）并在入库时自动折算为 100g/100ml」！**

具体实现步骤：
1. **默认预填 `"100"`**：
   - 在 `didChangeDependencies` 初始化时，将 `_baseQuantityTextController.text` 默认设为 `"100"`（无论是新建食物还是编辑已有食物——因为已有食物存储在 `MealNutrimentsEntity` 中的 `*100` 字段本身就是每 `100 g/ml` 的归一化值）。
   - 基础单位选择器 `selectedUnit` 精简收敛为清晰的 **`g`（固态）| `ml`（液态）** 二选一（兼容历史 `'g/ml'` 自动映射为 `isLiquid ? 'ml' : 'g'`，英制模式下遵循既有 `oz / fl.oz` 显示转换）。
2. **极简模式与复杂模式共享「基础单位 + 营养成分表计算基准」卡片**：
   - 将单位切换（`Semantics(identifier: 'edit-meal-unit-selector')`）与营养表计算基准输入框（`Semantics(identifier: 'edit-meal-base-quantity')`，绑定 `_baseQuantityTextController`）移出 `if (!isSimple)`，在**极简模式与复杂模式下始终显示**！
   - 在计算基准输入框旁提供 **`100`（默认）/ `30` / `50`** 快捷预设胶囊：当包装营养成分表按 `30 g` 标注时，用户点 `30g`（或手填任意正数如 `28`、`45`），下方四大营养素输入框标签动态同步为 `热量 (kcal / 30g)`、`碳水 (g / 30g)`、`脂肪 (g / 30g)`、`蛋白质 (g / 30g)`。
3. **实时「入库自动归百预览条」（`Semantics(identifier: 'edit-meal-normalized-preview')`）**：
   - 监听 `_baseQuantityTextController` 与四个核心营养素控制器：使用 `final factor = factorTo100gFromBase(_baseQuantityTextController.text);` 实时计算并展示归一化后的每 `100 g/ml` 热量与碳/脂/蛋数值（当 `baseQty != 100` 时高亮提示：`食物库将自动按 ×3.33 折算为标准每 100 g 存储：...`）。
4. **统一的归百保存逻辑（`_save` 方法）**：
   - **极简模式（`CustomMealFormMode.simple`）**：
     - 读取 `final baseQtyText = _baseQuantityTextController.text.trim().isEmpty ? '100' : _baseQuantityTextController.text.trim();` 及 `final baseQty = double.tryParse(baseQtyText) ?? 100.0;`（校验 `baseQty > 0`）。
     - 对输入的营养素执行与复杂模式一致的合理性校验（单项宏量不超过 `baseQty`、三项总和不超过 `baseQty * 1.05`、kcal 不超过 `baseQty * 9`）。
     - 空宏量字段依然走 `_simpleFieldOrZero(...)` 转为 `'0'`（保持 `edit_meal_simple_empty_field_test.dart` 契约不变）。
     - 若用户填了非 `100` 的基准（如 `30`）且未单独设置 `servingQuantity`，将 `servingQuantity` 设为 `baseQtyText`（`"30"`），并把 `baseQtyText` 传给 `_editMealBloc.createNewMealEntity(...)`——由 `createNewMealEntity` 内部乘 `factorTo100gFromBase(baseQtyText)` 自动将 `30 g` 的营养值折算为标准 `100 g` 存入 `MealNutrimentsEntity`！
   - **复杂模式（`CustomMealFormMode.advanced`）**：
     - 在极简模式全部字段基础上，额外展示：**条形码输入与扫码**（`edit-meal-barcode-input` / `edit-meal-barcode-scan`）、**包装总量与多规格常用份量管理**（对接 `FoodEntryPreferences` 增删如 `小个=42g / 中个=50g / 大个=60g`）、以及 **10 项细分微量营养素**（折叠/展开面板，同样按 `baseQtyText` 自动乘 `100 / baseQty` 归百保存）。
5. **多语言文案更新（仅改 `lib/l10n/intl_en.arb`）**：
   - 更新或新增极简模式说明文案（英文模板如 `"Default per 100g/ml. Change the reference amount (e.g. 30g) to match a package label — values are automatically converted to per 100g/ml when saved."`），严禁手改非英文 `.arb`。

---

## 5. 阶段五：日记页与趋势页统一精修（对照预览 Screen 7 & 8）

1. **日记页（`diary_page.dart` & `diary_table_calendar.dart`）**：
   - 日历外层改用 `AppCardVariant.outlined`（无阴影）；选中非今日时展示圆角 `14dp` 浅主色「回到今天」胶囊；下方餐次列表自动继承阶段二的分组卡片与零 Emoji 设计。
2. **趋势页（`trends_page.dart`）**：
   - 饮水趋势柱状图与均值文字统一使用 `palette.waterColor`（严禁混用蛋白质语义色）；连续达标卡用 `outlined`，图表卡用 `elevated` 柔影，所有统计数字应用 `kTabularFigures`。

---

## 6. 自动化测试与 Antigravity 审查验收矩阵（Definition of Done）

Codex 完成开发后，必须确保以下新增/更新测试与全局检查全部通过，随后交由 Antigravity 逐项核验：

### 6.1 必补/必改单元测试与组件测试
1. **`test/unit_test/edit_meal_simple_mode_scale_test.dart`（扩展）**：
   - 保留 `factorTo100gFromBase('100') == 1.0` 与 `'0'` 防 `NaN` 回归测试。
   - 新增测试用例：验证 `30 g` 基准（如输入 `128 kcal, C 17.6g, F 4.3g, P 3.4g`）经 `createNewMealEntity` 在**极简模式与复杂模式**下均精确归百为 `426.7 kcal, C 58.7g, F 14.3g, P 11.3g`（误差 `< 0.1`）。
2. **`test/widget_test/glass_surface_test.dart`（同步更新）**：适配渐变半透明填充与 `MediaQueryData(highContrast: true)` 实底降级断言。
3. **`test/features/home/presentation/home_page_layout_test.dart`（同步更新）**：验证合一 Hero `DashboardWidget` 位于双捷卡片（`QuickWaterWidget` / `QuickWeightWidget`）上方，且窄屏/大字号下无任何 `RenderFlex` 溢出。
4. **多规格份量与三态单位组件测试（新增或扩展 `quick_serving_chips_widget_test.dart` / `logging_dialog_layout_test.dart`）**：
   - 验证 `FoodQuantityDialog` / `MealDetailBottomSheet` 中 `份量 | g | ml` 三段均可切换；选择鸡蛋多规格（小个/中个/大个）并修改数量时，实时 `kcal` 与三列宏量卡片数值准确更新；新增自建份量单位后立即可选。

### 6.2 交付前必跑命令（必须 0 Error / 0 Warning / 全绿）
```sh
just gen_l10n
just format
flutter analyze
just test
TZ=Europe/Berlin flutter test
```

### 6.3 Antigravity 逐项审查核对表（AC Matrix）
- [ ] **AC-GLOBAL-01**：`rg "[\x{1F300}-\x{1FAFF}\x{2600}-\x{27BF}]" lib/` 检查新增/修改 UI 代码无任何可爱 Emoji。
- [ ] **AC-GLOBAL-02**：`git status` / `git diff` 确认未手改非英文 `intl_*.arb`，未提交 `lib/generated/`，commit log 无 AI `Co-authored-by`。
- [ ] **AC-HOME-01 ~ 04**：首页顶栏磨砂透底 + `AmbientCanvas`；Hero 能量环与三大营养素单卡合一；饮水（渐变蓝液面）/体重双卡位于 Hero 下方；餐次分组卡片化；右下角玻璃快捷胶囊保留且全部 `Semantics` 完好。
- [ ] **AC-LIB-01 ~ 04**：食物库左侧 `FoodCategoryRail` 全筛选态常驻；最近列表不截断；点卡片进 `MealDetailScreen`、点 `+` 弹玻璃份量窗；弹窗与详情页均支持 `份量 / g / ml` 三态切换、多规格份量（小/中/大个 + 数量）及 `+ 增加单位`。
- [ ] **AC-AI-LBL-01 ~ 03**：AI 食物识别页（拍照 + 文本/语音）支持单行份量/g/ml 调整与底部玻璃汇总；营养成分表识别页支持 `g / ml / 按份` 基准核对与 `kcal / kJ` 切换。
- [ ] **AC-EDIT-01 ~ 04**：增加/修改食物页在**极简模式与复杂模式**下均默认以 `100 g`（液态 `100 ml`）为准，均支持手动修改营养表计算基准（如按 `30 g` 填写），实时展示每 `100 g/ml` 折算预览，保存后食物库自动归一化存储为标准每 `100 g/ml` 数据。
