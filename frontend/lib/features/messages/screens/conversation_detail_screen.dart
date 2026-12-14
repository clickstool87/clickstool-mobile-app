import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

import '../../../app/theme.dart';
import '../data/messages_repository.dart';
import '../models/conversation.dart';

class ConversationDetailScreen extends StatefulWidget {
  const ConversationDetailScreen({
    required this.conversation,
    required this.repository,
    super.key,
  });

  final Conversation conversation;
  final MessagesRepository repository;

  @override
  State<ConversationDetailScreen> createState() =>
      _ConversationDetailScreenState();
}

class _ConversationDetailScreenState extends State<ConversationDetailScreen> {
  final _controller = TextEditingController();
  ConversationDetail? _detail;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = await widget.repository.detail(widget.conversation.id!);
      if (mounted) setState(() => _detail = detail);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    _controller.clear();
    try {
      await widget.repository.send(widget.conversation.id!, body);
      await _load();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.conversation.name)),
    body: Column(
      children: [
        Expanded(
          child: _error != null
              ? Center(child: Text(_error!))
              : _detail == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _detail!.messages.length,
                  itemBuilder: (_, index) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.colors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(_detail!.messages[index].body),
                    ),
                  ),
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Write a message',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _send,
                  icon: const Icon(
                    Icons.send_rounded,
                    color: ClicksoneColors.purple,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
