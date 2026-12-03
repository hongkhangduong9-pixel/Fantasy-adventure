import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../game/dialogue.dart';
import '../game/game_state.dart';
import '../util.dart';

/// Hộp thoại kiểu Undertale ở đáy màn hình: chữ chạy từng ký tự, chân dung có biểu cảm,
/// tên người nói, lựa chọn trả lời. Chạm bất kỳ đâu để chạy hết chữ, chạm lần nữa để sang câu kế.
///
/// Ảnh khung là assets/ui/dialogue_box.png (230x50 pixel, ô chân dung 32x32 nằm sẵn bên trái),
/// nên mọi vị trí bên trong tính theo tỉ lệ k = bề rộng hộp / 230.
class DialogueOverlay extends StatelessWidget {
  const DialogueOverlay({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session.dialogue,
      builder: (context, _) {
        final line = session.dialogue.line;
        if (line == null) return const SizedBox.shrink();
        // key theo số thứ tự câu: mỗi câu mới là một State mới nên chữ tự chạy lại từ đầu
        return _DialogueBody(key: ValueKey<int>(session.dialogue.serial), session: session, line: line);
      },
    );
  }
}

class _DialogueBody extends StatefulWidget {
  const _DialogueBody({super.key, required this.session, required this.line});

  final GameState session;
  final DialogueLine line;

  @override
  State<_DialogueBody> createState() => _DialogueBodyState();
}

class _DialogueBodyState extends State<_DialogueBody> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  int _shown = 0;

  DialogueLine get _line => widget.line;
  int get _total => _line.text.length;
  bool get _done => _shown >= _total;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (_total > 0) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final n = (elapsed.inMicroseconds / 1000000 * GameConfig.typeCharsPerSecond).floor();
    final target = n > _total ? _total : n;
    if (target == _shown) return;
    _beep(_shown, target);
    setState(() => _shown = target);
    if (_done) _ticker.stop();
  }

  /// Tiếng bíp mỗi [SpeakerDef.beepEvery] ký tự (bỏ qua khoảng trắng). Dùng âm "click" của hệ thống
  /// nên mọi người nói giống nhau về cao độ, chỉ khác nhịp; âm riêng từng người để Giai đoạn âm thanh.
  void _beep(int from, int to) {
    if (!widget.session.dialogueBeep.value) return;
    final every = widget.session.dialogue.speakerOf(_line)?.beepEvery ?? 3;
    final text = _line.text;
    for (var i = from; i < to && i < text.length; i++) {
      if (text[i].trim().isEmpty) continue;
      if (i % every == 0) {
        SystemSound.play(SystemSoundType.click);
        return;
      }
    }
  }

  void _tap() {
    if (!_done) {
      _ticker.stop();
      setState(() => _shown = _total);
      return;
    }
    if (_line.choices.isEmpty) widget.session.dialogue.advance();
  }

  @override
  Widget build(BuildContext context) {
    final line = _line;
    final speaker = widget.session.dialogue.speakerOf(line);
    return LayoutBuilder(
      builder: (context, c) {
        final w = math.min(c.maxWidth - 16, GameConfig.dialogueMaxWidth);
        final k = w / 230;
        final h = 50 * k;
        final left = (c.maxWidth - w) / 2;
        final fontSize = (h * 0.125).clamp(12.0, 20.0).toDouble();
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // bắt chạm toàn màn hình; hộp thoại nằm trong IgnorePointer để chạm vào chữ cũng tính
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _tap(),
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: left,
              bottom: 6,
              width: w,
              height: h,
              child: IgnorePointer(child: _box(k, fontSize, speaker, line)),
            ),
            if (_done && line.choices.isNotEmpty)
              Positioned(
                right: left,
                bottom: 6 + h + 8,
                child: _choices(line, fontSize),
              ),
          ],
        );
      },
    );
  }

  Widget _box(double k, double fontSize, SpeakerDef? speaker, DialogueLine line) {
    final folder = speaker?.folder;
    final name = speaker?.name ?? '';
    final narrator = name.isEmpty;
    final style = TextStyle(
      color: narrator ? const Color(0xFFBFD4DA) : Colors.white,
      fontSize: fontSize,
      height: 1.25,
      fontStyle: narrator ? FontStyle.italic : FontStyle.normal,
    );
    final textW = 172 * k;
    final textH = 34 * k;
    final shown = clampInt(_shown, 0, _total);
    final visible = line.text.substring(0, shown);
    final hidden = line.text.substring(shown);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/ui/dialogue_box.png',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.none,
            errorBuilder: (context, error, stack) => Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1A203A),
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ),
        if (folder != null)
          Positioned(
            left: 10 * k,
            top: 10 * k,
            width: 32 * k,
            height: 32 * k,
            child: _Portrait(folder: folder, who: line.who, face: line.face),
          )
        else
          Positioned(
            left: 10 * k,
            top: 10 * k,
            width: 32 * k,
            height: 32 * k,
            child: Center(child: Icon(Icons.auto_stories, size: 18 * k, color: const Color(0x88BFD4DA))),
          ),
        // chữ đã chạy hiện rõ, phần chưa chạy vẫn chiếm chỗ (trong suốt) nên dòng không nhảy khi chạy
        Positioned(
          left: 48 * k,
          top: 8 * k,
          width: textW,
          height: textH,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: textW,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: visible, style: style),
                    TextSpan(text: hidden, style: style.copyWith(color: Colors.transparent)),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!narrator)
          Positioned(
            left: 46 * k,
            top: -19 * k,
            width: 60 * k,
            height: 20 * k,
            child: _NamePlate(name: name, fontSize: fontSize * 0.9),
          ),
        if (_done && line.choices.isEmpty)
          Positioned(
            right: 11 * k,
            bottom: 6 * k,
            child: _Blink(child: Text('▼', style: TextStyle(color: Colors.white, fontSize: fontSize * 0.8))),
          ),
      ],
    );
  }

  Widget _choices(DialogueLine line, double fontSize) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < line.choices.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => widget.session.dialogue.choose(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xF21A203A),
                  border: Border.all(color: Colors.white, width: 2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(line.choices[i].text, style: TextStyle(color: Colors.white, fontSize: fontSize)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Chân dung người nói: assets/sprites/<folder>/portrait_<who>_<biểu cảm>_0.png.
/// Thiếu ảnh của biểu cảm đó thì dùng biểu cảm normal, thiếu nốt thì để trống.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.folder, required this.who, required this.face});

  final String folder;
  final String who;
  final String face;

  @override
  Widget build(BuildContext context) {
    final base = 'assets/sprites/$folder/portrait_${who}_';
    Widget load(String f, Widget Function() fallback) => Image.asset(
          '$base${f}_0.png',
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stack) => fallback(),
        );
    return load(
      face,
      () => face == 'normal' ? const SizedBox.shrink() : load('normal', () => const SizedBox.shrink()),
    );
  }
}

/// Bảng tên người nói nằm trên góc trái hộp thoại.
class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.name, required this.fontSize});

  final String name;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/ui/dialogue_name_panel.png',
          fit: BoxFit.fill,
          filterQuality: FilterQuality.none,
          errorBuilder: (context, error, stack) => Container(color: const Color(0xFF1A203A)),
        ),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              style: TextStyle(color: const Color(0xFFFFE36A), fontSize: fontSize, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

/// Mũi tên nhấp nháy báo "chạm để sang câu kế".
class _Blink extends StatefulWidget {
  const _Blink({required this.child});

  final Widget child;

  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _c, child: widget.child);
}
