import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImagePicker, ImageSource;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../data/chat_attachments.dart';
import '../models/conversation.dart';

/// A photo or file the user picked, ready to send.
class PickedAttachment {
  const PickedAttachment({
    required this.name,
    required this.mime,
    required this.bytes,
    required this.isImage,
  });

  final String name;
  final String mime;
  final Uint8List bytes;
  final bool isImage;
}

enum _Source { gallery, camera, file }

/// Asks where to pick from, then returns what was picked (null if the user
/// backs out). Throws [AttachmentTooBig] for files over the limit.
Future<PickedAttachment?> pickChatAttachment(BuildContext context) async {
  final source = await showModalBottomSheet<_Source>(
    context: context,
    showDragHandle: true,
    backgroundColor: context.colors.surface,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SourceTile(
              key: const ValueKey('attach-gallery'),
              icon: Icons.photo_library_outlined,
              title: 'Photo library',
              onTap: () => Navigator.pop(context, _Source.gallery),
            ),
            _SourceTile(
              key: const ValueKey('attach-camera'),
              icon: Icons.photo_camera_outlined,
              title: 'Camera',
              onTap: () => Navigator.pop(context, _Source.camera),
            ),
            _SourceTile(
              key: const ValueKey('attach-file'),
              icon: Icons.insert_drive_file_outlined,
              title: 'File',
              subtitle: 'PDF, documents and more, up to 5 MB',
              onTap: () => Navigator.pop(context, _Source.file),
            ),
          ],
        ),
      ),
    ),
  );
  switch (source) {
    case null:
      return null;
    case _Source.gallery || _Source.camera:
      final image = await ImagePicker().pickImage(
        source: source == _Source.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        // Phone photos are large: a 1600px JPEG is plenty for a chat.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 75,
        // No location or camera details go to the team with the photo.
        requestFullMetadata: false,
      );
      if (image == null) return null;
      final bytes = await image.readAsBytes();
      if (bytes.length > maxAttachmentBytes) {
        throw AttachmentTooBig(bytes.length);
      }
      final ext = image.name.contains('.')
          ? image.name.split('.').last.toLowerCase()
          : 'jpg';
      return PickedAttachment(
        name: 'Photo ${photoStamp(DateTime.now())}.$ext',
        mime: mimeFor(image.name, fallback: 'image/jpeg'),
        bytes: bytes,
        isImage: true,
      );
    case _Source.file:
      final result = await FilePicker.pickFiles(withData: true);
      final file = result?.files.singleOrNull;
      if (file == null) return null;
      if (file.size > maxAttachmentBytes) throw AttachmentTooBig(file.size);
      final bytes = file.bytes;
      if (bytes == null) return null;
      final mime = mimeFor(file.name);
      return PickedAttachment(
        name: file.name,
        mime: mime,
        bytes: bytes,
        isImage: mime.startsWith('image/'),
      );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: colors.accentText),
      ),
      title: Text(
        title,
        style: TextStyle(color: colors.text, fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(color: colors.mutedText, fontSize: 12),
            ),
    );
  }
}

/// "22 Dec 15-42", for naming photos taken or picked in the chat.
String photoStamp(DateTime time) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.day} ${months[time.month - 1]} '
      '${two(time.hour)}-${two(time.minute)}';
}

/// A best guess at a file's type from its name.
String mimeFor(String name, {String fallback = 'application/octet-stream'}) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'heic' => 'image/heic',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt' => 'application/vnd.ms-powerpoint',
    'pptx' =>
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'txt' => 'text/plain',
    'zip' => 'application/zip',
    'mp4' => 'video/mp4',
    'mov' => 'video/quicktime',
    _ => fallback,
  };
}

/// Loads an attachment's bytes: the picked bytes for a message being sent,
/// otherwise from the chat.
typedef AttachmentLoader = Future<Uint8List> Function();

/// A photo in a chat bubble; tap to see it full screen.
class ChatPhoto extends StatefulWidget {
  const ChatPhoto({
    required this.attachment,
    required this.load,
    this.pending = false,
    super.key,
  });

  final MessageAttachment attachment;
  final AttachmentLoader load;

  /// Still uploading.
  final bool pending;

  @override
  State<ChatPhoto> createState() => _ChatPhotoState();
}

class _ChatPhotoState extends State<ChatPhoto> {
  late Future<Uint8List> _bytes = widget.load();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 220,
        height: 220,
        child: FutureBuilder<Uint8List>(
          future: _bytes,
          builder: (context, snapshot) {
            final bytes = snapshot.data;
            if (snapshot.hasError) {
              return _Retry(
                onTap: () => setState(() => _bytes = widget.load()),
              );
            }
            if (bytes == null) {
              return ColoredBox(
                color: colors.primarySoft,
                child: Center(
                  child: LoadingDots(
                    color: colors.accentText,
                    size: 6,
                    semanticLabel: 'Loading photo',
                  ),
                ),
              );
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: widget.pending
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) => _PhotoViewer(
                              bytes: bytes,
                              attachment: widget.attachment,
                            ),
                          ),
                        ),
                  child: Semantics(
                    label: 'Photo, tap to open',
                    image: true,
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      cacheWidth: 660,
                    ),
                  ),
                ),
                if (widget.pending) const _Uploading(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Uploading extends StatelessWidget {
  const _Uploading();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black.withValues(alpha: 0.35),
    child: const Center(
      child: LoadingDots(
        color: Colors.white,
        size: 6,
        semanticLabel: 'Sending',
      ),
    ),
  );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ColoredBox(
      color: context.colors.primarySoft,
      child: Center(
        child: Text(
          'Could not load. Tap to retry.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.mutedText, fontSize: 12),
        ),
      ),
    ),
  );
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.bytes, required this.attachment});

  final Uint8List bytes;
  final MessageAttachment attachment;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(attachment.name, style: const TextStyle(fontSize: 15)),
      actions: [
        IconButton(
          tooltip: 'Share or save',
          icon: const Icon(Icons.ios_share),
          onPressed: () => shareAttachment(context, attachment, bytes),
        ),
      ],
    ),
    body: InteractiveViewer(
      maxScale: 5,
      child: Center(child: Image.memory(bytes)),
    ),
  );
}

/// A file in a chat bubble: icon, name and size; tap to open or save it.
class ChatFileCard extends StatefulWidget {
  const ChatFileCard({
    required this.attachment,
    required this.load,
    required this.mine,
    this.pending = false,
    super.key,
  });

  final MessageAttachment attachment;
  final AttachmentLoader load;
  final bool mine;
  final bool pending;

  @override
  State<ChatFileCard> createState() => _ChatFileCardState();
}

class _ChatFileCardState extends State<ChatFileCard> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening || widget.pending) return;
    setState(() => _opening = true);
    try {
      final bytes = await widget.load();
      if (mounted) await shareAttachment(context, widget.attachment, bytes);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the file. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = widget.mine ? Colors.white : colors.text;
    final muted = widget.mine ? const Color(0xFFE2DAFF) : colors.mutedText;
    final busy = _opening || widget.pending;
    return InkWell(
      onTap: _open,
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: true,
        label: '${widget.attachment.name}, ${widget.attachment.sizeLabel}',
        child: SizedBox(
          width: 220,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: widget.mine
                      ? Colors.white.withValues(alpha: 0.18)
                      : colors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: busy
                    ? Center(
                        child: LoadingDots(
                          color: widget.mine ? Colors.white : colors.accentText,
                          size: 4,
                          semanticLabel: widget.pending ? 'Sending' : 'Opening',
                        ),
                      )
                    : Icon(
                        _iconFor(widget.attachment.mime),
                        color: widget.mine ? Colors.white : colors.accentText,
                        size: 22,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.attachment.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.pending
                          ? 'Sending...'
                          : '${widget.attachment.sizeLabel} · Tap to open',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _iconFor(String mime) {
  if (mime == 'application/pdf') return Icons.picture_as_pdf_outlined;
  if (mime.startsWith('image/')) return Icons.image_outlined;
  if (mime.startsWith('video/')) return Icons.movie_outlined;
  if (mime.contains('sheet') || mime.contains('excel')) {
    return Icons.table_chart_outlined;
  }
  return Icons.description_outlined;
}

/// Opens the phone's share sheet for the file, where it can be opened in
/// another app or saved to Files / Photos.
Future<void> shareAttachment(
  BuildContext context,
  MessageAttachment attachment,
  Uint8List bytes,
) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  final dir = await getTemporaryDirectory();
  final safe = attachment.name.replaceAll(RegExp(r'[/\\:]'), '_');
  final file = File('${dir.path}/${attachment.id}-$safe');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: attachment.mime, name: safe)],
      sharePositionOrigin: origin,
    ),
  );
}
