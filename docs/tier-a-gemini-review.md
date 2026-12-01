# Tier A UI 审查索引

Gemini 阅读顺序为本页、本提交 diff，最后按疑点查 tier-a-ui-preview.html 对应屏和 tier-a-ui-redesign-plan.md §1–6。

| AC | 入口与审查锚点 | 定向测试 |
| --- | --- | --- |
| GLOBAL / HOME-01–04 | MainScreen、AmbientCanvas、GlassSurface、HomePage、DashboardWidget。能量环和三宏量同卡，双捷在下，保留分餐卡及 home-quick-food / home-quick-water。对比普通模式和系统高对比度。 | glass_surface_test.dart、home_page_layout_test.dart、dashboard_widget_test.dart |
| LIB-01–04 | AddMealScreen → FoodCategoryRail / MealItemCard。四类来源常驻分类轨，Recent 全量可滚动，卡身进详情，+ 开份量窗。 | log_tray_test.dart、add_meal_screen_methods_test.dart、favourites_tab_test.dart |
| DET-01–02 | FoodQuantityDialog / MealDetailScreen 共用 MealDetailBottomSheet。查 meal-detail-unit、meal-detail-portion、food-add-custom-portion。切换 g/ml 保留数值，2 × 60g 应为 120g，自定义规格可重开和删除。 | logging_dialog_layout_test.dart、quick_serving_chips 系列、custom_portion_delete_test.dart |
| AI-01–02 | BulkAddScreen → AiFoodAnalysisScreen。查 bulk-add-meal-type、bulk-add-submit。切换拍照与文本/语音，取消勾选后核对数量、能量和清单。 | ai_food_analysis_screen_test.dart |
| LBL-01 | NutritionLabelScreen → NutritionLabelDraft。按份使用份数 × 单份 g/ml，kJ 除以 4.184，再归百，保留份量名。 | nutrition_label_screen_test.dart、nutrition_label_test.dart |
| EDIT-01–04 | EditMealScreen → EditMealBloc.createNewMealEntity。两模式默认 100，可编辑基准和实时预览。30g 的 128 kcal / C17.6 / F4.3 / P3.4 应存为 426.7 / 58.7 / 14.3 / 11.3，误差小于 0.1。 | edit_meal_simple_mode_scale_test.dart、edit_meal_save_previous_meal_test.dart |
| DRY-01 / TRD-01 | DiaryPage 的日历与回到今天，TrendsPage 的 waterColor 与等宽统计数字。 | diary_page_logical_today_test.dart、trends_water_imperial_test.dart |

设备复核重点为 Android 的 Semantics 命中范围、明暗模式的磨砂透底及系统高对比度降级。

本地门禁均退出 0。`just gen_l10n`、`just format`、`flutter analyze` 已通过。`just test` 在 UTC 下 3,942 项通过、6 项跳过。`TZ=Europe/Berlin flutter test` 共 3,946 项通过、2 项跳过。
