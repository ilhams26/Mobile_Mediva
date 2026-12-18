import 'package:material_ui/material_ui.dart';

import '../services/ai_chat_service.dart';
import 'mediva_robot_2d.dart';

class AiChatBottomSheet extends StatefulWidget {
  const AiChatBottomSheet({super.key});

  @override
  State<AiChatBottomSheet> createState() => _AiChatBottomSheetState();
}

class _AiChatBottomSheetState extends State<AiChatBottomSheet> {
  final TextEditingController _messageController = TextEditingController();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  final AiChatService _chatService = AiChatService.instance;
  ScrollController? _activeScrollController;
  bool _isFullScreen = false;

  static const List<String> _quickPrompts = [
    'Obat untuk demam?',
    'Obat sakit maag?',
    'Vitamin daya tahan tubuh',
  ];

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetSizeChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _chatService.setSheetOpen(true);
      _scrollToBottom();
    });
    _chatService.addListener(_onChatUpdated);
  }

  void _onSheetSizeChanged() {
    if (!mounted || !_sheetController.isAttached) return;
    final full = _sheetController.size >= 0.96;
    if (full != _isFullScreen) {
      setState(() => _isFullScreen = full);
    }
  }

  void _toggleFullScreen() {
    final targetSize = _isFullScreen ? 0.72 : 1.0;
    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        targetSize,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _isFullScreen = !_isFullScreen);
    }
  }

  void _onChatUpdated() {
    if (!mounted) return;
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctrl = _activeScrollController;
      if (ctrl != null && ctrl.hasClients) {
        ctrl.animateTo(
          ctrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send([String? presetText]) {
    if (_chatService.isSending) return;
    final text = (presetText ?? _messageController.text).trim();
    if (text.isEmpty) return;

    if (presetText == null) {
      _messageController.clear();
    }
    _chatService.sendMessage(text);
    _scrollToBottom();
  }

  @override
  void dispose() {
    _sheetController.removeListener(_onSheetSizeChanged);
    _sheetController.dispose();
    _chatService.removeListener(_onChatUpdated);
    _chatService.setSheetOpen(false);
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxBubbleWidth = MediaQuery.of(context).size.width * 0.78;
    final topSafePadding = _isFullScreen
        ? MediaQuery.of(context).padding.top
        : 0.0;
    final sheetRadius = _isFullScreen
        ? BorderRadius.zero
        : const BorderRadius.vertical(top: Radius.circular(22));

    return ListenableBuilder(
      listenable: _chatService,
      builder: (context, _) {
        final messages = _chatService.messages;
        final isSending = _chatService.isSending;
        final errorMessage = _chatService.errorMessage;

        return DraggableScrollableSheet(
          controller: _sheetController,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 1.0,
          expand: false,
          builder: (_, controller) {
            _activeScrollController = controller;

            return Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: sheetRadius,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    // Drag handle + Header
                    Container(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8 + topSafePadding,
                        8,
                        12,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: sheetRadius,
                      ),
                      child: Column(
                        children: [
                          if (!_isFullScreen)
                            Container(
                              width: 40,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.25,
                                ),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: const MedivaRobotAvatar(size: 34),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "Mediva AI Assistant",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    Text(
                                      isSending
                                          ? "Memproses jawaban"
                                          : "Asisten informasi obat",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isSending
                                            ? colorScheme.primary
                                            : colorScheme.onSurface.withValues(
                                                alpha: 0.65,
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: _isFullScreen
                                    ? "Kecilkan tampilan"
                                    : "Perbesar satu layar",
                                icon: Icon(
                                  _isFullScreen
                                      ? Icons.fullscreen_exit_rounded
                                      : Icons.fullscreen_rounded,
                                ),
                                onPressed: _toggleFullScreen,
                              ),
                              IconButton(
                                tooltip: "Kecilkan (AI tetap berjalan)",
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Chat history
                    Expanded(
                      child: ListView.builder(
                        controller: controller,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        itemCount: messages.length + (isSending ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (isSending && index == messages.length) {
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Text("Mediva AI sedang mengetik..."),
                                  ],
                                ),
                              ),
                            );
                          }

                          final chat = messages[index];
                          final isUser = chat['sender'] == 'user';

                          return Align(
                            alignment: isUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxBubbleWidth,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? colorScheme.primary
                                      : (isDark
                                            ? Colors.grey.shade800
                                            : Colors.grey.shade200),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomLeft: Radius.circular(
                                      isUser ? 16 : 4,
                                    ),
                                    bottomRight: Radius.circular(
                                      isUser ? 4 : 16,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  chat['message'] ?? '',
                                  style: TextStyle(
                                    height: 1.35,
                                    color: isUser
                                        ? Colors.white
                                        : (isDark
                                              ? Colors.white
                                              : Colors.black87),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    if (messages.length == 1 && !isSending)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _quickPrompts
                                .map(
                                  (prompt) => ActionChip(
                                    label: Text(
                                      prompt,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    onPressed: () => _send(prompt),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),

                    if (errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.redAccent),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  errorMessage,
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: Colors.redAccent,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: _chatService.clearError,
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Input field
                    Padding(
                      padding: EdgeInsets.only(
                        left: 16,
                        right: 16,
                        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
                        top: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              enabled: !isSending,
                              textInputAction: TextInputAction.send,
                              decoration: InputDecoration(
                                hintText: "Tanya seputar obat atau gejala...",
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              onSubmitted: (_) => _send(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          CircleAvatar(
                            backgroundColor: isSending
                                ? Colors.grey
                                : colorScheme.primary,
                            child: IconButton(
                              icon: const Icon(Icons.send, color: Colors.white),
                              onPressed: isSending ? null : () => _send(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
