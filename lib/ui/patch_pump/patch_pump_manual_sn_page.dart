import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 手动填写包装盒 SN，随后按 SN 扫描并连接贴敷泵。
class PatchPumpManualSnPage extends StatefulWidget {
  const PatchPumpManualSnPage({super.key});

  @override
  State<PatchPumpManualSnPage> createState() => _PatchPumpManualSnPageState();
}

class _PatchPumpManualSnPageState extends State<PatchPumpManualSnPage> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final sn = PatchPumpSn.parse(_controller.text);
    if (sn == null) {
      setState(() => _error = '请输入设备 SN');
      return;
    }
    Navigator.of(context).pop(sn);
  }

  @override
  Widget build(BuildContext context) {
    return PatchPumpScaffold(
      title: '手动输入',
      body: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 24.w, 20.w, 20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '请输入包装盒上的设备 SN',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_666666,
              ),
            ),
            SizedBox(height: 16.w),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z-]')),
                LengthLimitingTextInputFormatter(29),
              ],
              decoration: InputDecoration(
                hintText: '请输入包装盒或设备上的 SN',
                hintStyle: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_999999,
                ),
                errorText: _error,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.w),
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            const Spacer(),
            PatchPumpMainButton(label: '下一步', onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
