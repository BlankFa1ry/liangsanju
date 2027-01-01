import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/xg_vectors.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/xg_page.dart';
import '../widgets/favorites_sheet.dart';
import '../widgets/xg_blink_star.dart';
import 'phase_profile_page.dart';

import '../widgets/xg_toast.dart';
/// V3.8.1 设置二级分类。
enum SettingsSection {
  ai('AI 与智能', '接口、润色边界与授权'),
  reminder('提醒与小组件', '每日心语、通知自检与桌面组件'),
  personalization('个性化', '颜色主题、语言、阶段侧写与心语收藏'),
  privacy('隐私与数据', '发送确认、加密备份与恢复'),
  about('关于我', '我的记录概览与关于两三句');

  final String label;
  final String subtitle;

  const SettingsSection(this.label, this.subtitle);
}

/// 设置二级详情页：承载原有全部功能，并按分类补充「个性化」「关于我」。
class SettingsDetailPage extends StatefulWidget {
  final SettingsSection section;

  const SettingsDetailPage({super.key, required this.section});

  @override
  State<SettingsDetailPage> createState() => _SettingsDetailPageState();
}

class _SettingsDetailPageState extends State<SettingsDetailPage> {
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _backupPwdCtrl;
  bool _obscureKey = true;
  bool _obscurePwd = true;
  bool _testing = false;
  String? _testResult;
  Future<Map<String, dynamic>>? _statusFuture;

  void _refreshReminderStatus(AppState state) {
    setState(() {
      _statusFuture = state.reminderStatus();
    });
  }

  @override
  void initState() {
    super.initState();
    final cfg = context.read<AppState>().aiConfig;
    _baseUrlCtrl = TextEditingController(text: cfg.baseUrl);
    _apiKeyCtrl = TextEditingController(text: cfg.apiKey);
    _modelCtrl = TextEditingController(text: cfg.model);
    _backupPwdCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _backupPwdCtrl.dispose();
    super.dispose();
  }

  AiConfig _draftConfig(AppState state) => state.aiConfig.copyWith(
        baseUrl: _baseUrlCtrl.text.trim(),
        apiKey: _apiKeyCtrl.text.trim(),
        model: _modelCtrl.text.trim().isEmpty
            ? XgConstants.defaultModel
            : _modelCtrl.text.trim(),
      );

  Future<void> _saveConfig(AppState state) async {
    await state.updateConfig(_draftConfig(state));
    if (!mounted) return;
    showXgToast(context, 'AI 配置已保存到本机安全存储');
  }

  Future<void> _test(AppState state) async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final result = await state.testConnection(_draftConfig(state));
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = result;
    });
  }

  Future<void> _pickReminderTime(AppState state) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: state.aiConfig.reminderHour,
        minute: state.aiConfig.reminderMinute,
      ),
    );
    if (time == null || !mounted) return;
    final msg = await state.setReminder(
      enabled: true,
      hour: time.hour,
      minute: time.minute,
    );
    _refreshReminderStatus(state);
    if (!mounted) return;
    showXgToast(context, msg);
  }

  Future<void> _exportBackup(AppState state, {bool share = false}) async {
    final password = _backupPwdCtrl.text.trim();
    try {
      if (share) {
        await state.shareBackup(password: password.isEmpty ? null : password);
      } else {
        final path = await state.exportBackup(
          password: password.isEmpty ? null : password,
        );
        if (!mounted) return;
        showXgToast(context, '已保存到下载目录：$path');
      }
    } catch (e) {
      if (!mounted) return;
      showXgToast(context, '导出失败：$e', error: true);
    }
  }

  Future<void> _importBackup(AppState state) async {
    final raw = await state.pickBackupFileText();
    if (raw == null || !mounted) return;
    if (!context.mounted) return;
    final needsPwd = raw.contains('"format": "xinguang-encrypted-v1"');
    String? password;
    if (needsPwd) {
      final input = await _askPassword(context, title: '输入备份密码');
      if (input == null) return;
      password = input;
    }
    if (!mounted) return;
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入方式'),
        content: const Text(
          '「合并」保留现有日记，仅补充备份中缺少的记录；'
          '「覆盖」会清空当前数据后完整恢复备份。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('合并'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('覆盖恢复'),
          ),
        ],
      ),
    );
    if (replace == null || !mounted) return;
    try {
      final count = await state.importBackupString(
        raw,
        password: password,
        replace: replace,
      );
      if (!mounted) return;
      showXgToast(context, '导入成功，新增 $count 篇日记');
    } on FormatException catch (e) {
      if (!mounted) return;
      showXgToast(context, e.message);
    } catch (e) {
      if (!mounted) return;
      showXgToast(context, '导入失败：$e', error: true);
    }
  }

  Future<String?> _askPassword(BuildContext context, {required String title}) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(hintText: '备份时设置的密码'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, AppState state) async {
    final first = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认清空全部数据？'),
        content: const Text(
          '所有日记、解读与周报将被永久删除，无法恢复。建议先导出备份。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('继续', style: TextStyle(color: XgTheme.danger)),
          ),
        ],
      ),
    );
    if (first != true || !context.mounted) return;
    final second = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('最后确认'),
        content: const Text('此操作不可撤销，确定要删除吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('再想想'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: XgTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (second != true) return;
    await state.clearAllData();
    if (!context.mounted) return;
    showXgToast(context, '已清空全部本地数据');
  }

  void _openPhaseProfile(BuildContext context) {
    Navigator.push<void>(
      context,
      XgPageRoute(builder: (_) => const PhaseProfilePage()),
    );
  }

  /// C6 主题色径向揭示：新主题从点按的色卡位置以圆形扩开铺满全屏后淡出；
  /// 减少动效时只换色、不放揭示层。
  void _switchThemeWithReveal(
    BuildContext context,
    AppState state,
    XgThemePreset preset,
    Offset globalPos,
  ) {
    if (state.themeKey == preset.key) return;
    final reduced = XgMotion.reduced(context);
    state.setTheme(preset.key);
    if (reduced) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => XgRadialWash(
        origin: globalPos,
        color: preset.background,
        onCompleted: () {
          if (entry.mounted) entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    return XgBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(title: Text(widget.section.label)),
        body: Theme(
          data: Theme.of(context).copyWith(
            listTileTheme: ListTileThemeData(
              iconColor: XgTheme.primary,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              minLeadingWidth: 30,
              titleTextStyle: TextStyle(
                fontSize: XgTheme.fontBody,
                fontWeight: FontWeight.w600,
                color: XgTheme.textMain,
                height: 1.35,
              ),
              subtitleTextStyle: TextStyle(
                fontSize: XgTheme.fontLabel,
                height: 1.45,
                color: XgTheme.textSub,
              ),
            ),
          ),
          child: Consumer<AppState>(
            builder: (context, state, _) {
              return SafeArea(
                bottom: false,
                child: SingleChildScrollView(
                  physics: XgMotion.listPhysics,
                  padding: const EdgeInsets.fromLTRB(16, kToolbarHeight - 2, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: switch (widget.section) {
                      SettingsSection.ai => _buildAi(state),
                      SettingsSection.reminder => _buildReminder(state),
                      SettingsSection.personalization =>
                        _buildPersonalization(state),
                      SettingsSection.privacy => _buildPrivacy(state),
                      SettingsSection.about => _buildAbout(state),
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _buildAi(AppState state) {
    final cfg = state.aiConfig;
    return [
      const _SectionTitle('AI 语言润色（选填）'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '「读懂自己」的全部统计、坐标与规律始终由本地引擎离线计算，不依赖 AI。'
                '填写你自己的 OpenAI 兼容接口，仅让 AI 对单篇共情与周报措辞做润色；'
                '留空时全程离线、同样完整可用。',
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _baseUrlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Base URL',
                  hintText: 'https://api.example.com/v1',
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: 'API Key',
                  hintText: '仅存于系统安全存储',
                  suffixIcon: IconButton(
                    icon: Icon(_obscureKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _modelCtrl,
                decoration: const InputDecoration(
                  labelText: '模型名称',
                  hintText: '例如 gpt-4o-mini / deepseek-chat',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _saveConfig(state),
                      child: const Text('保存配置'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: _testing ? null : () => _test(state),
                    child: _testing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('测试连接'),
                  ),
                ],
              ),
              if (_testResult != null) ...[
                const SizedBox(height: 10),
                Text(
                  _testResult!,
                  style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    color: _testResult!.startsWith('连接成功')
                        ? XgTheme.primary
                        : XgTheme.danger,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                '兼容示例：DeepSeek https://api.deepseek.com/v1；'
                '通义千问 https://dashscope.aliyuncs.com/compatible-mode/v1；'
                '本地 Ollama http://localhost:11434/v1。'
                '测试连接不会发送日记正文。',
                style: TextStyle(
                    fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      const _SectionTitle('语境与边界'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Column(
          children: [
            _XgSwitchTile(
              title: const Text('保存后自动解读'),
              subtitle: const Text(
                  '关闭时可手动点「读懂这篇」；未配置接口时始终由本地引擎离线解读'),
              value: cfg.autoAnalyze,
              onChanged: (v) =>
                  state.updateConfig(cfg.copyWith(autoAnalyze: v)),
            ),
            Divider(height: 1, color: XgTheme.divider),
            _XgSwitchTile(
              title: const Text('附带「这一阶段的你」'),
              subtitle: const Text(
                  '授权 AI 解读时附带本地统计心境卡（不含日记原文），帮助理解语境'),
              value: cfg.includePhaseProfile,
              onChanged: (v) => state.updateConfig(
                  cfg.copyWith(includePhaseProfile: v)),
            ),
            Divider(height: 1, color: XgTheme.divider),
            ListTile(
              leading: Icon(Icons.auto_graph_outlined,
                  color: XgTheme.primary),
              title: const Text('查看这张心境卡'),
              subtitle: Text(
                state.phaseProfile.isMature
                    ? '最近 28 天 ${state.phaseProfile.diaryCount} 篇的本地统计'
                    : '再写几篇日记即可生成',
                style: const TextStyle(fontSize: XgTheme.fontLabel),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openPhaseProfile(context),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildReminder(AppState state) {
    final cfg = state.aiConfig;
    return [
      const _SectionTitle('每日温柔提醒'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Column(
          children: [
            _XgSwitchTile(
              title: const Text('每日温柔提醒'),
              subtitle: Text(
                cfg.reminderEnabled
                    ? '每天 ${cfg.reminderHour}:${cfg.reminderMinute.toString().padLeft(2, '0')} 送上一句温柔的心语'
                    : '在固定时间收到一句温暖的话，不催促、不打扰',
              ),
              value: cfg.reminderEnabled,
              onChanged: (v) async {
                final msg = await state.setReminder(
                  enabled: v,
                  hour: cfg.reminderHour,
                  minute: cfg.reminderMinute,
                );
                _refreshReminderStatus(state);
                if (mounted) {
                  showXgToast(context, msg);
                }
              },
            ),
            if (cfg.reminderEnabled) ...[
              Divider(height: 1, color: XgTheme.divider),
              ListTile(
                leading: Icon(Icons.schedule, color: XgTheme.primary),
                title: const Text('修改提醒时间'),
                subtitle: FutureBuilder<Map<String, dynamic>>(
                  future: _statusFuture ?? state.reminderStatus(),
                  builder: (context, snap) {
                    final s = snap.data ?? const {};
                    final next = s['nextTrigger'] as int? ?? 0;
                    final exact = s['exactAllowed'] as bool? ?? false;
                    final at = next > 0
                        ? DateTime.fromMillisecondsSinceEpoch(next)
                        : null;
                    return Text(
                      at == null
                          ? '定时闹钟由系统原生调度，开机自动重排'
                          : '下次：${at.month}月${at.day}日 '
                              '${at.hour}:${at.minute.toString().padLeft(2, '0')}'
                              ' · ${exact ? '精确闹钟已授权' : '时钟闹钟模式'}',
                      style: TextStyle(
                          fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    );
                  },
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickReminderTime(state),
              ),
              ListTile(
                leading: Icon(Icons.refresh_outlined,
                    color: XgTheme.primary),
                title: const Text('重新校准定时闹钟'),
                subtitle: const Text('换机、重启后点一次'),
                onTap: () async {
                  final msg = await state.setReminder(
                    enabled: true,
                    hour: cfg.reminderHour,
                    minute: cfg.reminderMinute,
                  );
                  _refreshReminderStatus(state);
                  if (mounted) {
                    showXgToast(context, msg);
                  }
                },
              ),
            ],
            Divider(height: 1, color: XgTheme.divider),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: FutureBuilder<Map<String, dynamic>>(
                future: _statusFuture ?? state.reminderStatus(),
                builder: (context, snap) {
                  final s = snap.data ?? const {};
                  final notif = s['notificationsEnabled'] == true;
                  final exact = s['exactAllowed'] == true;
                  final nativeOn = s['enabled'] == true;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '提醒状态自检',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.textMain),
                      ),
                      const SizedBox(height: 6),
                      _StatusLine('系统通知权限', notif),
                      _StatusLine('原生闹钟已启用', nativeOn),
                      _StatusLine('精确闹钟权限', exact),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (!notif)
                            OutlinedButton(
                              onPressed: () async {
                                await state.openNotificationSettings();
                                _refreshReminderStatus(state);
                              },
                              child: const Text('开启通知权限'),
                            ),
                          if (!exact)
                            OutlinedButton(
                              onPressed: () async {
                                await state.openExactAlarmSettings();
                                _refreshReminderStatus(state);
                              },
                              child: const Text('授权精确闹钟'),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            ListTile(
              leading: Icon(Icons.notifications_active_outlined,
                  color: XgTheme.primary),
              title: const Text('发送测试提醒'),
              subtitle: const Text('立即弹一条今日心语，检查通知权限与渠道是否正常'),
              onTap: () async {
                final msg = await state.sendTestReminder();
                _refreshReminderStatus(state);
                if (mounted) {
                  showXgToast(context, msg);
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.tune_outlined, color: XgTheme.primary),
              title: const Text('通知系统设置'),
              subtitle: const Text(
                  '国产手机若收不到提醒，可在此检查通知权限；必要时在系统设置中允许两三句后台运行'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await state.openNotificationSettings();
                _refreshReminderStatus(state);
              },
            ),
            Divider(height: 1, color: XgTheme.divider),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.widgets_outlined,
                      size: 18, color: XgTheme.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '桌面心语小组件（4×1 单层折射材质，无叠加边框）：'
                      '在手机桌面长按 → 添加小组件 → 两三句，每天 00:05 自动换一句，'
                      '由 3829 条本地心语与你从笔记设为心语的句子独立随机组成，'
                      '且不会与 APP 主屏当天的句子重复（无需联网）。'
                      '主屏「今日心语」点星标可收藏、点刷新可换一句；'
                      '在任意日记右上角「⋮」中选「设为我的心语」，'
                      '它就会偶尔回到桌面或主屏，给自己一个惊喜。',
                      style: TextStyle(
                          fontSize: XgTheme.fontLabel,
                          height: 1.6,
                          color: XgTheme.textSub),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildPersonalization(AppState state) {
    final cfg = state.aiConfig;
    final profile = state.phaseProfile;
    return [
      const _SectionTitle('语言与呈现'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: Icon(Icons.language, color: XgTheme.primary),
          title: const Text('界面语言'),
          subtitle: const Text(
              '简体中文 · 界面、情绪词库与本地心语均为中文语料'),
          trailing: Icon(Icons.check, color: XgTheme.primary),
          onTap: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('界面语言'),
              content: const Text(
                '当前仅内置简体中文。两三句的 25 个日常情绪词、本地情绪词典与 '
                '3829 条心语均为中文语料，为保证解读与陪伴的一致性，'
                '暂不提供未完整翻译的多语言切换。后续补齐翻译资源后可在此扩展。',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('知道了'),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      const _SectionTitle('颜色主题'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < XgTheme.presets.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, color: XgTheme.divider),
                _ThemeOption(
                  preset: XgTheme.presets[i],
                  selected: state.themeKey == XgTheme.presets[i].key,
                  onTap: (pos) => _switchThemeWithReveal(
                    context,
                    state,
                    XgTheme.presets[i],
                    pos,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      const _SectionTitle('属于你的语境'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Column(
          children: [
            ListTile(
              leading: Icon(Icons.auto_graph_outlined,
                  color: XgTheme.primary),
              title: const Text('这一阶段的你'),
              subtitle: Text(
                profile.isMature
                    ? '${profile.rangeLabel} · ${profile.diaryCount} 篇本地统计'
                    : '再写几篇日记即可生成阶段侧写',
                style: const TextStyle(fontSize: XgTheme.fontLabel),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openPhaseProfile(context),
            ),
            Divider(height: 1, color: XgTheme.divider),
            _XgSwitchTile(
              title: const Text('随授权 AI 附带心境卡'),
              subtitle: const Text('关闭后 AI 只看当篇与当周材料'),
              value: cfg.includePhaseProfile,
              onChanged: (v) =>
                  state.updateConfig(cfg.copyWith(includePhaseProfile: v)),
            ),
            Divider(height: 1, color: XgTheme.divider),
            ListTile(
              leading: Icon(Icons.favorite_border,
                  color: XgTheme.primary),
              title: const Text('收藏的心语'),
              subtitle: Text('已收藏 ${state.favoriteQuotes.length} 句'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showFavoritesSheet(context),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          '「这一阶段的你」完全由本机统计，不是性格测试，也不会上传日记原文。',
          style: TextStyle(fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
        ),
      ),
    ];
  }

  List<Widget> _buildPrivacy(AppState state) {
    final cfg = state.aiConfig;
    return [
      const _SectionTitle('发送与授权'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: _XgSwitchTile(
          title: const Text('发送前确认'),
          subtitle: const Text('每次联网发送日记正文前弹窗提示'),
          value: cfg.confirmBeforeUpload,
          onChanged: (v) =>
              state.updateConfig(cfg.copyWith(confirmBeforeUpload: v)),
        ),
      ),
      const SizedBox(height: 12),
      const _SectionTitle('加密备份与恢复'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '备份直接写入手机「下载」目录；填写密码后使用 '
                'PBKDF2 + AES-256-GCM 加密（.xg 文件）。',
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _backupPwdCtrl,
                obscureText: _obscurePwd,
                decoration: InputDecoration(
                  labelText: '备份密码（留空则导出明文 JSON）',
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePwd
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _obscurePwd = !_obscurePwd),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _exportBackup(state),
                      child: const Text('导出到下载目录'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _exportBackup(state, share: true),
                    child: const Text('分享'),
                  ),
                ],
              ),
              Divider(height: 24, color: XgTheme.divider),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.file_upload_outlined,
                    color: XgTheme.primary),
                title: const Text('从备份导入恢复'),
                subtitle: const Text(
                    '支持 .json 明文与 .xg 加密文件，可合并或覆盖'),
                onTap: () => _importBackup(state),
              ),
              Divider(height: 1, color: XgTheme.divider),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_outline,
                    color: XgTheme.danger),
                title: Text(
                  '清空全部日记与分析',
                  style: TextStyle(color: XgTheme.danger),
                ),
                subtitle: const Text('不可恢复，API 配置会保留'),
                onTap: () => _confirmClear(context, state),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildAbout(AppState state) {
    final diaries = state.diaries;
    final days = <String>{};
    for (final d in diaries) {
      final t = d.createdTime;
      days.add('${t.year}-${t.month}-${t.day}');
    }
    final first = diaries.isEmpty
        ? ''
        : '${diaries.last.createdTime.year}年'
            '${diaries.last.createdTime.month}月'
            '${diaries.last.createdTime.day}日';
    final profile = state.phaseProfile;
    return [
      const _SectionTitle('关于我 · 我的记录'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                diaries.isEmpty
                    ? '还没有留下日记，任何时候开始都不晚。'
                    : '从 $first 起，你已为自己记下 ${diaries.length} 篇心情，'
                        '覆盖 ${days.length} 天。',
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textMain),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                      child: _MiniStat('日记', '${diaries.length} 篇')),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _MiniStat('覆盖天数', '${days.length} 天')),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _MiniStat('解读', '${state.analyses.length} 条')),
                ],
              ),
              if (profile.isMature) ...[
                const SizedBox(height: 12),
                Divider(height: 1, color: XgTheme.divider),
                const SizedBox(height: 10),
                Text(
                  '近 28 天常见情绪：'
                  '${profile.topEmotions.isEmpty ? '暂无' : profile.topEmotions.join('、')}',
                  style: TextStyle(
                      fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                ),
                if (profile.topScenes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '常见场景：${profile.topScenes.join('、')}',
                    style: TextStyle(
                        fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _openPhaseProfile(context),
                  icon: const Icon(Icons.auto_graph_outlined, size: 16),
                  label: const Text('查看「这一阶段的你」'),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      const _SectionTitle('关于两三句'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  XgBlinkStar(size: 22, color: XgTheme.accentGold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '两三句 V1.1.1 · 本地优先 · 无账号无云端 · MIT 开源',
                      style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.textMain),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '所有情绪统计、二维坐标、规律共现与「这一阶段的你」均由本地确定性引擎'
                '离线计算；AI 仅在你自配接口并显式授权后润色措辞，'
                '不编造统计，也不替代事实源。',
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.65, color: XgTheme.textSub),
              ),
              const SizedBox(height: 10),
              Text(
                XgConstants.disclaimer,
                style: TextStyle(
                    fontSize: XgTheme.fontLabel, height: 1.65, color: XgTheme.textSub),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      const _SectionTitle('支持两三句'),
      XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '两三句免费、无广告、不上传日记。若它陪你走过了一段路，'
                '可以自愿请作者喝杯茶；打赏不解锁任何功能，也不影响使用。',
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _SupportQr('微信赞赏', 'assets/support/wechat.png')),
                  const SizedBox(width: 12),
                  Expanded(child: _SupportQr('支付宝赞助', 'assets/support/alipay.png')),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '长按识别二维码即可，金额随心。谢谢你让这份温柔继续发光。',
                style: TextStyle(
                    fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _SupportQr extends StatelessWidget {
  final String label;
  final String asset;

  const _SupportQr(this.label, this.asset);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: XgTheme.surface,
            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            border: Border.all(color: XgTheme.divider),
          ),
          child: AspectRatio(
            aspectRatio: 1,
            child: Image.asset(asset, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
              fontSize: XgTheme.fontBody, fontWeight: FontWeight.w600,
              color: XgTheme.textMain),
        ),
      ],
    );
  }
}

class _ThemeOption extends StatelessWidget {
  final XgThemePreset preset;
  final bool selected;
  final ValueChanged<Offset> onTap;

  const _ThemeOption({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        final box = context.findRenderObject() as RenderBox?;
        final center = (box == null || !box.hasSize)
            ? Offset.zero
            : box.localToGlobal(box.size.center(Offset.zero));
        onTap(center);
      },
      borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: preset.background,
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                border: Border.all(color: preset.divider),
              ),
              child: Align(
                alignment: Alignment.center,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: preset.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preset.label,
                    style: TextStyle(
                      fontSize: XgTheme.fontBody,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preset.subtitle,
                    style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle, size: 20, color: XgTheme.primary)
            else
              Icon(Icons.radio_button_unchecked,
                  size: 20, color: XgTheme.textSub),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: XgTheme.primarySoft.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: XgTheme.fontBody,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.primary)),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub)),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  final String label;
  final bool ok;

  const _StatusLine(this.label, this.ok);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_outline : Icons.error_outline,
            size: 14,
            color: ok ? XgTheme.primary : XgTheme.danger,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
          ),
          Text(
            ok ? '正常' : '待处理',
            style: TextStyle(
              fontSize: XgTheme.fontLabel,
              color: ok ? XgTheme.primary : XgTheme.danger,
            ),
          ),
        ],
      ),
    );
  }
}

/// V1.1.1 设置页统一开关行：玻璃卡内左文右胶囊开关，不再用原生 SwitchListTile，
/// 与定版「AI 与智能 / 隐私与数据」的开关形状、颜色、间距保持一致。
class _XgSwitchTile extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _XgSwitchTile({
    required this.title,
    this.subtitle,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DefaultTextStyle(
                        style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.textMain,
                          height: 1.35,
                        ),
                        child: title,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        DefaultTextStyle(
                          style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            height: 1.45,
                            color: XgTheme.textSub,
                          ),
                          child: subtitle!,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: XgMotion.duration(context, XgMotion.fast),
                  curve: XgMotion.standard,
                  width: 48,
                  height: 30,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: value ? XgTheme.primary : XgTheme.chipBg,
                    borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                    border: Border.all(
                      color: value
                          ? XgTheme.primary.withValues(alpha: 0.45)
                          : XgTheme.cardStroke,
                      width: 1,
                    ),
                  ),
                  child: AnimatedAlign(
                    duration: XgMotion.duration(context, XgMotion.popMicro),
                    curve: XgMotion.pressCurve,
                    alignment:
                        value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: value ? XgTheme.onPrimary : XgTheme.surface,
                        boxShadow: [
                          BoxShadow(
                            color: XgTheme.cardShadow,
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: XgTheme.fontBody,
          fontWeight: FontWeight.w600,
          color: XgTheme.textSub,
        ),
      ),
    );
  }
}
