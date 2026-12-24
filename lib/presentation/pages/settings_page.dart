import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../data/widget_style_service.dart';
import '../../domain/entities.dart';
import '../providers.dart';

/// 设置页：AI 接口、每日提醒、加密备份与导入、隐私与心语小组件说明。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('AI 配置已保存到本机安全存储')),
    );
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已保存到下载目录：$path')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导出失败：$e')),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入成功，新增 $count 篇日记')),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入失败：$e')),
      );
    }
  }

  Future<String?> _askPassword(BuildContext context, {required String title}) async {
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

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final cfg = state.aiConfig;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _SectionTitle('AI 情绪解读（选填）'),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '心光不内置任何服务商密钥。填写你自己的 OpenAI 兼容接口后启用远端解读；'
                      '留空时使用本地 Plutchik 情绪引擎，全程离线。',
                      style: TextStyle(
                          fontSize: 12, height: 1.6, color: XgTheme.textSub),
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
                          onPressed: () =>
                              setState(() => _obscureKey = !_obscureKey),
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
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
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
                          fontSize: 12,
                          color: _testResult!.startsWith('连接成功')
                              ? XgTheme.primary
                              : XgTheme.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Text(
                      '兼容示例：DeepSeek https://api.deepseek.com/v1；'
                      '通义千问 https://dashscope.aliyuncs.com/compatible-mode/v1；'
                      '本地 Ollama http://localhost:11434/v1。'
                      '测试连接不会发送日记正文。',
                      style: TextStyle(
                          fontSize: 11, height: 1.6, color: XgTheme.textSub),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _SectionTitle('每日提醒与心语小组件'),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('每日温柔提醒'),
                    subtitle: Text(
                      cfg.reminderEnabled
                          ? '每天 ${cfg.reminderHour}:${cfg.reminderMinute.toString().padLeft(2, '0')} 送上一句温柔的心语'
                          : '在固定时间收到一句温暖的话，不催促、不打扰',
                    ),
                    activeThumbColor: XgTheme.primary,
                    value: cfg.reminderEnabled,
                    onChanged: (v) async {
                      final msg = await state.setReminder(
                        enabled: v,
                        hour: cfg.reminderHour,
                        minute: cfg.reminderMinute,
                      );
                      _refreshReminderStatus(state);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      }
                    },
                  ),
                  if (cfg.reminderEnabled) ...[
                    const Divider(height: 1, color: XgTheme.divider),
                    ListTile(
                      leading: const Icon(Icons.schedule, color: XgTheme.primary),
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
                            style: const TextStyle(
                                fontSize: 11, color: XgTheme.textSub),
                          );
                        },
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _pickReminderTime(state),
                    ),
                    ListTile(
                      leading: const Icon(Icons.refresh_outlined,
                          color: XgTheme.primary),
                      title: const Text('重新校准定时闹钟'),
                      subtitle: const Text('换机、重启或关闭电池优化后点一次'),
                      onTap: () async {
                        final msg = await state.setReminder(
                          enabled: true,
                          hour: cfg.reminderHour,
                          minute: cfg.reminderMinute,
                        );
                        _refreshReminderStatus(state);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(msg)));
                        }
                      },
                    ),
                  ],
                  const Divider(height: 1, color: XgTheme.divider),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: FutureBuilder<Map<String, dynamic>>(
                      future: _statusFuture ?? state.reminderStatus(),
                      builder: (context, snap) {
                        final s = snap.data ?? const {};
                        final notif = s['notificationsEnabled'] == true;
                        final exact = s['exactAllowed'] == true;
                        final batt = s['batteryOptimizationIgnored'] != false;
                        final nativeOn = s['enabled'] == true;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '提醒状态自检',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: XgTheme.textMain),
                            ),
                            const SizedBox(height: 6),
                            _StatusLine('系统通知权限', notif),
                            _StatusLine('原生闹钟已启用', nativeOn),
                            _StatusLine('精确闹钟权限', exact),
                            _StatusLine('电池优化白名单', batt),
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
                                if (!batt)
                                  OutlinedButton(
                                    onPressed: () async {
                                      await state
                                          .openBatteryOptimizationSettings();
                                      _refreshReminderStatus(state);
                                    },
                                    child: const Text('关闭电池优化'),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_active_outlined,
                        color: XgTheme.primary),
                    title: const Text('发送测试提醒'),
                    subtitle: const Text('立即弹一条今日心语，检查通知权限与渠道是否正常'),
                    onTap: () async {
                      final msg = await state.sendTestReminder();
                      _refreshReminderStatus(state);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.tune_outlined,
                        color: XgTheme.primary),
                    title: const Text('通知系统设置'),
                    subtitle: const Text('国产手机若收不到提醒，可在此检查权限与电池优化'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await state.openNotificationSettings();
                      _refreshReminderStatus(state);
                    },
                  ),
                  const Divider(height: 1, color: XgTheme.divider),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.widgets_outlined,
                                size: 18, color: XgTheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '桌面心语小组件（4×1，单层材质无叠加框）：在手机桌面长按 → '
                                '添加小组件 → 心光，每天自动更新一句温柔的话（3829 条本地心语库，无需联网）。'
                                '打开 APP 主屏也会显示今日心语，点右侧刷新可换一句。',
                                style: TextStyle(
                                    fontSize: 11,
                                    height: 1.6,
                                    color: XgTheme.textSub),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text('小组件样式',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: XgTheme.textMain)),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                                value: WidgetStyleService.glass,
                                label: Text('单层折射'),
                                icon: Icon(Icons.blur_on, size: 16)),
                            ButtonSegment(
                                value: WidgetStyleService.clean,
                                label: Text('纯净透明'),
                                icon: Icon(Icons.filter_none, size: 16)),
                          ],
                          selected: {state.widgetStyle},
                          onSelectionChanged: (s) =>
                              state.setWidgetStyle(s.first),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '纯净透明推荐荣耀 MagicOS：直接透出系统桌面材质，文字随壁纸明暗自适应；'
                          '单层折射把模糊与边缘折射一次性画进一张圆角图，不再叠加任何边框。'
                          '荣耀「通透控件 Kit」仅面向应用内控件，桌面小组件由系统桌面渲染，无法直接调用系统液态玻璃特效。',
                          style: TextStyle(
                              fontSize: 11, height: 1.6, color: XgTheme.textSub),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionTitle('隐私与自动化'),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('保存后自动解读'),
                    subtitle: const Text(
                        '关闭时可手动点「AI 解读」，更省额度、更可控'),
                    activeThumbColor: XgTheme.primary,
                    value: cfg.autoAnalyze,
                    onChanged: (v) =>
                        state.updateConfig(cfg.copyWith(autoAnalyze: v)),
                  ),
                  const Divider(height: 1, color: XgTheme.divider),
                  SwitchListTile(
                    title: const Text('发送前确认'),
                    subtitle: const Text('每次联网发送日记正文前弹窗提示'),
                    activeThumbColor: XgTheme.primary,
                    value: cfg.confirmBeforeUpload,
                    onChanged: (v) => state.updateConfig(
                        cfg.copyWith(confirmBeforeUpload: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionTitle('加密备份与恢复'),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '备份直接写入手机「下载」目录；填写密码后使用 '
                      'PBKDF2 + AES-256-GCM 加密（.xg 文件）。',
                      style: TextStyle(
                          fontSize: 12, height: 1.6, color: XgTheme.textSub),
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
                    const Divider(height: 24, color: XgTheme.divider),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.file_upload_outlined,
                          color: XgTheme.primary),
                      title: const Text('从备份导入恢复'),
                      subtitle: const Text(
                          '支持 .json 明文与 .xg 加密文件，可合并或覆盖'),
                      onTap: () => _importBackup(state),
                    ),
                    const Divider(height: 1, color: XgTheme.divider),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.delete_outline,
                          color: XgTheme.danger),
                      title: const Text(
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
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '${XgConstants.disclaimer}\n\n心光 V3.2.1 · 本地优先 · 无账号无云端 · MIT 开源',
                style: const TextStyle(
                    fontSize: 11, height: 1.7, color: XgTheme.textSub),
              ),
            ),
          ],
        );
      },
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
            child: const Text(
              '继续',
              style: TextStyle(color: XgTheme.danger),
            ),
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已清空全部本地数据')),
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
              style: TextStyle(fontSize: 11, color: XgTheme.textSub),
            ),
          ),
          Text(
            ok ? '正常' : '待处理',
            style: TextStyle(
              fontSize: 11,
              color: ok ? XgTheme.primary : XgTheme.danger,
            ),
          ),
        ],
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
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: XgTheme.textSub,
        ),
      ),
    );
  }
}
